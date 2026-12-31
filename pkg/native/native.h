#ifndef VEIN_NATIVE_H
#define VEIN_NATIVE_H
#include <stdint.h>

int32_t vein_native_watch(const uint8_t *path, uint64_t len, int32_t stall_ms);
void vein_native_doing(const uint8_t *what, uint64_t len);
int32_t vein_native_panel_open(const uint8_t *title, uint64_t title_len, const uint8_t *dir, uint64_t dir_len,
                               const uint8_t *name, uint64_t name_len, const uint8_t *kinds, uint64_t kinds_len,
                               int32_t flags);
int64_t vein_native_panel_take(uint8_t *out, uint64_t cap);

// Adds one line to the log. Not for a signal handler.
void vein_native_log(const char *format, ...) __attribute__((format(printf, 1, 2)));
#endif
