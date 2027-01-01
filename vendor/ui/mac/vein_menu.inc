// Vein: native menu bar, About panel and traffic-light placement.
// Vendored patch over Blood `ui` 0.0.26; see vendor/README.md. Included by shell_mac.m.
//
// A menu item does not need its own message into Blood: it posts the same key chord its
// shortcut names, so the app's existing key bindings (pkg/app/draw.blood) handle both.

#include "vein_keys.h"

#define VEIN_VERSION @"0.1.0"
#define VEIN_WEBSITE @"https://github.com/paustint/Vein"
// Height of the app's title row in points (docs/spec/DESIGN.md); the traffic lights centre in it.
#define VEIN_TITLE_ROW_PT 38.0

// Physical key codes of the named keys the menu posts.
#define VEIN_CH_RETURN 13

@interface VeinMenuTarget : NSObject <NSMenuItemValidation>
- (void)veinChord:(NSMenuItem *)sender;
- (void)veinAbout:(id)sender;
- (void)veinWebsite:(id)sender;
- (void)veinOpenLog:(id)sender;
- (void)veinRevealLog:(id)sender;
- (void)veinNextWindow:(id)sender;
- (void)veinPrevWindow:(id)sender;
@end

// The app's windows that can come to the front in this space, in the order they were made.
static NSArray<NSWindow *> *vein_window_ring(void) {
    NSMutableArray<NSWindow *> *ring = [NSMutableArray array];
    for (NSWindow *w in NSApp.windows) {
        if (![w.delegate isKindOfClass:[UiWinDelegate class]] || [w isKindOfClass:[NSPanel class]]) continue;
        if (!w.visible || w.miniaturized || !w.onActiveSpace || !w.canBecomeKeyWindow) continue;
        [ring addObject:w];
    }
    [ring sortUsingComparator:^NSComparisonResult(NSWindow *a, NSWindow *b) {
        if (a.windowNumber == b.windowNumber) return NSOrderedSame;
        return a.windowNumber < b.windowNumber ? NSOrderedAscending : NSOrderedDescending;
    }];
    return ring;
}

// The window after (or before) the key one, or nil when there is no other.
static NSWindow *vein_other_window(bool back) {
    if (NSApp.modalWindow) return nil;
    NSArray<NSWindow *> *ring = vein_window_ring();
    NSUInteger n = ring.count;
    if (n == 0) return nil;
    NSWindow *key = NSApp.keyWindow;
    NSUInteger at = key ? [ring indexOfObjectIdenticalTo:key] : NSNotFound;
    // The About panel is key, or nothing is: any window of the app's will do.
    if (at == NSNotFound) return ring[0];
    if (n == 1) return nil;
    return ring[(at + (back ? n - 1 : 1)) % n];
}

// No shell may be borrowed here: becoming key calls back into the window's delegate.
static void vein_cycle_windows(bool back) {
    [vein_other_window(back) makeKeyAndOrderFront:nil];
}

// The app says where its log is (pkg/native/watch.c).
static NSURL *vein_log_url(void) {
    const char *path = getenv("VEIN_LOG_FILE");
    return path && *path ? [NSURL fileURLWithPath:@(path)] : nil;
}

@implementation VeinMenuTarget
- (void)veinOpenLog:(id)sender {
    (void)sender;
    NSURL *log = vein_log_url();
    if (log) [[NSWorkspace sharedWorkspace] openURL:log];
}
- (void)veinRevealLog:(id)sender {
    (void)sender;
    NSURL *log = vein_log_url();
    if (log) [[NSWorkspace sharedWorkspace] activateFileViewerSelectingURLs:@[ log ]];
}
- (void)veinNextWindow:(id)sender { (void)sender; vein_cycle_windows(false); }
- (void)veinPrevWindow:(id)sender { (void)sender; vein_cycle_windows(true); }

- (void)veinChord:(NSMenuItem *)sender {
    uint32_t tag = (uint32_t)sender.tag;
    uint32_t mods = tag >> 24;
    int32_t kc = (int32_t)((tag >> 16) & 0xFFu);
    int32_t ch = (int32_t)(tag & 0xFFFFu);
    // Only the key window: a command must not act on a window behind it.
    NSWindow *win = NSApp.keyWindow;
    NSEvent *cause = NSApp.currentEvent;
    if (cause && cause.type == NSEventTypeKeyDown && cause.isARepeat) {
        // Cmd+S twice is review then apply: a held key must not do the second.
        if (ch == 's' && mods == UI_MOD_CMD) return;
        mods |= UI_MOD_REPEAT;
    }
    uint64_t handle = 0uLL;
    MacShell *s = borrow_shell_for_nswindow(win, &handle);
    if (!s) {
        // The About panel or a file dialog is key: Cmd+W still closes it.
        if (ch == 'w' && mods == UI_MOD_CMD) [win performClose:nil];
        return;
    }
    bool wake = false;
    if (!ui_shell_core_is_closing(&s->core)) {
        HostEvent ev = {
            .kind = UI_INBOX_EV_KEY,
            .mods = mods,
            .a = ch,
            .b = kc,
            .t_ns = shell_now_ns(s),
        };
        wake = inbox_push(s, ev) && !s->headless && !tl_live_poll.in_appkit_send;
    }
    end_shell_borrow(s);
    if (wake) post_wakeup_event();
}

// Disables commands that no app window would receive (About panel, file dialog, no window).
- (BOOL)validateMenuItem:(NSMenuItem *)item {
    if (item.action == @selector(veinNextWindow:) || item.action == @selector(veinPrevWindow:))
        return vein_other_window(false) != nil;
    if (item.action == @selector(veinOpenLog:) || item.action == @selector(veinRevealLog:))
        return vein_log_url() != nil;
    if (item.action != @selector(veinChord:)) return YES;
    NSWindow *win = NSApp.keyWindow;
    if (!win) return NO;
    uint64_t handle = 0uLL;
    MacShell *s = borrow_shell_for_nswindow(win, &handle);
    if (s) {
        end_shell_borrow(s);
        return YES;
    }
    uint32_t tag = (uint32_t)item.tag;
    return (tag & 0xFFFFu) == 'w' && (tag >> 24) == UI_MOD_CMD; // still closes that window
}

- (void)veinAbout:(id)sender {
    (void)sender;
    NSBundle *bundle = [NSBundle mainBundle];
    NSString *version = [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
    if (!version) version = VEIN_VERSION;

    // Licence notices are written into the bundle by scripts/mac-app.sh.
    NSString *notices = nil;
    NSString *path = [bundle pathForResource:@"Credits" ofType:@"txt"];
    if (path) notices = [NSString stringWithContentsOfFile:path encoding:NSUTF8StringEncoding error:NULL];
    if (!notices) notices = @"Built with the Blood ui toolkit (MIT, \u00a9 Anomaly).";

    NSString *body = [NSString stringWithFormat:@"A PostgreSQL client for macOS, written in Blood.\n\n%@\n\n%@",
                      VEIN_WEBSITE, notices];
    NSMutableParagraphStyle *centred = [[NSMutableParagraphStyle alloc] init];
    centred.alignment = NSTextAlignmentCenter;
    NSDictionary *attrs = @{
        NSFontAttributeName : [NSFont systemFontOfSize:[NSFont smallSystemFontSize]],
        NSForegroundColorAttributeName : [NSColor labelColor],
        NSParagraphStyleAttributeName : centred,
    };
    NSMutableAttributedString *credits = [[NSMutableAttributedString alloc] initWithString:body attributes:attrs];
    [credits addAttribute:NSLinkAttributeName
                    value:[NSURL URLWithString:VEIN_WEBSITE]
                    range:[body rangeOfString:VEIN_WEBSITE]];
    [NSApp orderFrontStandardAboutPanelWithOptions:@{
        NSAboutPanelOptionApplicationName : @"Vein",
        NSAboutPanelOptionApplicationVersion : version,
        NSAboutPanelOptionVersion : @"",
        NSAboutPanelOptionCredits : credits,
    }];
}

- (void)veinWebsite:(id)sender {
    (void)sender;
    [[NSWorkspace sharedWorkspace] openURL:[NSURL URLWithString:VEIN_WEBSITE]];
}
@end

static VeinMenuTarget *g_vein_target;

static NSMenuItem *vein_item(NSMenu *menu, NSInteger at, NSString *title, SEL action,
                             NSString *key, NSEventModifierFlags flags) {
    NSMenuItem *it = [[NSMenuItem alloc] initWithTitle:title action:action keyEquivalent:key];
    it.keyEquivalentModifierMask = flags;
    it.target = g_vein_target;
    [menu insertItem:it atIndex:at];
    return it;
}

// An item that posts Cmd (and maybe Shift) + `ch` to the key window.
static void vein_chord(NSMenu *menu, NSInteger at, NSString *title, NSString *key,
                       bool shift, int32_t ch, int32_t kc) {
    NSEventModifierFlags flags = NSEventModifierFlagCommand | (shift ? NSEventModifierFlagShift : 0);
    uint32_t mods = UI_MOD_CMD | (shift ? UI_MOD_SHIFT : 0u);
    NSMenuItem *it = vein_item(menu, at, title, @selector(veinChord:), key, flags);
    it.tag = (NSInteger)((mods << 24) | ((uint32_t)kc << 16) | (uint32_t)ch);
}

static NSMenu *vein_new_menu(NSMenu *bar, NSInteger at, NSString *title) {
    NSMenuItem *top = [[NSMenuItem alloc] init];
    NSMenu *menu = [[NSMenu alloc] initWithTitle:title];
    top.submenu = menu;
    [bar insertItem:top atIndex:at];
    return menu;
}

static void vein_separator(NSMenu *menu, NSInteger at) {
    [menu insertItem:[NSMenuItem separatorItem] atIndex:at];
}

// Extends what build_native_menus made: App, Edit, View, Window.
static void vein_install_menus(void) {
    NSMenu *bar = [NSApp mainMenu];
    if (!bar || bar.numberOfItems != 4) return;
    g_vein_target = [[VeinMenuTarget alloc] init];
    NSMenu *appMenu = [bar itemAtIndex:0].submenu;
    NSMenu *editMenu = [bar itemAtIndex:1].submenu;
    NSMenu *viewMenu = [bar itemAtIndex:2].submenu;
    NSMenu *winMenu = [bar itemAtIndex:3].submenu;

    // The toolkit names these after the first window's title; use the app's name.
    for (NSMenuItem *it in appMenu.itemArray) {
        if (it.action == @selector(hide:)) it.title = @"Hide Vein";
        if (it.action == @selector(cmdQuit:)) it.title = @"Quit Vein";
    }
    vein_item(appMenu, 0, @"About Vein", @selector(veinAbout:), @"", 0);
    vein_separator(appMenu, 1);
    // Vein has no separate settings window: its settings are commands in the palette.
    vein_chord(appMenu, 2, @"Settings and Commands\u2026", @",", false, 'p', kVK_ANSI_P);
    vein_separator(appMenu, 3);

    NSMenu *file = vein_new_menu(bar, 1, @"File");
    vein_chord(file, 0, @"New Window", @"n", false, 'n', kVK_ANSI_N);
    vein_chord(file, 1, @"New Query", @"t", false, 't', kVK_ANSI_T);
    vein_chord(file, 2, @"Open SQL File\u2026", @"o", false, 'o', kVK_ANSI_O);
    vein_separator(file, 3);
    vein_chord(file, 4, @"Review or Apply Changes\u2026", @"s", false, 's', kVK_ANSI_S);
    vein_separator(file, 5);
    vein_chord(file, 6, @"Close Tab", @"w", false, 'w', kVK_ANSI_W);

    vein_separator(editMenu, editMenu.numberOfItems);
    vein_chord(editMenu, editMenu.numberOfItems, @"Find Table\u2026", @"f", true, 'f', kVK_ANSI_F);
    vein_chord(editMenu, editMenu.numberOfItems, @"Find\u2026", @"f", false, 'f', kVK_ANSI_F);
    vein_chord(editMenu, editMenu.numberOfItems, @"Filter with WHERE\u2026", @"e", false, 'e', kVK_ANSI_E);

    vein_chord(viewMenu, 0, @"Command Palette\u2026", @"p", false, 'p', kVK_ANSI_P);
    vein_chord(viewMenu, 1, @"Reload", @"r", false, 'r', kVK_ANSI_R);
    vein_chord(viewMenu, 2, @"Record Sidebar", @"i", false, 'i', kVK_ANSI_I);
    vein_chord(viewMenu, 3, @"Statement Log", @"l", true, 'l', kVK_ANSI_L);
    vein_chord(viewMenu, 4, @"Filter Schemas", @"l", false, 'l', kVK_ANSI_L);
    vein_separator(viewMenu, 5);
    vein_chord(viewMenu, 6, @"Show Previous Tab", @"{", false, '[', kVK_ANSI_LeftBracket);
    vein_chord(viewMenu, 7, @"Show Next Tab", @"}", false, ']', kVK_ANSI_RightBracket);
    // Shifted punctuation is named by the shifted character; post the chord with Shift.
    for (NSInteger i = 6; i <= 7; i++) {
        NSMenuItem *it = [viewMenu itemAtIndex:i];
        it.tag |= (NSInteger)(UI_MOD_SHIFT << 24);
    }
    vein_separator(viewMenu, 8);

    NSMenu *query = vein_new_menu(bar, 4, @"Query");
    vein_chord(query, 0, @"Run Statement", @"\r", false, VEIN_CH_RETURN, kVK_Return);
    vein_chord(query, 1, @"Run All", @"\r", true, VEIN_CH_RETURN, kVK_Return);
    vein_chord(query, 2, @"Stop", @".", false, '.', kVK_ANSI_Period);
    vein_separator(query, 3);
    vein_chord(query, 4, @"Complete", @"j", false, 'j', kVK_ANSI_J);
    vein_chord(query, 5, @"Query History\u2026", @"y", false, 'y', kVK_ANSI_Y);

    // Cmd+W is Close Tab (the app closes the window when no tab is left), so the
    // window's own Close moves to Cmd+Shift+W.
    g_close_menu_item.title = @"Close Window";
    g_close_menu_item.keyEquivalent = @"w";
    g_close_menu_item.keyEquivalentModifierMask = NSEventModifierFlagCommand | NSEventModifierFlagShift;
    [winMenu addItem:[NSMenuItem separatorItem]];
    vein_item(winMenu, winMenu.numberOfItems, @"Next Window", @selector(veinNextWindow:), @"`",
              NSEventModifierFlagCommand);
    vein_item(winMenu, winMenu.numberOfItems, @"Previous Window", @selector(veinPrevWindow:), @"~",
              NSEventModifierFlagCommand);
    [winMenu addItem:[NSMenuItem separatorItem]];
    [winMenu addItemWithTitle:@"Bring All to Front" action:@selector(arrangeInFront:) keyEquivalent:@""];

    NSMenu *help = vein_new_menu(bar, bar.numberOfItems, @"Help");
    vein_item(help, 0, @"Vein on GitHub", @selector(veinWebsite:), @"", 0);
    vein_separator(help, 1);
    vein_item(help, 2, @"Open Log", @selector(veinOpenLog:), @"", 0);
    vein_item(help, 3, @"Reveal Log in Finder", @selector(veinRevealLog:), @"", 0);
    NSApp.helpMenu = help;
}

// The window is full-size-content with a transparent title bar, so the app draws its own
// title row under the traffic lights. AppKit centres the lights in a 28 pt bar; make the
// title bar as tall as the app's row and centre them in that. No NSToolbar: a toolbar
// takes the clicks meant for the controls in the title row.
//
// The views above the buttons are private to AppKit, so nothing is assumed about them:
// points are converted from window coordinates, and if the hierarchy is not the expected
// one the buttons are left where AppKit put them.
static void vein_place_traffic_lights(NSWindow *win) {
    if (![NSThread isMainThread]) return;
    if (!win || ![win.delegate isKindOfClass:[UiWinDelegate class]]) return;
    if ([win isKindOfClass:[NSPanel class]] || win.toolbar != nil) return;
    if ((win.styleMask & NSWindowStyleMaskFullScreen) != 0) return;
    NSButton *buttons[3] = {
        [win standardWindowButton:NSWindowCloseButton],
        [win standardWindowButton:NSWindowMiniaturizeButton],
        [win standardWindowButton:NSWindowZoomButton],
    };
    NSView *titlebar = buttons[0].superview;
    NSView *container = titlebar.superview;
    if (!container || !container.superview || container == win.contentView) return;
    CGFloat top = win.frame.size.height;

    NSRect in_window = [container.superview convertRect:container.frame toView:nil];
    in_window.origin.y = top - VEIN_TITLE_ROW_PT;
    in_window.size.height = VEIN_TITLE_ROW_PT;
    NSRect bar = [container.superview convertRect:in_window fromView:nil];
    if (!NSEqualRects(bar, container.frame)) container.frame = bar;

    for (int i = 0; i < 3; i++) {
        NSButton *b = buttons[i];
        if (!b || b.superview != titlebar) continue;
        NSRect at = [titlebar convertRect:b.frame toView:nil];
        at.origin.y = top - floor((VEIN_TITLE_ROW_PT + at.size.height) / 2.0);
        NSRect want = [titlebar convertRect:at fromView:nil];
        // A button outside its parent is drawn but cannot be clicked.
        if (!NSContainsRect(titlebar.bounds, want)) continue;
        if (!NSEqualPoints(want.origin, b.frame.origin)) [b setFrameOrigin:want.origin];
    }
}

// AppKit re-lays the title bar out on resize, focus, title changes and leaving full screen.
static void vein_watch_windows(void) {
    NSArray<NSNotificationName> *names = @[
        NSWindowDidResizeNotification, NSWindowDidBecomeKeyNotification,
        NSWindowDidResignKeyNotification, NSWindowDidExitFullScreenNotification,
        NSWindowDidUpdateNotification,
    ];
    for (NSNotificationName name in names) {
        [[NSNotificationCenter defaultCenter] addObserverForName:name
                                                          object:nil
                                                           queue:nil
                                                      usingBlock:^(NSNotification *n) {
            vein_place_traffic_lights((NSWindow *)n.object);
        }];
    }
}

static uint32_t vein_first_char(NSString *s) {
    return s.length > 0 ? (uint32_t)[s characterAtIndex:0] : 0u;
}

// A chord that no menu item took: whether macOS had it instead of the app, which would
// swallow it. AppKit's own handling of what is sent on ends in the system's shortcuts.
static bool vein_takes_key(NSEvent *e) {
    if (!e || e.type != NSEventTypeKeyDown) return false;
    NSEventModifierFlags f = e.modifierFlags;
    uint32_t mods = ((f & NSEventModifierFlagShift) ? VEIN_SHIFT : 0u)
        | ((f & NSEventModifierFlagControl) ? VEIN_CTRL : 0u)
        | ((f & NSEventModifierFlagOption) ? VEIN_OPT : 0u)
        | ((f & NSEventModifierFlagCommand) ? VEIN_CMD : 0u);
    uint32_t ch = vein_first_char([e charactersByApplyingModifiers:NSEventModifierFlagCommand]);
    if (ch >= 'A' && ch <= 'Z') ch += 32u;
    uint32_t shifted = vein_first_char(e.charactersIgnoringModifiers);
    switch (vein_key_owner(mods, e.keyCode, ch, shifted)) {
        case VEIN_KEY_APP: return false;
        case VEIN_KEY_NEXT_WINDOW: vein_cycle_windows(false); return true;
        case VEIN_KEY_PREV_WINDOW: vein_cycle_windows(true); return true;
        case VEIN_KEY_SYSTEM: [NSApp sendEvent:e]; return true;
    }
    return false;
}

#include "vein_open.inc"

static void vein_install(void) {
    vein_install_menus();
    vein_watch_windows();
    vein_accept_drops();
}
