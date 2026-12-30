// Thin handle-based wrapper over non-blocking libpq. Blood sees u64 handles and byte slices only.
// On macOS: `brew install libpq && brew link --force libpq` (keg paths below: Apple silicon, then Intel).
#if defined(__APPLE__)
#if __has_include("/opt/homebrew/opt/libpq/include/libpq-fe.h")
#include "/opt/homebrew/opt/libpq/include/libpq-fe.h"
#else
#include "/usr/local/opt/libpq/include/libpq-fe.h"
#endif
#else
#include <libpq-fe.h>
#endif
#include <poll.h>
#include <pthread.h>
#include <stdatomic.h>
#include <unistd.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

// Cancel requests still on their way, shared with the threads that send them.
typedef struct { atomic_int pending, refs; } Cancels;
static void release(Cancels *c) { if (atomic_fetch_sub(&c->refs, 1) == 1) free(c); }

// `c` belongs to the lookup thread until `state` leaves RESOLVING.
enum { RESOLVING, STARTED, ABANDONED };
typedef struct {
    PGconn *c;
    atomic_int state;
    char *info;
    int delay_ms;
    char notices[8192];
    size_t n_notices;
    Cancels *cancel;
} Conn;
#define CONN Conn *h = (Conn *)(uintptr_t)p
#define RES PGresult *r = (PGresult *)(uintptr_t)p

static uint64_t out(const char *s, size_t n, uint8_t *b, size_t cap) {
    if (!s) return 0;
    if (n <= cap && n) memcpy(b, s, n);
    return n;  // the full length, so the caller can retry with a bigger buffer
}
static uint64_t outz(const char *s, uint8_t *b, size_t cap) { return out(s, s ? strlen(s) : 0, b, cap); }
static char *dupz(const uint8_t *p, size_t n) {
    char *s = malloc(n + 1);
    if (n) memcpy(s, p, n);
    s[n] = 0;
    return s;
}
static void on_notice(void *arg, const char *msg) {
    Conn *h = arg;
    size_t n = strlen(msg), room = sizeof h->notices - h->n_notices;
    if (n > room) n = room;
    memcpy(h->notices + h->n_notices, msg, n);
    h->n_notices += n;
}

static int resolving(Conn *h) { return atomic_load(&h->state) == RESOLVING; }

// PQconnectStart looks the host up synchronously, so it runs off the UI thread.
static void *connect_thread(void *arg) {
    Conn *h = arg;
    if (h->delay_ms) usleep((useconds_t)h->delay_ms * 1000);
    h->c = PQconnectStart(h->info);
    memset(h->info, 0, strlen(h->info));  // the conninfo may hold a password
    free(h->info);
    h->info = NULL;
    PQsetNoticeProcessor(h->c, on_notice, h);
    int expected = RESOLVING;
    if (!atomic_compare_exchange_strong(&h->state, &expected, STARTED)) {
        PQfinish(h->c);  // closed while it was being looked up
        release(h->cancel);
        free(h);
    }
    return NULL;
}
static int detached(void *(*run)(void *), void *arg) {
    pthread_t t;
    if (pthread_create(&t, NULL, run, arg) != 0) return 0;
    pthread_detach(t);
    return 1;
}

// `delay_ms` stands in for a slow DNS server in tests.
uint64_t dbx_connect_start(const uint8_t *info, size_t n, int32_t delay_ms) {
    Conn *h = calloc(1, sizeof *h);
    h->info = dupz(info, n);
    h->delay_ms = delay_ms;
    h->cancel = calloc(1, sizeof *h->cancel);
    atomic_init(&h->cancel->refs, 1);
    atomic_init(&h->state, RESOLVING);
    if (!detached(connect_thread, h)) connect_thread(h);
    return (uint64_t)(uintptr_t)h;
}
int32_t dbx_resolving(uint64_t p) { CONN; return resolving(h); }
int32_t dbx_bad(uint64_t p) { CONN; return !resolving(h) && PQstatus(h->c) == CONNECTION_BAD; }
int32_t dbx_connect_poll(uint64_t p) { CONN; return resolving(h) ? PGRES_POLLING_WRITING : PQconnectPoll(h->c); }
int32_t dbx_status_ok(uint64_t p) { CONN; return !resolving(h) && PQstatus(h->c) == CONNECTION_OK; }
int32_t dbx_socket(uint64_t p) { CONN; return resolving(h) ? -1 : PQsocket(h->c); }
int32_t dbx_wait(uint64_t p, int32_t for_write, int32_t ms) {
    CONN;
    if (resolving(h)) {
        if (ms > 0) usleep((useconds_t)ms * 1000);
        return 0;
    }
    struct pollfd f = { PQsocket(h->c), for_write ? POLLOUT : POLLIN, 0 };
    return poll(&f, 1, ms);
}
uint64_t dbx_error(uint64_t p, uint8_t *b, size_t cap) { CONN; return resolving(h) ? 0 : outz(PQerrorMessage(h->c), b, cap); }
uint64_t dbx_take_notices(uint64_t p, uint8_t *b, size_t cap) {
    CONN;
    uint64_t n = out(h->notices, h->n_notices, b, cap);
    if (n <= cap) h->n_notices = 0;
    return n;
}
// params: repeated [i32 little-endian length, -1 for NULL][bytes]
int32_t dbx_send(uint64_t p, const uint8_t *q, size_t qn, const uint8_t *params, size_t pn, int32_t nparams) {
    CONN;
    char *sql = dupz(q, qn);
    PQsetnonblocking(h->c, 1);
    int ok;
    if (nparams < 0) {
        ok = PQsendQuery(h->c, sql);  // simple protocol: several statements allowed
    } else {
        char **v = calloc(nparams ? nparams : 1, sizeof *v);
        size_t at = 0;
        for (int i = 0; i < nparams && at + 4 <= pn; i++) {
            int32_t len;
            memcpy(&len, params + at, 4);
            at += 4;
            if (len >= 0) { v[i] = dupz(params + at, len); at += len; }
        }
        ok = PQsendQueryParams(h->c, sql, nparams, NULL, (const char *const *)v, NULL, NULL, 0);
        for (int i = 0; i < nparams; i++) free(v[i]);
        free(v);
    }
    free(sql);
    PQflush(h->c);
    return ok;
}
// Ask for rows in chunks so a huge result can be stopped early.
int32_t dbx_single_row(uint64_t p) { CONN; return PQsetSingleRowMode(h->c); }
int32_t dbx_flush(uint64_t p) { CONN; return PQflush(h->c); }
int32_t dbx_consume(uint64_t p) { CONN; return PQconsumeInput(h->c); }
int32_t dbx_busy(uint64_t p) { CONN; return PQisBusy(h->c); }
uint64_t dbx_next_result(uint64_t p) { CONN; return (uint64_t)(uintptr_t)PQgetResult(h->c); }
int32_t dbx_tx_status(uint64_t p) { CONN; return PQtransactionStatus(h->c); }
int32_t dbx_server_version(uint64_t p) { CONN; return PQserverVersion(h->c); }
int32_t dbx_sql_ascii(uint64_t p) {
    CONN;
    const char *e = PQparameterStatus(h->c, "server_encoding");
    return e && strcmp(e, "SQL_ASCII") == 0;
}
// PQcancel opens its own connection and waits for the server, so it gets a thread.
typedef struct { PGcancel *k; int delay_ms; Cancels *of; } CancelJob;
static atomic_int cancels;
static void *cancel_thread(void *arg) {
    CancelJob *j = arg;
    char err[256];
    if (j->delay_ms) usleep((useconds_t)j->delay_ms * 1000);
    PQcancel(j->k, err, sizeof err);
    PQfreeCancel(j->k);
    // PQcancel returns once the server has closed the request: the signal is sent.
    atomic_fetch_sub(&j->of->pending, 1);
    release(j->of);
    free(j);
    atomic_fetch_sub(&cancels, 1);
    return NULL;
}
int32_t dbx_cancel(uint64_t p, int32_t delay_ms) {
    CONN;
    if (resolving(h)) return 0;
    PGcancel *k = PQgetCancel(h->c);
    if (!k) return 0;
    CancelJob *j = malloc(sizeof *j);
    j->k = k;
    j->delay_ms = delay_ms;
    j->of = h->cancel;
    atomic_fetch_add(&j->of->refs, 1);
    atomic_fetch_add(&j->of->pending, 1);
    atomic_fetch_add(&cancels, 1);
    if (!detached(cancel_thread, j)) cancel_thread(j);
    return 1;
}
// Before the process exits, so that a cancel is not lost with it.
void dbx_cancel_wait(int32_t ms) {
    for (int i = 0; i < ms && atomic_load(&cancels) > 0; i++) usleep(1000);
}
void dbx_finish(uint64_t p) {
    CONN;
    int expected = RESOLVING;
    if (atomic_compare_exchange_strong(&h->state, &expected, ABANDONED)) return;
    PQfinish(h->c);
    release(h->cancel);
    free(h);
}
int32_t dbx_cancelling(uint64_t p) { CONN; return atomic_load(&h->cancel->pending) > 0; }
uint64_t dbx_client_encoding(uint64_t p, uint8_t *b, size_t cap) {
    CONN;
    return outz(PQparameterStatus(h->c, "client_encoding"), b, cap);
}
// Discards COPY TO STDOUT data; 0 while more is still to come.
int32_t dbx_copy_skip(uint64_t p) {
    CONN;
    for (;;) {
        char *buf = NULL;
        int n = PQgetCopyData(h->c, &buf, 1);
        if (n > 0) { PQfreemem(buf); continue; }
        return n != 0;
    }
}
// Ends a COPY FROM STDIN as failed; 0 when it must be tried again.
int32_t dbx_copy_refuse(uint64_t p) { CONN; return PQputCopyEnd(h->c, "COPY FROM STDIN is not supported here; use Import"); }

int32_t dbx_res_status(uint64_t p) { RES; return PQresultStatus(r); }
int32_t dbx_res_nrows(uint64_t p) { RES; return PQntuples(r); }
int32_t dbx_res_ncols(uint64_t p) { RES; return PQnfields(r); }
uint64_t dbx_res_colname(uint64_t p, int32_t c, uint8_t *b, size_t cap) { RES; return outz(PQfname(r, c), b, cap); }
uint32_t dbx_res_coltable(uint64_t p, int32_t c) { RES; return PQftable(r, c); }
int32_t dbx_res_colnum(uint64_t p, int32_t c) { RES; return PQftablecol(r, c); }
uint32_t dbx_res_coltype(uint64_t p, int32_t c) { RES; return PQftype(r, c); }
int64_t dbx_res_len(uint64_t p, int32_t row, int32_t c) {
    RES;
    return PQgetisnull(r, row, c) ? -1 : PQgetlength(r, row, c);
}
uint64_t dbx_res_value(uint64_t p, int32_t row, int32_t c, uint8_t *b, size_t cap) {
    RES;
    return out(PQgetvalue(r, row, c), PQgetlength(r, row, c), b, cap);
}
int64_t dbx_res_affected(uint64_t p) { RES; const char *s = PQcmdTuples(r); return s && *s ? atoll(s) : 0; }
uint64_t dbx_res_tag(uint64_t p, uint8_t *b, size_t cap) { RES; return outz(PQcmdStatus(r), b, cap); }
uint64_t dbx_res_field(uint64_t p, int32_t code, uint8_t *b, size_t cap) { RES; return outz(PQresultErrorField(r, code), b, cap); }
void dbx_res_clear(uint64_t p) { RES; PQclear(r); }
