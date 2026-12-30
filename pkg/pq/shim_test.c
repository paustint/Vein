// Tests for what Blood cannot reach in shim.c. Run with scripts/shim-test.sh, which
// needs the local test Postgres (scripts/pg-test.sh start).
#include <libpq-fe.h>
static int fail_flush;
static int test_flush(PGconn *c) { return fail_flush ? -1 : PQflush(c); }
#define PQflush test_flush
#include "shim.c"

#include <signal.h>
#include <stdio.h>
#include <sys/stat.h>
#include <sys/time.h>

#define CHECK(x) do { if (!(x)) { fprintf(stderr, "FAIL line %d: %s\n", __LINE__, #x); exit(1); } } while (0)

static void on_alarm(int sig) { (void)sig; }

static uint64_t connect_to(const char *info) {
    uint64_t p = dbx_connect_start((const uint8_t *)info, strlen(info), 0);
    while (dbx_resolving(p)) usleep(1000);
    int want_write = 1;
    for (int i = 0; i < 1000; i++) {
        if (!dbx_wait(p, want_write, 10)) continue;
        int s = dbx_connect_poll(p);
        if (s == PGRES_POLLING_OK || s == PGRES_POLLING_FAILED) break;
        want_write = s == PGRES_POLLING_WRITING;
    }
    CHECK(dbx_status_ok(p));
    return p;
}
static void send(uint64_t p, const char *sql) { CHECK(dbx_send(p, (const uint8_t *)sql, strlen(sql), NULL, 0, -1)); }

// A signal every few milliseconds must neither end a wait early nor stretch it.
static void interrupted_wait(const char *dsn) {
    uint64_t p = connect_to(dsn);
    struct sigaction sa = { .sa_handler = on_alarm };  // no SA_RESTART
    sigaction(SIGALRM, &sa, NULL);
    struct itimerval every = { { 0, 5000 }, { 0, 5000 } }, off = { { 0, 0 }, { 0, 0 } };
    setitimer(ITIMER_REAL, &every, NULL);
    int64_t start = now_ms();
    CHECK(dbx_wait(p, 0, 200) == 0);  // nothing to read: a timeout, not "ready"
    int64_t took = now_ms() - start;
    setitimer(ITIMER_REAL, &off, NULL);
    CHECK(took >= 190 && took < 2000);
    dbx_finish(p);
}

static void failed_write(const char *dsn) {
    uint64_t p = connect_to(dsn);
    fail_flush = 1;
    send(p, "select 1");
    fail_flush = 0;
    CHECK(dbx_flush(p) == -1);  // kept, not forgotten after the first report
    CHECK(!dbx_status_ok(p));
    CHECK(!dbx_send(p, (const uint8_t *)"select 2", 8, NULL, 0, -1));
    dbx_finish(p);
}

// The cancel connects anew: take the socket's name away and it cannot.
static void undeliverable_cancel(void) {
    char dir[] = "/tmp/dbx-shim-XXXXXX", link[128], dsn[256];
    CHECK(mkdtemp(dir));
    snprintf(link, sizeof link, "%s/.s.PGSQL.54329", dir);
    CHECK(symlink("/tmp/.s.PGSQL.54329", link) == 0);
    snprintf(dsn, sizeof dsn, "host=%s port=54329 user=postgres password=testpw dbname=postgres", dir);
    uint64_t p = connect_to(dsn);
    send(p, "select pg_sleep(1)");
    CHECK(unlink(link) == 0 && rmdir(dir) == 0);
    CHECK(dbx_cancel(p, 0));
    for (int i = 0; i < 2000 && dbx_cancelling(p); i++) usleep(1000);
    CHECK(!dbx_cancelling(p));
    uint8_t why[256];
    CHECK(dbx_cancel_failure(p, why, sizeof why) > 0);
    CHECK(dbx_cancel_failure(p, why, sizeof why) == 0);
    dbx_finish(p);
}

static int put_all(uint64_t p, const char *s, int times) {
    int r = 1;
    for (int i = 0; i < times && r == 1; i++) {
        while ((r = dbx_copy_put(p, (const uint8_t *)s, strlen(s))) == 0) dbx_wait(p, 1, 100);
    }
    return r;
}
static void result_is(uint64_t p, int want, int64_t rows) {
    while (dbx_flush(p) == 1) dbx_wait(p, 1, 100);
    uint64_t r = dbx_next_result(p);
    CHECK(r && dbx_res_status(r) == want && dbx_res_affected(r) == rows);
    dbx_res_clear(r);
    CHECK(!dbx_next_result(p));
}
static void begin_copy(uint64_t p) {
    send(p, "copy shim_copy from stdin");
    while (dbx_flush(p) == 1) dbx_wait(p, 1, 100);
    uint64_t r = dbx_next_result(p);
    CHECK(r && dbx_res_status(r) == PGRES_COPY_IN);
    dbx_res_clear(r);
}

static void copy_in(const char *dsn) {
    uint64_t p = connect_to(dsn);
    send(p, "create temp table shim_copy(n int)");
    result_is(p, PGRES_COMMAND_OK, 0);
    begin_copy(p);
    CHECK(put_all(p, "7\n", 1000) == 1);
    CHECK(dbx_copy_end(p, NULL, 0) == 1);
    result_is(p, PGRES_COMMAND_OK, 1000);
    // Given up on this side: nothing is kept.
    begin_copy(p);
    CHECK(put_all(p, "8\n", 10) == 1);
    CHECK(dbx_copy_end(p, (const uint8_t *)"no more", 7) == 1);
    result_is(p, PGRES_FATAL_ERROR, 0);
    // The server refuses a row early: it is noticed while there is still a lot to send.
    begin_copy(p);
    CHECK(put_all(p, "x\n", 100000) >= 1);
    int r = 1;
    for (int i = 0; i < 300 && r == 1; i++) { r = put_all(p, "9\n", 10); usleep(10000); }
    CHECK(r == 2);
    CHECK(dbx_copy_end(p, (const uint8_t *)"stopped", 7) == 1);
    result_is(p, PGRES_FATAL_ERROR, 0);
    CHECK(dbx_status_ok(p));
    dbx_finish(p);
}

int main(void) {
    const char *dsn = "host=127.0.0.1 port=54329 user=postgres password=testpw dbname=postgres";
    interrupted_wait(dsn);
    failed_write(dsn);
    undeliverable_cancel();
    copy_in(dsn);
    puts("shim: ok");
    return 0;
}
