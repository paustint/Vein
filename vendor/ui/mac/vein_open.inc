// Vein: files opened from Finder or the Dock, and files dropped on a window. Included by
// vein_menu.inc.
//
// The paths go into a file beside the app's log, which the app reads (pkg/host/open.blood).
// An event is then pushed so that the app's loop comes round to it.

static bool vein_opens(NSString *path) {
    return [@[ @"sql", @"csv", @"tsv", @"json" ] containsObject:path.pathExtension.lowercaseString];
}

// No shell may be borrowed on entry.
static void vein_wake(NSWindow *win) {
    uint64_t handle = 0uLL;
    MacShell *s = win ? borrow_shell_for_nswindow(win, &handle) : NULL;
    if (!s) return; // no window yet: its first events bring the loop round
    bool wake = false;
    if (!ui_shell_core_is_closing(&s->core)) {
        HostEvent ev = { .kind = UI_EV_MODS, .mods = 0u, .a = 0, .b = 0, .t_ns = shell_now_ns(s) };
        wake = inbox_push(s, ev) && !s->headless && !tl_live_poll.in_appkit_send;
    }
    end_shell_borrow(s);
    if (wake) post_wakeup_event();
}

static void vein_open(NSArray<NSString *> *paths, NSWindow *win) {
    const char *log = getenv("VEIN_LOG_FILE");
    if (!log || !*log) return;
    NSString *inbox = [[@(log) stringByDeletingLastPathComponent] stringByAppendingPathComponent:@"open-request"];
    NSMutableString *lines = [NSMutableString stringWithContentsOfFile:inbox encoding:NSUTF8StringEncoding error:NULL];
    if (!lines) lines = [NSMutableString string];
    for (NSString *path in paths) {
        if (![path containsString:@"\n"]) [lines appendFormat:@"%@\n", path];
    }
    [lines writeToFile:inbox atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    vein_wake(win ? win : (NSApp.keyWindow ? NSApp.keyWindow : vein_window_ring().firstObject));
}

static NSArray<NSString *> *vein_dropped(id<NSDraggingInfo> drag) {
    NSArray<NSURL *> *urls = [drag.draggingPasteboard readObjectsForClasses:@[ NSURL.class ]
        options:@{ NSPasteboardURLReadingFileURLsOnlyKey : @YES }];
    NSMutableArray<NSString *> *paths = [NSMutableArray array];
    for (NSURL *url in urls) {
        if (vein_opens(url.path)) [paths addObject:url.path];
    }
    return paths;
}

@implementation UiAppDelegate (VeinOpen)
- (void)application:(NSApplication *)app openFiles:(NSArray<NSString *> *)files {
    vein_open(files, nil);
    [app replyToOpenOrPrint:NSApplicationDelegateReplySuccess];
}
@end

// A window hands its delegate the drags it was registered for.
@implementation UiWinDelegate (VeinDrop)
- (NSDragOperation)draggingEntered:(id<NSDraggingInfo>)drag {
    return vein_dropped(drag).count > 0 ? NSDragOperationCopy : NSDragOperationNone;
}
- (BOOL)performDragOperation:(id<NSDraggingInfo>)drag {
    NSArray<NSString *> *paths = vein_dropped(drag);
    if (paths.count == 0) return NO;
    NSWindow *win = drag.draggingDestinationWindow;
    [win makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
    vein_open(paths, win);
    return YES;
}
@end

static void vein_accept_drops(void) {
    [[NSNotificationCenter defaultCenter] addObserverForName:NSWindowDidBecomeKeyNotification
                                                      object:nil
                                                       queue:nil
                                                  usingBlock:^(NSNotification *n) {
        NSWindow *win = (NSWindow *)n.object;
        if ([win.delegate isKindOfClass:[UiWinDelegate class]]) [win registerForDraggedTypes:@[ NSPasteboardTypeFileURL ]];
    }];
}
