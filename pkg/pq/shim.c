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
#include <errno.h>
#include <poll.h>
#include <pthread.h>
#include <stdatomic.h>
#include <unistd.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

// Cancel requests still on their way, shared with the threads that send them.
typedef struct {
    atomic_int pending, refs;
    pthread_mutex_t mu;
    char why[256];  // why the last request could not be delivered; empty if it was
} Cancels;
static void release(Cancels *c) {
    if (atomic_fetch_sub(&c->refs, 1) != 1) return;
    pthread_mutex_destroy(&c->mu);
    free(c);
}
static void cancel_failed(Cancels *c, const char *why) {
    size_t n = strlen(why);
    while (n && why[n - 1] == '\n') n--;
    if (n >= sizeof c->why) n = sizeof c->why - 1;
    pthread_mutex_lock(&c->mu);
    if (n) memcpy(c->why, why, n);
    else n = strlen(strcpy(c->why, "the cancel request failed"));
    c->why[n] = 0;
    pthread_mutex_unlock(&c->mu);
}

static int64_t now_ms(void) {
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}
// 1 once `fd` has one of `events` or is broken (the next libpq call then says how),
// 0 on timeout. An interrupted wait carries on for the time that is left.
static int wait_fd(int fd, short events, int ms) {
    int64_t end = now_ms() + ms;
    struct pollfd f = { fd, events, 0 };
    for (;;) {
        int n = poll(&f, 1, ms);
        if (n > 0) return (f.revents & (events | POLLERR | POLLHUP)) != 0;
        if (n == 0 || (errno != EINTR && errno != EAGAIN)) return 0;
        if (ms >= 0) {
            int64_t left = end - now_ms();
            ms = left > 0 ? (int)left : 0;
        }
    }
}

// `c` belongs to the lookup thread until `state` leaves RESOLVING.
enum { RESOLVING, STARTED, ABANDONED };
typedef struct {
    PGconn *c;
    atomic_int state;
    char *info;
    int delay_ms;
    char notices[8192];
    size_t n_notices;
    int notices_full;  // one did not fit: none is added until they are taken
    unsigned heard, asked;  // notices so far, and when input came during a COPY
    int64_t input_ms;
    int broken;  // a write failed: the connection is no use any more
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
    if (h->notices_full) room = 0;
    if (n > room) {
        n = room;
        // Not through a character: half of one would make all of the text unreadable.
        while (n > 0 && ((unsigned char)msg[n] & 0xC0) == 0x80) n--;
        h->notices_full = 1;
    }
    memcpy(h->notices + h->n_notices, msg, n);
    h->n_notices += n;
    h->heard++;
}

static int resolving(Conn *h) { return atomic_load(&h->state) == RESOLVING; }

// PQconnectStart looks the host up synchronously, so it runs off the UI thread.
static void *connect_thread(void *arg) {
    Conn *h = arg;
    if (h->delay_ms) usleep((useconds_t)h->delay_ms * 1000);
    h->c = PQconnectStart(h->info);
    // The conninfo may hold a password. Through a volatile pointer, so that the compiler
    // keeps a write to memory that is freed next.
    volatile char *wipe = h->info;
    for (size_t n = strlen(h->info); n > 0; n--) wipe[n - 1] = 0;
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
    pthread_mutex_init(&h->cancel->mu, NULL);
    atomic_init(&h->state, RESOLVING);
    if (!detached(connect_thread, h)) connect_thread(h);
    return (uint64_t)(uintptr_t)h;
}
int32_t dbx_resolving(uint64_t p) { CONN; return resolving(h); }
int32_t dbx_bad(uint64_t p) { CONN; return !resolving(h) && PQstatus(h->c) == CONNECTION_BAD; }
int32_t dbx_connect_poll(uint64_t p) { CONN; return resolving(h) ? PGRES_POLLING_WRITING : PQconnectPoll(h->c); }
int32_t dbx_status_ok(uint64_t p) { CONN; return !resolving(h) && !h->broken && PQstatus(h->c) == CONNECTION_OK; }
int32_t dbx_socket(uint64_t p) { CONN; return resolving(h) ? -1 : PQsocket(h->c); }
int32_t dbx_wait(uint64_t p, int32_t for_write, int32_t ms) {
    CONN;
    // The lookup has no socket to wait for, and is mostly over within a millisecond.
    for (int64_t end = now_ms() + ms; resolving(h);) {
        int64_t left = end - now_ms();
        if (left <= 0) return 0;
        usleep(200);
        ms = (int)left;
    }
    return wait_fd(PQsocket(h->c), for_write ? POLLOUT : POLLIN, ms);
}
// PQflush's three outcomes: 0 all written, 1 more to write, -1 failed for good.
static int flush(Conn *h) {
    if (h->broken) return -1;
    int r = PQflush(h->c);
    if (r < 0) h->broken = 1;
    return r;
}
uint64_t dbx_error(uint64_t p, uint8_t *b, size_t cap) { CONN; return resolving(h) ? 0 : outz(PQerrorMessage(h->c), b, cap); }
uint64_t dbx_take_notices(uint64_t p, uint8_t *b, size_t cap) {
    CONN;
    uint64_t n = out(h->notices, h->n_notices, b, cap);
    if (n <= cap) { h->n_notices = 0; h->notices_full = 0; }
    return n;
}
// params: repeated [i32 little-endian length, -1 for NULL][bytes]
int32_t dbx_send(uint64_t p, const uint8_t *q, size_t qn, const uint8_t *params, size_t pn, int32_t nparams) {
    CONN;
    if (h->broken || PQsetnonblocking(h->c, 1) != 0) return 0;
    char *sql = dupz(q, qn);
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
            if (len >= 0) {
                if ((size_t)len > pn - at) break;  // a length past the end: the rest stay NULL
                v[i] = dupz(params + at, len);
                at += len;
            }
        }
        ok = PQsendQueryParams(h->c, sql, nparams, NULL, (const char *const *)v, NULL, NULL, 0);
        for (int i = 0; i < nparams; i++) free(v[i]);
        free(v);
    }
    free(sql);
    if (ok) flush(h);  // a failure is kept, and reported by the next dbx_flush
    return ok;
}
// Ask for rows in chunks so a huge result can be stopped early.
int32_t dbx_single_row(uint64_t p) { CONN; return PQsetSingleRowMode(h->c); }
int32_t dbx_flush(uint64_t p) { CONN; return flush(h); }
int32_t dbx_consume(uint64_t p) { CONN; return PQconsumeInput(h->c); }
/* Reads what came while nothing was asked: 0 when the connection turns out to be gone. */
int32_t dbx_idle_input(uint64_t p) {
    CONN;
    PGnotify *n;
    int ok = PQconsumeInput(h->c);
    while ((n = PQnotifies(h->c))) PQfreemem(n);
    return ok && !h->broken && PQstatus(h->c) == CONNECTION_OK;
}
int32_t dbx_busy(uint64_t p) { CONN; return PQisBusy(h->c); }
uint64_t dbx_next_result(uint64_t p) { CONN; return (uint64_t)(uintptr_t)PQgetResult(h->c); }
int32_t dbx_tx_status(uint64_t p) { CONN; return PQtransactionStatus(h->c); }
int32_t dbx_server_version(uint64_t p) { CONN; return PQserverVersion(h->c); }
int32_t dbx_sql_ascii(uint64_t p) {
    CONN;
    const char *e = PQparameterStatus(h->c, "server_encoding");
    return e && strcmp(e, "SQL_ASCII") == 0;
}
// A cancel request opens its own connection and waits for the server, so it gets a
// thread. libpq 17 can give that connection the session's encryption and a deadline;
// the older PQcancel is unencrypted and waits as long as the network does.
#ifdef LIBPQ_HAS_ASYNC_CANCEL
#define CANCEL_SEND_MS 10000
typedef PGcancelConn Canceller;
static void send_cancel(Canceller *k, Cancels *of) {
    if (!PQcancelStart(k)) {
        cancel_failed(of, PQcancelErrorMessage(k));
    } else {
        int64_t end = now_ms() + CANCEL_SEND_MS;
        PostgresPollingStatusType s = PGRES_POLLING_WRITING;
        while (s != PGRES_POLLING_OK) {
            if (s == PGRES_POLLING_FAILED) {
                cancel_failed(of, PQcancelErrorMessage(k));
                break;
            }
            int64_t left = end - now_ms();
            short want = s == PGRES_POLLING_READING ? POLLIN : POLLOUT;
            if (left <= 0 || !wait_fd(PQcancelSocket(k), want, (int)left)) {
                cancel_failed(of, "timed out sending the cancel request");
                break;
            }
            s = PQcancelPoll(k);
        }
    }
    PQcancelFinish(k);
}
static Canceller *new_canceller(PGconn *c) { return PQcancelCreate(c); }
#else
typedef PGcancel Canceller;
static void send_cancel(Canceller *k, Cancels *of) {
    char err[256] = "";
    if (!PQcancel(k, err, sizeof err)) cancel_failed(of, err);
    PQfreeCancel(k);
}
static Canceller *new_canceller(PGconn *c) { return PQgetCancel(c); }
#endif
typedef struct { Canceller *k; int delay_ms; Cancels *of; } CancelJob;
static atomic_int cancels;
static void *cancel_thread(void *arg) {
    CancelJob *j = arg;
    if (j->delay_ms) usleep((useconds_t)j->delay_ms * 1000);
    send_cancel(j->k, j->of);
    // Delivered means the server has closed the request: the signal is sent.
    atomic_fetch_sub(&j->of->pending, 1);
    release(j->of);
    free(j);
    atomic_fetch_sub(&cancels, 1);
    return NULL;
}
// A negative `delay_ms` stands in for a request that cannot be sent, in tests.
int32_t dbx_cancel(uint64_t p, int32_t delay_ms) {
    CONN;
    if (resolving(h)) return 0;
    pthread_mutex_lock(&h->cancel->mu);
    h->cancel->why[0] = 0;
    pthread_mutex_unlock(&h->cancel->mu);
    Canceller *k = delay_ms < 0 ? NULL : new_canceller(h->c);
    if (!k) {
        cancel_failed(h->cancel, delay_ms < 0 ? "simulated failure" : PQerrorMessage(h->c));
        return 0;
    }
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
// Why the last cancel was not delivered, once; nothing if it was, or is still going.
uint64_t dbx_cancel_failure(uint64_t p, uint8_t *b, size_t cap) {
    CONN;
    pthread_mutex_lock(&h->cancel->mu);
    uint64_t n = outz(h->cancel->why, b, cap);
    if (n <= cap) h->cancel->why[0] = 0;
    pthread_mutex_unlock(&h->cancel->mu);
    return n;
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
// Sends a piece of a COPY FROM STDIN: 1 taken, 0 not now, -1 the connection failed, 2 the
// server has given its answer already. libpq does not tell of an error before the end, so
// input that turns out not to be a notice is taken for one.
#define COPY_ANSWER_MS 200
int32_t dbx_copy_put(uint64_t p, const uint8_t *b, size_t n) {
    CONN;
    if (h->broken) return -1;
    if (wait_fd(PQsocket(h->c), POLLIN, 0)) {
        if (!h->input_ms) { h->input_ms = now_ms(); h->asked = h->heard; }
        if (!PQconsumeInput(h->c)) { h->broken = 1; return -1; }
    }
    // On a socket that does not block PQputCopyData always takes the piece and lets libpq's
    // buffer grow. So nothing more is handed over while the last is not written out: the
    // file is read no faster than the server takes it.
    int queued = flush(h);
    if (queued < 0) return -1;
    int r = 0;
    if (queued) (void)PQisBusy(h->c);  // reads the notices that PQputCopyData would have
    else r = PQputCopyData(h->c, (const char *)b, (int)n);
    // A NOTIFY is input too, and no answer to the COPY.
    PGnotify *note;
    while ((note = PQnotifies(h->c))) { PQfreemem(note); h->input_ms = 0; }
    if (h->input_ms) {
        if (h->heard != h->asked) h->input_ms = 0;
        else if (r >= 0 && now_ms() - h->input_ms > COPY_ANSWER_MS) return 2;
    }
    return r;
}
// Ends it, as failed when there is a reason; 0 when it must be tried again.
int32_t dbx_copy_end(uint64_t p, const uint8_t *why, size_t n) {
    CONN;
    h->input_ms = 0;
    if (!n) return PQputCopyEnd(h->c, NULL);
    char *s = dupz(why, n);
    int r = PQputCopyEnd(h->c, s);
    free(s);
    return r;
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
