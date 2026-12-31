// The stall watch and the crash record. Both write to the app log by its path, since the
// app may have moved the old file aside. See native.blood.
#include "native.h"

#include <execinfo.h>
#include <fcntl.h>
#include <pthread.h>
#include <signal.h>
#include <stdarg.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#ifdef __APPLE__
#include <dispatch/dispatch.h>
#include <spawn.h>
#include <stdatomic.h>
#include <sys/wait.h>
extern char **environ;
#endif

static char g_path[1024];
static int g_stall_ms;

static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;
static char g_doing[160];      // Empty while the main thread waits for events.
static uint64_t g_turn;        // Counts each start of something.
static int64_t g_since;

static int64_t now_ms(void) {
    struct timespec t;
#ifdef __APPLE__
    clock_gettime(CLOCK_UPTIME_RAW, &t); // Stands still while the Mac sleeps.
#else
    clock_gettime(CLOCK_MONOTONIC, &t);
#endif
    return (int64_t)t.tv_sec * 1000 + t.tv_nsec / 1000000;
}

static int open_log(void) { return open(g_path, O_WRONLY | O_CREAT | O_APPEND | O_CLOEXEC, 0600); }

static void put(int fd, const char *s, size_t n) {
    while (n > 0) {
        ssize_t w = write(fd, s, n);
        if (w <= 0) return;
        s += w;
        n -= (size_t)w;
    }
}

void vein_native_log(const char *format, ...) {
    if (g_path[0] == 0) return;
    char line[1200];
    struct timespec t;
    struct tm utc;
    clock_gettime(CLOCK_REALTIME, &t);
    gmtime_r(&t.tv_sec, &utc);
    size_t n = strftime(line, sizeof line, "%Y-%m-%dT%H:%M:%S", &utc);
    n += (size_t)snprintf(line + n, sizeof line - n, ".%03dZ ", (int)(t.tv_nsec / 1000000));
    va_list args;
    va_start(args, format);
    int more = vsnprintf(line + n, sizeof line - n - 1, format, args);
    va_end(args);
    if (more < 0) return;
    n += (size_t)more;
    if (n > sizeof line - 2) n = sizeof line - 2;
    for (size_t i = 0; i < n; i++) if ((unsigned char)line[i] < 32) line[i] = ' ';
    line[n++] = '\n';
    int fd = open_log();
    if (fd < 0) return;
    put(fd, line, n);
    close(fd);
}

void vein_native_doing(const uint8_t *what, uint64_t len) {
    size_t n = len < sizeof g_doing - 1 ? (size_t)len : sizeof g_doing - 1;
    pthread_mutex_lock(&g_mu);
    memcpy(g_doing, what, n);
    g_doing[n] = 0;
    g_turn++;
    g_since = now_ms();
    pthread_mutex_unlock(&g_mu);
}

#ifdef __APPLE__
// Where every thread is, in a file of its own beside the log: names of functions, no data.
static void take_sample(void) {
    static int64_t last;
    if (last != 0 && now_ms() - last < 600000) return;
    last = now_ms();
    char file[1100], pid[24];
    snprintf(file, sizeof file, "%s.stall.txt", g_path);
    snprintf(pid, sizeof pid, "%d", (int)getpid());
    int fd = open(file, O_WRONLY | O_CREAT | O_TRUNC | O_CLOEXEC, 0600);
    if (fd >= 0) close(fd);
    char *argv[] = { "/usr/bin/sample", pid, "1", "-mayDie", "-file", file, NULL };
    pid_t child;
    posix_spawn_file_actions_t to;
    posix_spawn_file_actions_init(&to);
    posix_spawn_file_actions_addopen(&to, 1, "/dev/null", O_WRONLY, 0);
    posix_spawn_file_actions_addopen(&to, 2, "/dev/null", O_WRONLY, 0);
    int failed = posix_spawn(&child, argv[0], &to, NULL, argv, environ);
    posix_spawn_file_actions_destroy(&to);
    if (failed) return;
    int status = 0;
    waitpid(child, &status, 0);
    vein_native_log("stall: call stacks written to %s", file);
}
#endif

#ifdef __APPLE__
// The main queue is served whenever the app waits for events. A block that stays on it
// means that the main thread is inside something, AppKit included.
static _Atomic int64_t g_asked; // When the block was sent; 0 once it ran.
static void answered(void *unused) { (void)unused; atomic_store(&g_asked, 0); }

static void ask_main_thread(bool told_already) {
    static int64_t stalled;
    int64_t asked = atomic_load(&g_asked), now = now_ms();
    if (asked == 0) {
        if (stalled != 0) vein_native_log("stall: the event loop answers again after %lld ms", (long long)(now - stalled));
        stalled = 0;
        atomic_store(&g_asked, now);
        dispatch_async_f(dispatch_get_main_queue(), NULL, answered);
    } else if (stalled == 0 && now - asked >= g_stall_ms && !told_already) {
        stalled = asked;
        vein_native_log("stall: the event loop has not answered for %d ms", g_stall_ms);
        take_sample();
    }
}
#endif

static void *watch(void *unused) {
    (void)unused;
    uint64_t told = 0;
    int64_t told_since = 0;
    char what[sizeof g_doing];
    for (;;) {
        usleep((useconds_t)(g_stall_ms > 800 ? 200 : g_stall_ms / 4 + 1) * 1000);
        pthread_mutex_lock(&g_mu);
        uint64_t turn = g_turn;
        int64_t since = g_since;
        bool busy = g_doing[0] != 0;
        if (told == 0 && busy) memcpy(what, g_doing, sizeof what);
        pthread_mutex_unlock(&g_mu);
#ifdef __APPLE__
        ask_main_thread(told != 0);
#endif
        if (told != 0 && turn != told) {
            // To within one look: when it ended is when the next thing began.
            vein_native_log("stall: over after %lld ms (%s)", (long long)(since - told_since), what);
            told = 0;
        } else if (told == 0 && busy && now_ms() - since >= g_stall_ms) {
            told = turn;
            told_since = since;
            vein_native_log("stall: no answer for %d ms (%s)", g_stall_ms, what);
#ifdef __APPLE__
            take_sample();
#endif
        }
    }
    return NULL;
}

static const int g_signals[] = { SIGSEGV, SIGBUS, SIGILL, SIGFPE, SIGABRT, SIGTRAP };
enum { SIGNALS = sizeof g_signals / sizeof *g_signals };
static struct sigaction g_before[SIGNALS];

// Only what a signal handler may call, but for backtrace, which `vein_native_watch` has
// already called once so that nothing is left for it to load.
static void crashed(int sig) {
    int fd = open_log();
    if (fd >= 0) {
        char line[] = "crash: signal 00\n";
        line[14] = (char)('0' + sig / 10 % 10);
        line[15] = (char)('0' + sig % 10);
        put(fd, line, sizeof line - 1);
        void *at[64];
        backtrace_symbols_fd(at, backtrace(at, 64), fd);
        close(fd);
    }
    // Then as it would have gone: the system's own report, and the exit status.
    for (int i = 0; i < SIGNALS; i++) if (g_signals[i] == sig) sigaction(sig, &g_before[i], NULL);
    raise(sig);
}

int32_t vein_native_watch(const uint8_t *path, uint64_t len, int32_t stall_ms) {
    if (g_path[0] != 0 || len == 0 || len >= sizeof g_path || stall_ms <= 0) return 0;
    memcpy(g_path, path, (size_t)len);
    g_path[len] = 0;
    g_stall_ms = stall_ms;
    setenv("VEIN_LOG_FILE", g_path, 1);
    void *at[4];
    (void)backtrace(at, 4);
    static char stack[65536]; // A stack that overflowed cannot hold the handler.
    stack_t alt = { .ss_sp = stack, .ss_size = sizeof stack };
    bool own_stack = sigaltstack(&alt, NULL) == 0;
    for (int i = 0; i < SIGNALS; i++) {
        struct sigaction a;
        memset(&a, 0, sizeof a);
        a.sa_handler = crashed;
        a.sa_flags = SA_RESETHAND | (own_stack ? SA_ONSTACK : 0);
        sigaction(g_signals[i], &a, &g_before[i]);
    }
    pthread_t t;
    if (pthread_create(&t, NULL, watch, NULL) != 0) return 0;
    pthread_detach(t);
    return 1;
}

#ifndef __APPLE__
int32_t vein_native_panel_open(const uint8_t *title, uint64_t title_len, const uint8_t *dir, uint64_t dir_len,
                               const uint8_t *name, uint64_t name_len, const uint8_t *kinds, uint64_t kinds_len,
                               int32_t flags) {
    (void)title; (void)title_len; (void)dir; (void)dir_len; (void)name; (void)name_len;
    (void)kinds; (void)kinds_len; (void)flags;
    return 0;
}
int64_t vein_native_panel_take(uint8_t *out, uint64_t cap) { (void)out; (void)cap; return -2; }
#endif
