# Vein macOS review

Static review on Linux. I found no unconditional compiler error in the supplied patch or FFI signatures. The first build depends on the Homebrew link described in finding 6. The highest risks are lost edits, unintended database changes and dropped connection events. No Mac build, AppKit session, Keychain operation or signed bundle was run.

Findings are ranked by impact and likelihood. Locations refer to this checkout. For each `vendor/ui/mac/vein_menu.inc` line, add 22 for the corresponding line in `vendor/patches/0001-vein-native-menu.patch`. Update both copies together.

## High

### 1. Pasting an image can delete and autosave selected SQL

`pkg/dbx/main.blood:104-112` turns every failed clipboard read into an empty paste, even if `with_window` never ran. An image-only pasteboard, empty pasteboard or text over 64 MiB gives `.None` (`vendor/ui/slab/field.blood:781-799`). With a selection, the editor replaces that range with nothing and queues a disk write (`pkg/editor/state.blood:267-271,532-535`, `pkg/app/query.blood:248-258`).

**Fix** — Keep the optional result and send Paste only for a successful, nonempty text read. Check the write result too. Cut currently removes text before knowing whether the pasteboard accepted it (`pkg/editor/state.blood:524-527`). Complete the deletion after a successful copy or preserve the selection and report failure.

### 2. File → Review Changes can execute writes

`vendor/ui/mac/vein_menu.inc:148` always advertises review. Its synthetic Cmd-S invokes `.Primary` (`pkg/app/draw.blood:88`). With an unchanged preview already open, that action goes straight to `start_apply` (`pkg/app/update.blood:1893-1896,1405-1420`). Choosing the same menu item again can therefore apply the SQL. The tag also drops the host's repeat bit (`vendor/ui/mac/vein_menu.inc:22-44`, `vendor/ui/mac/shell_mac.m:3602-3621`), so any repeated shortcut delivered to the action looks fresh.

**Fix** — Give the review item a review-only action, or change its title and enabled state to reflect the active window's actual action. Require a distinct, deliberate Apply activation. Consume auto-repeat for this shortcut before menu dispatch and raw-key fallback. Test a click with the preview already open and a held Cmd-S.

### 3. A restored connection can finish before it has a window and lose the result

`pkg/dbx/main.blood:56-67,128-138,154-171` starts restored connections, opens an empty runner and calls `perform` before the first `next`. A fast failure or a connection completed while other profiles restore can be consumed by `h.tick` here. All DB events use window 0 (`pkg/host/host.blood:506-516`), mapped to the first model window. Only `next` opens native slots. `send` returns false without calling update for an unopened slot (`vendor/ui_app/runner.blood:917-919,2552-2555,2595-2598`). The app can remain “Connecting…” after the driver has removed the link. A failed first Metal window also makes this affect other windows.

**Fix** — Apply pre-window DB messages directly as in `restore_now`, or buffer until reconciliation. Check `find_slot` before moving messages. Use a live slot for global messages, handle `open_error_count` and surface a startup failure if no window opens. Avoid sleeping through the initial delivery by calling `wake_now` on the first turn.

### 4. A last edit and close in one event batch can bypass recovery

`pkg/dbx/main.blood:67-90` runs effects after a whole batch. A text edit queues `SaveScratch`, but the tab only becomes unsaved when a failure returns (`pkg/app/query.blood:248-258`, `pkg/app/update.blood:1583-1595`). Cmd-W or Cmd-Q in that batch can remove the tab or quit first. The final `h.drain` attempts the write but discards the failure message (`pkg/host/host.blood:306-311,528-533`). A denied Documents write or full disk loses the last edit without a prompt.

**Fix** — Track pending save revisions immediately. Defer close and quit until the latest revision has a success or recoverable failure response. Acknowledge every successful save, including ordinary writes (`pkg/host/host.blood:43-53` currently only acknowledges recovery). Keep failed text available for retry or explicit discard.

### 5. Keychain results can cross profiles or lose the previous credential

`pkg/dbx/main.blood:18-23,114-123,162-165` drops the account from a successful load. Select A then B in one runner batch with only A stored. A's reply writes into B's form and B's missing result does nothing (`pkg/app/conns.blood:82-88`, `pkg/app/update.blood:1305`). Connecting can then use A's password for B. Access denial on restore also silently becomes an empty-password connection attempt.

On an account change, a failed replacement save still allows the queued old-account deletion (`pkg/app/conns.blood:61-79`). Only the first window receives the warning and exit ignores both results (`pkg/dbx/main.blood:84-87,115-123`).

**Fix** — Carry window, account and form revision through each request and reply. Reject stale replies, distinguish missing from denied, and ask before retrying a denied restore. Persist the replacement and profile successfully before deleting the old credential. Report failures in the initiating window.

## Build and packaging

### 6. Apple silicon can find the header and still fail to link

`pkg/pq/shim.c:3-8` uses the stable Homebrew opt header, but `pkg/pq/package.blood:7` searches only the shared prefix explicitly for `-lpq`. [Homebrew's libpq formula](https://github.com/Homebrew/homebrew-core/blob/HEAD/Formula/lib/libpq.rb) is keg-only. A plain install can leave no `/opt/homebrew/lib/libpq.dylib`, or a different PostgreSQL installation may own it. The documented successful force-link (`docs/MAC.md:8-9`) should cover the standard arm64 case. The Intel header fallback does not add an Intel linker path.

**Fix** — Before building at `scripts/mac-app.sh:39-44`, verify the header and that the shared-prefix dylib resolves to the same file as `$(brew --prefix libpq)/lib/libpq.dylib` and contains arm64. Diagnose conflicts explicitly. Blood 0.0.26 restricts arbitrary search paths (`docs/BLOOD-NOTES.md:15-17`). Use a permitted package-local library directory if avoiding the global link. Check the actual linked install name with `otool -L`.

### 7. The bundle can resolve a different dylib from dyld

`scripts/mac-app.sh:67-97,112-120` expands both tokens against the referring file's directory. For a transitive dependency, `@executable_path` stays relative to the original main executable. `@rpath` can inherit search paths from the loading chain, and awk's `$2` truncates paths at spaces. The fallback may pick an unrelated library. Two distinct files sharing a basename silently become the first copy. These are conditional on the input load commands, especially with `VEIN_BINARY`. See [Apple's dyld path rules](https://github.com/apple-oss-distributions/dyld/blob/main/doc/man/man1/dyld.1).

**Fix** — Keep a fixed executable directory, resolve loader paths against each original image, carry the ordered run paths with their declaring images and parse through the trailing offset field. Compare canonical source identities and fail on unresolved or conflicting names. Check architecture compatibility before signing.

### 8. Rewriting can run out of header space and verification can miss broken loads

`scripts/mac-app.sh:55-57,117-135` assumes all replacements shrink. For example, `@rpath/libpq.5.dylib` grows to `@loader_path/../Frameworks/libpq.5.dylib`. With insufficient padding [install_name_tool rejects the change](https://github.com/apple-oss-distributions/cctools/blob/main/misc/install_name_tool.c#L763-L779). The final grep accepts any loader-relative path, even a missing file or one escaping the bundle. Its `|| true` also masks inspection failures. Signature verification cannot establish that dyld will load the result.

**Fix** — Check available space or build with header padding where supported. Report the precise image needing a relink. Check `otool` status separately, resolve every rewritten dependency, and require the canonical target inside the staged bundle or an allowed system location. Smoke-launch the relocated bundle without relying on Homebrew.

### 9. The plist minimum can be wrong, and its extraction can abort the script

`scripts/mac-app.sh:11,197-214` takes the first executable `minos` and otherwise guesses 14.0. It ignores legacy `LC_VERSION_MIN_MACOSX` and newer minimums of embedded libraries. With `pipefail`, an early awk `exit` can also fail the assignment if `otool` still has output to write and gets SIGPIPE.

**Fix** — Consume the entire output, parse both load-command forms for the shipped architecture, and take the maximum required version across the executable and bundled dylibs. Fail clearly on unreadable metadata.

## Other runtime findings

### 10. Traffic lights cover real controls

`vendor/ui/mac/vein_menu.inc:9-10,193-215` assumes a 38 pt row. The full-size window (`vendor/ui/mac/shell_mac.m:2800-2806,2841-2843`) has no such reserved row. Normal search starts at the top and is 28 pt high, the warning banner is 22 pt, and the palette starts with a 30 pt field (`pkg/app/draw_side.blood:104-109`, `pkg/app/draw.blood:135-172,185-186`). Centering at y=19 puts native buttons over those views. The code also sets a grandparent frame in window coordinates and positions buttons in their immediate parents as if all parents were unflipped, 38 pt tall and aligned. AppKit can change that private hierarchy or reset frames during layout.

**Fix** — Reserve a common inset for the page and overlays using [AppKit's content layout guide](https://developer.apple.com/documentation/appkit/nswindow/stylemask-swift.struct/fullsizecontentview). Prefer native button layout. If custom centering is essential, convert the desired point into each button's superview after layout, avoid resizing private ancestors and update on the main thread. Test resize, title changes and full-screen exit.

### 11. A reused socket number can leave the wake attached to the old connection

`pkg/dbx/main.blood:62-64,77-79` redeclares raw descriptor numbers. A reconnect or [socket replacement during polling](https://www.postgresql.org/docs/current/libpq-connect.html) can reuse the number between turns. The runner retains a continuous declaration by number while macOS watches a duplicate of the old socket (`vendor/ui_app/runner.blood:1113-1136`, `vendor/ui/mac/shell_mac.m:5140-5159`). Once the connect timer stops, a new response can wait for unrelated input or the single-window idle timeout of 60 seconds.

**Fix** — Track socket generations. On replacement, omit the old number for one reconciliation and request an immediate next turn before attaching the new watch, as required by `vendor/ui_app/sinks.blood:235-238`.

### 12. Stop can fail silently, including on encrypted connections

`pkg/pq/shim.c:154-183` returns success for scheduling and discards the eventual `PQcancel` result. Failure clears pending just like success. The driver only checks the cancel timeout once it already holds a query result (`pkg/runtime/driver.blood:287-307`). A long statement can keep running without feedback. [PostgreSQL documents](https://www.postgresql.org/docs/current/libpq-cancel.html) that legacy cancellation also sends the request unencrypted even when the session requires encryption.

**Fix** — On libpq 17+, use `PQcancelCreate` with timed start/poll and `PQcancelFinish`. Return dispatch failure separately from query completion, wake the UI and enforce the deadline while the statement is running. Preserve the guard against starting another job during cancellation.

### 13. Synchronous work can block launch or freeze all windows

`pkg/dbx/main.blood:52-59,114-123,154-165,175-200` does Keychain work before the first window and inside the event loop. [Apple warns that Keychain reads block](https://developer.apple.com/documentation/security/secitemcopymatching%28_%3A_%3A%29). The documented `DBX_URL` launch path also waits for database idle for up to 20 seconds per settle pass (`pkg/runtime/driver.blood:481-492`). At `pkg/pq/shim.c:92,182`, thread creation failure runs DNS or blocking cancellation inline.

**Fix** — Present the window first. Run Keychain operations on a serial worker and return tagged completions. Advance demo actions on database replies. Return a handled error or queue to an existing worker if thread creation fails.

### 14. An invalid demo URL can overwrite the real session

`pkg/dbx/main.blood:44-57,193-199` selects demo mode just because the variable is nonempty. A parse failure skips restore, then the queued scratch listing triggers a fresh session save (`pkg/app/session.blood:91-110`, `pkg/app/update.blood:1043-1053`). A valid demo also writes into the usual session unless `DBX_HOME` is isolated.

**Fix** — Parse once before selecting the startup path. On invalid input report the error and preserve the session. Give demo runs separate storage or suppress normal session writes.

### 15. Some enabled menu items invoke unrelated commands

`vendor/ui/mac/vein_menu.inc:27-34,94-107,173-174` injects Cmd-Return for Run Statement. With the schema filter or palette focused, that pins a schema instead (`pkg/app/draw_side.blood:113`, `pkg/app/draw.blood:191`). While About is key, most custom items silently do nothing. With no key window, a command can instead target the background main window.

**Fix** — Validate items against the key window, active tab and focus. Disable unavailable actions. Route explicit menu choices by command ID where a focused field can reinterpret the key. Preserve the auxiliary window's Close behavior.

### 16. Poll and send errors are mistaken for normal progress

`pkg/pq/shim.c:100-107,120,138-143` returns raw `poll` status and ignores nonblocking setup and the initial flush result. `pkg/pq/pq.blood:166-168,354-355` treats −1 as ready for poll and as no outstanding write for flush. An interrupted wait can advance connection polling without readiness. A failed flush can lose its error and stop write retries.

**Fix** — Retry interrupted waits within the deadline, distinguish fatal errors from timeouts and inspect `revents`. Check nonblocking setup and handle all three [flush outcomes](https://www.postgresql.org/docs/current/libpq-async.html) in one place. Do not retry a statement whose execution is uncertain.

### 17. Quit confirmation can be hidden in another window

`pkg/dbx/main.blood:70-76` discards `info.focused` and sends Quit through the first model window. The handler places the all-windows confirmation in the first window with unsaved work (`pkg/app/update.blood:1115-1120`). If A is minimized with staged changes and B is active, Cmd-Q in B can appear to do nothing. The prompt is drawn inside A (`pkg/app/draw_dialog.blood:83-106`) and nothing brings it forward.

**Fix** — Track the focused window and show the single aggregate confirmation there, or restore and raise its owner. Use a live fallback if the first window closed in the same batch.

### 18. An interrupted install removes the working app

`scripts/mac-app.sh:234-241` deletes the previous bundle before replacing it. In particular, `--install` deletes the working copy before a potentially long copy to Applications. A failed copy leaves a missing or partial app.

**Fix** — Stage the new copy alongside its destination, verify that copy, then swap it into place with rollback on failure. Retain the old bundle until the replacement succeeds.

## Compile and dispatch checks

- The patch reverse dry-run succeeded and its added file matches the installed include byte for byte. The [About keys and selector](https://developer.apple.com/documentation/appkit/nsapplication/aboutpaneloptionkey?language=objc), [standard button API](https://developer.apple.com/documentation/appkit/nswindow/standardwindowbutton%28_%3A%29?language=objc) and one-argument actions match AppKit. The static target is strong under ARC. The shell borrow ends before wakeup. Observers with `queue:nil` run on the posting thread, so keep window changes on the main thread (`vendor/ui/mac/vein_menu.inc:90-97,219-232`).
- **Conditional warning** — `vendor/ui/mac/vein_menu.inc:81` and `vendor/ui/mac/shell_mac.m:2949` use [deprecated activation](https://developer.apple.com/documentation/appkit/nsapplication/activate%28ignoringotherapps%3A%29?language=objc). Omit the redundant About activation and use `[NSApp activate]` on macOS 14+ with a guarded fallback. Deprecations can fail a warnings-as-errors build. `vendor/ui/package.blood:24-28` itself requests ARC and C23 without explicit `-Werror`.
- **No ordinary double dispatch found.** `vendor/ui/mac/shell_mac.m:2603-2615,3613-3625,3661-3676` stops at the first successful menu equivalent and suppresses the raw key. Edit shortcuts have a separate canonical path. Return 13 maps to Enter (`vendor/ui/window/core.blood:1409-1415`). The default window has `tabbed: false` (`vendor/ui_app/spec.blood:83-86,138-140`), so unchanged close-menu state preserves the patch. For synthetic Shift-Cmd-W tests, use uppercase `@"W"` like `vendor/ui/mac/shell_mac.m:2485-2489` in `vendor/ui/mac/vein_menu.inc:183`. Verify physical keys separately.
- Linux Bash 5.2 passed `bash -n`. I found no Bash 4-only syntax by inspection. All ten committed icon PNG names and dimensions match the iconset. The `iconutil` invocation and signing dylibs before the app, then verifying with `--deep --strict`, look correct (`scripts/mac-app.sh:139,227-232`, [Apple signing guidance](https://developer.apple.com/library/archive/technotes/tn2206/_index.html)). Run the script with macOS `/bin/bash` and test the copied app from Finder on arm64, including a TLS connection, Stop, two-window Cmd-W and Cmd-Q with unsaved work.
