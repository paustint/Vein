# db-explorer: a PostgreSQL client for macOS, written in Blood

## Start of every session
1. Read `docs/STATUS.md`, then the current milestone in `docs/ROADMAP.md`.
2. Before writing Blood, read `docs/BLOOD-NOTES.md`, `docs/blood-notes/*.md` and `~/.blood/default/share/skill/SKILL.md`.
3. Work on a branch of an up-to-date `main`. CI has checked `main`: do not run the full check to see where it stands.

## While working
- `scripts/check.sh --quick` after each change: the tests of what is not committed, in seconds. It does not know which UI tests
  a change concerns, so run those too: `--quick pkg/testkit/related_tests.blood` or `--quick -k '[DATA-20]'`.
- The full `scripts/check.sh` takes minutes. CI runs it on every pull request, on Linux and macOS. Run it here only to chase a CI failure.

## Before a pull request
One goal for each pull request. Its description is the record of what changed and why: there is no log to write. Change docs only where the work makes them untrue:
- `docs/STATUS.md`: a line that is no longer true, or a new limit beside those it belongs with. No history, dates or test counts.
- `docs/ROADMAP.md`: tick an item only if traced tests pass.
- A new decision is a new file in `docs/decisions/`, a new Blood gotcha a new file in `docs/blood-notes/`. Never append to a file that other branches append to.

## Docs
spec/PRODUCT.md (requirements with IDs), spec/UX.md, ARCHITECTURE.md, TESTING.md,
RESEARCH.md, DECISIONS.md (1 to 148) and decisions/, archive/ (not kept up). All under `docs/`.

## Rules
- Every feature ships with tests named `[ID] ...`; verify through UI events, not only state.
- `update`/`draw` stay pure; I/O goes through Effects.
- Lazy by default: no query whose size grows with the number of schemas on connect.
- Passwords never in files or logs. Tests only ever touch the local test Postgres.
- `export PATH="$HOME/.blood/bin:$PATH"`; debug builds for the loop, `--release` for PERF.
- Scripts are bash and awk. No new Python; `scripts/art.py` and `scripts/icons.py` stay.
- `.local/` is disposable (test Postgres, Blood sources); `poc/` is reference, not product code.

## UI text
Every string the app shows (labels, subtitles, hints, errors, dialogs, tooltips, the guide) reads like
a polished technical tool: state the fact or the action, then stop. This covers the app and
`docs/GUIDE.md`, not the README, which keeps its own voice.

- No tail that says what does not happen: "Rows are staged for review." not "…for review, not written."
  Say what is left alone only when someone could lose data by assuming otherwise.
- No reassurance, commentary, asides or second sentence that restates the first.
- No conversational or literary phrasing ("goes on by itself", "that is for you to say"). Use the plain
  technical word: "resumes", "choose".
- Name things precisely: the object, the SQL verb, the count, the server's own error.
- No middle dot "·" as a separator. Use spacing, separate elements or separate sentences.
- Short: a subtitle or hint is one sentence; a button is one to three words.
- Errors: what failed, why (the real cause), and the next action if there is one.
