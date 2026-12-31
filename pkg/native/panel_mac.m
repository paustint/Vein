// The system's file panel, shown without waiting for it. runModal would hold the main thread
// for as long as the panel is up, and for good if the panel, which another process draws,
// never came. As a sheet it leaves the event loop running. Main thread only.
#include "native.h"

#import <AppKit/AppKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

#if !__has_feature(objc_arc)
#error "panel_mac.m must be compiled with -fobjc-arc"
#endif

typedef enum { PANEL_NONE, PANEL_OPEN, PANEL_PICKED, PANEL_CANCELLED } PanelState;

static PanelState g_state = PANEL_NONE;
static NSSavePanel *g_panel; // An NSOpenPanel is one too.
static NSString *g_picked;
static NSTimeInterval g_since;

static NSString *text_of(const uint8_t *s, uint64_t n) {
    if (n == 0) return nil;
    return [[NSString alloc] initWithBytes:s length:(NSUInteger)n encoding:NSUTF8StringEncoding];
}

int32_t vein_native_panel_open(const uint8_t *title, uint64_t title_len, const uint8_t *dir, uint64_t dir_len,
                               const uint8_t *name, uint64_t name_len, const uint8_t *kinds, uint64_t kinds_len,
                               int32_t flags) {
    if (NSApp == nil || ![NSThread isMainThread]) return 0;
    if (g_state != PANEL_NONE) {
        // One that went with its window, or never came, must not keep the next from showing.
        bool gone = g_state == PANEL_OPEN && !g_panel.visible && NSProcessInfo.processInfo.systemUptime - g_since > 5.0;
        if (!gone) {
            [g_panel makeKeyAndOrderFront:nil];
            return 2;
        }
        vein_native_log("file panel: the last one is not on screen and is given up");
        g_state = PANEL_NONE;
        g_panel = nil;
    }
    @autoreleasepool {
        bool save = (flags & 1) != 0, folder = (flags & 2) != 0;
        NSTimeInterval began = NSProcessInfo.processInfo.systemUptime;
        vein_native_log("file panel: creating");
        NSSavePanel *panel = nil;
        if (save) {
            panel = [NSSavePanel savePanel];
            panel.canCreateDirectories = YES;
            NSString *suggested = text_of(name, name_len);
            if (suggested) panel.nameFieldStringValue = suggested;
        } else {
            NSOpenPanel *open = [NSOpenPanel openPanel];
            open.canChooseFiles = !folder;
            open.canChooseDirectories = folder;
            open.canCreateDirectories = folder;
            open.allowsMultipleSelection = NO;
            open.resolvesAliases = YES;
            panel = open;
        }
        if (!panel) return 0;
        NSString *heading = text_of(title, title_len);
        // A sheet has no title bar.
        if (heading) { panel.title = heading; panel.message = heading; }
        NSString *start = text_of(dir, dir_len);
        if (start) panel.directoryURL = [NSURL fileURLWithPath:start isDirectory:YES];
        NSMutableArray<UTType *> *types = [NSMutableArray array];
        for (NSString *ext in [text_of(kinds, kinds_len) componentsSeparatedByString:@"\n"]) {
            UTType *t = ext.length > 0 ? [UTType typeWithFilenameExtension:ext] : nil;
            if (t) [types addObject:t];
        }
        if (types.count > 0) panel.allowedContentTypes = types;

        g_state = PANEL_OPEN;
        g_panel = panel;
        g_since = began;
        g_picked = nil;
        __weak NSSavePanel *asked = panel;
        void (^done)(NSModalResponse) = ^(NSModalResponse answer) {
            if (asked == nil || asked != g_panel) return; // Given up meanwhile.
            NSString *path = answer == NSModalResponseOK ? asked.URL.path : nil;
            g_picked = path;
            g_state = path.length > 0 ? PANEL_PICKED : PANEL_CANCELLED;
            g_panel = nil;
        };
        NSWindow *window = NSApp.keyWindow ?: NSApp.mainWindow;
        if (window && window.visible && !window.attachedSheet && ![window isKindOfClass:[NSPanel class]])
            [panel beginSheetModalForWindow:window completionHandler:done];
        else
            [panel beginWithCompletionHandler:done];
        vein_native_log("file panel: requested in %d ms", (int)((NSProcessInfo.processInfo.systemUptime - began) * 1000.0));
        return 1;
    }
}

int64_t vein_native_panel_take(uint8_t *out, uint64_t cap) {
    if (g_state == PANEL_NONE) return -2;
    if (g_state == PANEL_OPEN) return -1;
    PanelState was = g_state;
    NSString *path = g_picked;
    g_state = PANEL_NONE;
    g_picked = nil;
    if (was == PANEL_CANCELLED) return 0;
    NSData *bytes = [path dataUsingEncoding:NSUTF8StringEncoding];
    if (bytes.length == 0 || bytes.length > cap) return -2;
    memcpy(out, bytes.bytes, bytes.length);
    return (int64_t)bytes.length;
}
