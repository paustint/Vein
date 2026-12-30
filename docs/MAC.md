# Running it on a Mac

**Nothing has been built or run on macOS yet.** Expect to fix things on the first try.

## Set up once

1. Xcode command line tools 16.3 or newer: `xcode-select --install`, then `clang --version`.
2. libpq (and pg_dump): `brew install libpq && brew link --force libpq`. The link is needed: Blood
   only lets the build look for libraries in `/opt/homebrew/lib`.
3. Blood 0.0.26: follow https://github.com/anomalyco/blood (installs into `~/.blood`), then
   `export PATH="$HOME/.blood/bin:$PATH"`. The workspace pins the version.

## Get the code over

There is no git remote. On the Windows/WSL box:

    tar --exclude=.local -C ~/dev -czf ~/db-explorer.tgz db-explorer

Copy `db-explorer.tgz` to the Mac (AirDrop from Windows is not possible: use a shared
drive, `scp`, or Tailscale), then `tar -xzf db-explorer.tgz`.

## Build and run

    cd db-explorer
    blood pkg lock                  # if it says the lock file is out of date
    blood check
    blood build dbx.main --release -o dbx
    ./dbx

A local database to try it against: any Postgres. `DBX_URL=postgres://user:pw@host/db ./dbx`
connects on start. Settings live in `~/Library/Application Support/dbx`, scratch SQL in
`~/Documents/dbx`. `DBX_HOME=/tmp/dbx-try ./dbx` keeps a trial run away from both.

`scripts/pg-test.sh` downloads Ubuntu packages, so it does not work on macOS. To run the
tests there, start a Postgres on 127.0.0.1:54329 (user `postgres`, password `testpw`).
The tests create and drop databases on it, so never point them at a server you care about.
Start it with `max_connections=300`, and run the tests with `PGPASSWORD` unset.
The TLS and SSH tests also need the servers from `pg-test.sh start-tls` and `ssh-test.sh start`,
which are untried on macOS; expect those tests to fail there until the scripts are ported.

## What to check first (none of this can be tested on Linux)

- [ ] It builds, and a window opens.
- [ ] Text is sharp and aligned in the grid and the editor (caret sits where you click).
- [ ] Trackpad scrolling in the grid and sidebar feels right.
- [ ] Typing, including accented characters / IME, in fields, cells and the editor.
- [ ] cmd-C / cmd-V / cmd-X / cmd-A / cmd-Z in the editor and grid (the native Edit menu may take them).
- [ ] cmd-N opens a second window; cmd-W closes a tab or the window; cmd-Q asks if there are staged changes.
- [ ] Saving a connection stores the password in Keychain and loads it back.
- [ ] A long query keeps the window responsive and cmd-. cancels it.
