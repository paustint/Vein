# Running it on a Mac

Built and used on a Mac by its owner (`FEEDBACK-2026-12-30.md` says what was confirmed). The tests have not run there.

## Set up once

1. Xcode command line tools 16.3 or newer: `xcode-select --install`, then `clang --version`.
2. libpq (and pg_dump): `brew install libpq && brew link --force libpq`. The link is needed: Blood
   only lets the build look for libraries in `/opt/homebrew/lib`.
3. Blood 0.0.26: follow https://github.com/anomalyco/blood (installs into `~/.blood`), then
   `export PATH="$HOME/.blood/bin:$PATH"`. The workspace pins the version.

## Get the code

    git clone https://github.com/paustint/Vein.git

## Build and run

    cd Vein
    blood pkg lock                  # if it says the lock file is out of date
    blood check
    blood build dbx.main --release -o vein
    ./vein

A local database to try it against: any Postgres. `VEIN_URL=postgres://user:pw@host/db ./vein`
connects on start. Settings and `app.log` live in `~/Library/Application Support/Vein`, scratch SQL in
`~/Documents/Vein`. `VEIN_HOME=/tmp/vein-try ./vein` keeps a trial run away from both.
Folders and Keychain items from when the app was called `dbx` move to the new names by
themselves; a folder moves only while the new one does not exist. `DBX_*` variables still work.

`scripts/pg-test.sh` downloads Ubuntu packages, so it does not work on macOS. To run the
tests there, start a Postgres on 127.0.0.1:54329 (user `postgres`, password `testpw`).
The tests create and drop databases on it, so never point them at a server you care about.
Start it with `max_connections=300`, and run the tests with `PGPASSWORD` unset.
The TLS and SSH tests also need the servers from `pg-test.sh start-tls` and `ssh-test.sh start`,
which are untried on macOS; expect those tests to fail there until the scripts are ported.

## The app bundle

    scripts/mac-app.sh             # builds dist/Vein.app
    scripts/mac-app.sh --install   # ... and copies it to /Applications

It bundles libpq and its libraries and signs ad hoc, so it is for this Mac only (not
notarised). Because the signature changes with every build, macOS may ask again before
letting the new build read a saved password, or a file in Documents, Desktop or Downloads. The icon PNGs are committed; after changing the
art run `python3 scripts/art.py && scripts/icon.sh`. The menu bar and About panel come from
a patch over the toolkit, see `vendor/README.md`.

## What to check (ticked: confirmed on 2026-12-30; none of this can be tested on Linux)

- [x] It builds, and a window opens.
- [ ] Text is sharp and aligned in the grid and the editor (caret sits where you click).
- [x] Trackpad scrolling in the sidebar feels right.
- [ ] And in the grid, the editor (sideways too) and the log.
- [ ] Typing, including accented characters / IME, in fields, cells and the editor.
- [ ] cmd-C / cmd-V / cmd-X / cmd-A / cmd-Z in the editor and grid (the native Edit menu may take them).
- [ ] cmd-N opens a second window; cmd-W closes a tab or the window; cmd-Q asks if there are staged changes.
- [x] Saving a connection stores the password in Keychain and loads it back.
- [ ] A long query keeps the window responsive and cmd-. cancels it.
- [ ] The menu bar has File, Query and Help; each item does what its shortcut does, once.
- [ ] About Vein shows the icon, version, website link and credits.
- [ ] Traffic lights sit centred in the title row, stay there after resizing, connecting
      (the title changes) and full screen; controls beside them are clickable.
- [ ] `scripts/mac-app.sh` builds, the app starts from Finder and connects (also over TLS).
- [ ] Browse… for the SSH key opens in `~/.ssh` (hidden folders show with cmd-shift-.), for the certificate and the saved-query folder too.
- [ ] A tunnel with a port and a key file from the form; one whose key has a passphrase works once it is in the agent (`ssh-add --apple-use-keychain`).
- [ ] The lists for booleans, enums and dates open at their cell, by Return and by double-click.
- [ ] A CSV of some hundred MB imports with the window responsive, and Stop ends it at once.
- [ ] Settings, Light: the native title bar and the traffic lights go light with the rest, at once and after a restart; text in fields is dark.
- [ ] Dragging a tab with the trackpad and the mouse, also past the end of the row; the window itself does not move along.
- [ ] ``cmd-` `` and ``cmd-shift-` `` cycle the windows; ctrl-cmd-Q locks the screen; shift-cmd-Q offers to log out; ctrl-cmd-F, cmd-H, cmd-M and
      the ctrl-F keys work. No shortcut of Vein runs twice or beeps.
- [ ] Browse… opens the panel as a sheet, for import, export, dump, SSH key, certificate and folder. The window stays alive behind it. A file picked in
      Desktop, Documents or Downloads can be read; a typed path there brings up the question of macOS or the message that names the setting.
- [ ] Help, Open Log and Reveal Log in Finder. If the app ever hangs: the end of `app.log`, and `app.log.stall.txt` beside it.
- [ ] A connection saved without its password asks for it; refusing the Keychain's question is reported in the form.
- [ ] No button label is cut off in the system font.
- [ ] A .sql file from Finder ("Open With"), and .sql and .csv files dropped on a window and on the Dock icon.
