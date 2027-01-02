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
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <poll.h>
typedef struct { PGconn *c; PGresult *r; } H;
static uint64_t out(const char *s, uint8_t *b, size_t cap) {
    size_t n = s ? strlen(s) : 0; if (n > cap) n = cap; if (n) memcpy(b, s, n); return n;
}
static char *z(const uint8_t *p, size_t n) { char *s = malloc(n + 1); memcpy(s, p, n); s[n] = 0; return s; }
uint64_t dbx_connect_start(const uint8_t *info, size_t n) {
    H *h = calloc(1, sizeof *h); char *s = z(info, n); h->c = PQconnectStart(s); free(s); return (uint64_t)(uintptr_t)h;
}
#define HH H *h = (H *)(uintptr_t)p
int32_t dbx_connect_poll(uint64_t p) { HH; return PQconnectPoll(h->c); }
int32_t dbx_ok(uint64_t p) { HH; return PQstatus(h->c) == CONNECTION_OK; }
int32_t dbx_socket(uint64_t p) { HH; return PQsocket(h->c); }
int32_t dbx_wait(uint64_t p, int32_t for_write, int32_t ms) {
    HH; struct pollfd f = { PQsocket(h->c), for_write ? POLLOUT : POLLIN, 0 }; return poll(&f, 1, ms);
}
uint64_t dbx_error(uint64_t p, uint8_t *b, size_t cap) { HH; return out(PQerrorMessage(h->c), b, cap); }
int32_t dbx_send(uint64_t p, const uint8_t *q, size_t n) {
    HH; char *s = z(q, n); PQsetnonblocking(h->c, 1); int ok = PQsendQuery(h->c, s); free(s); PQflush(h->c); return ok;
}
int32_t dbx_consume(uint64_t p) { HH; PQflush(h->c); return PQconsumeInput(h->c); }
int32_t dbx_busy(uint64_t p) { HH; return PQisBusy(h->c); }
// -1: no more results; otherwise the ExecStatusType of the next result.
int32_t dbx_next(uint64_t p) {
    HH; if (h->r) PQclear(h->r); h->r = PQgetResult(h->c); return h->r ? (int32_t)PQresultStatus(h->r) : -1;
}
int32_t dbx_nrows(uint64_t p) { HH; return PQntuples(h->r); }
int32_t dbx_ncols(uint64_t p) { HH; return PQnfields(h->r); }
uint64_t dbx_colname(uint64_t p, int32_t c, uint8_t *b, size_t cap) { HH; return out(PQfname(h->r, c), b, cap); }
uint32_t dbx_coltable(uint64_t p, int32_t c) { HH; return PQftable(h->r, c); }
int32_t dbx_colnum(uint64_t p, int32_t c) { HH; return PQftablecol(h->r, c); }
int64_t dbx_len(uint64_t p, int32_t r, int32_t c) { HH; return PQgetisnull(h->r, r, c) ? -1 : PQgetlength(h->r, r, c); }
uint64_t dbx_value(uint64_t p, int32_t r, int32_t c, uint8_t *b, size_t cap) { HH; return out(PQgetvalue(h->r, r, c), b, cap); }
uint64_t dbx_sqlstate(uint64_t p, uint8_t *b, size_t cap) { HH; return out(PQresultErrorField(h->r, PG_DIAG_SQLSTATE), b, cap); }
uint64_t dbx_errpos(uint64_t p, uint8_t *b, size_t cap) { HH; return out(PQresultErrorField(h->r, PG_DIAG_STATEMENT_POSITION), b, cap); }
int32_t dbx_txstatus(uint64_t p) { HH; return PQtransactionStatus(h->c); }
int32_t dbx_cancel(uint64_t p) {
    HH; PGcancel *k = PQgetCancel(h->c); char e[256]; int ok = k && PQcancel(k, e, sizeof e); PQfreeCancel(k); return ok;
}
void dbx_finish(uint64_t p) { HH; if (h->r) PQclear(h->r); PQfinish(h->c); free(h); }
