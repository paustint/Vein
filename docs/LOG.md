# Session log (append, newest last; a few lines each)

## 2026-12-29 planning
Installed Blood 0.0.26. Researched competitors. Built 4 POCs. Wrote spec, architecture,
testing strategy and roadmap. Found: `pkg/pg` unsuitable (see DECISIONS #2); ui lacks grid,
horizontal scroll, multi-line field and custom native menus.

## 2026-12-29 build
Built the app (dbcore, pq, runtime, sqltext, model, editor, grid, app, host, testkit, dbx, perf).
Agents added features, measured PERF, and reviewed the code: 28 data-safety bugs found and fixed.
Second feature pass closed most remaining spec IDs. Fixed: a failed restore left tabs "Loading" with
no way to enter a password. Nothing run on macOS; nothing committed.
Later the same day: remaining spec IDs tested on Linux (TLS, real sshd, pg_restore, completion
while typing, keyboard access), second review's 11 findings fixed, 243 tests. Opus review started.
