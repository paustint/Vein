// Vein: which key chords belong to macOS and not to the app.
// Vendored patch over Blood `ui`; see vendor/README.md. Plain C, so that
// scripts/vein-keys-test.sh can test it where there is no AppKit.
#ifndef VEIN_KEYS_H
#define VEIN_KEYS_H

#include <stdbool.h>
#include <stdint.h>

enum { VEIN_SHIFT = 1u, VEIN_CTRL = 2u, VEIN_OPT = 4u, VEIN_CMD = 8u };

typedef enum {
    VEIN_KEY_APP = 0,    // The app's own, bound or not.
    VEIN_KEY_SYSTEM,     // Handed to AppKit: lock screen, log out, Help search, F-keys.
    VEIN_KEY_NEXT_WINDOW,
    VEIN_KEY_PREV_WINDOW,
} VeinKeyOwner;

// Physical key code of the key beside 1 (HIToolbox/Events.h), the same on every layout.
#define VEIN_KC_GRAVE 50u

static inline bool vein_is_function_key(uint32_t kc) {
    switch (kc) {
        case 122: case 120: case 99: case 118: case 96: case 97:   // F1-F6
        case 98: case 100: case 101: case 109: case 103: case 111: // F7-F12
            return true;
        default: return false;
    }
}

// Return, Enter, Delete, Forward Delete, Home, End, Page Up, Page Down, the arrows, Tab, Escape:
// with Option or Control these are the editor's and the grid's.
static inline bool vein_is_editing_key(uint32_t kc) {
    switch (kc) {
        case 36: case 76: case 51: case 117: case 115: case 119: case 116: case 121:
        case 123: case 124: case 125: case 126: case 48: case 53:
            return true;
        default: return false;
    }
}

// `ch`: what the key types with only Command held, lower case. `shifted`: with its Shift too.
static inline VeinKeyOwner vein_key_owner(uint32_t mods, uint32_t kc, uint32_t ch, uint32_t shifted) {
    bool cmd = (mods & VEIN_CMD) != 0u, ctrl = (mods & VEIN_CTRL) != 0u;
    bool opt = (mods & VEIN_OPT) != 0u, shift = (mods & VEIN_SHIFT) != 0u;
    if (vein_is_function_key(kc)) return (cmd || ctrl) ? VEIN_KEY_SYSTEM : VEIN_KEY_APP;
    if (!cmd) return VEIN_KEY_APP;
    if (ctrl || opt) return vein_is_editing_key(kc) ? VEIN_KEY_APP : VEIN_KEY_SYSTEM;
    // The key that types a backtick; where none does without a dead key, the one in its place,
    // unless that types something the app may bind.
    bool bindable = (ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9') || ch == '\\' || ch == '/'
        || ch == '[' || ch == ']' || ch == ',' || ch == '.' || ch == '-' || ch == '=' || ch == '+';
    if (ch == '`' || ch == '~' || (kc == VEIN_KC_GRAVE && !bindable))
        return shift ? VEIN_KEY_PREV_WINDOW : VEIN_KEY_NEXT_WINDOW;
    if (shift && ch == 'q') return VEIN_KEY_SYSTEM; // Log out.
    if (shift && shifted == '?') return VEIN_KEY_SYSTEM; // Search in the Help menu.
    return VEIN_KEY_APP;
}

#endif
