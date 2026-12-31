# db-explorer: a PostgreSQL client for macOS, written in Blood

## Start of every session
1. Read `docs/STATUS.md`, then the current milestone in `docs/ROADMAP.md`.
2. Read `docs/BLOOD-NOTES.md` and `~/.blood/default/share/skill/SKILL.md` before writing Blood.
3. Run `scripts/check.sh` to see the real state.

## End of every session
Rewrite `docs/STATUS.md`, append to `docs/LOG.md`, tick ROADMAP items only if traced
tests pass, add any new decision to `docs/DECISIONS.md` and any Blood gotcha to BLOOD-NOTES.

## Docs
spec/PRODUCT.md (requirements with IDs), spec/UX.md, ARCHITECTURE.md, TESTING.md,
RESEARCH.md, DECISIONS.md. All under `docs/`.

## Rules
- Every feature ships with tests named `[ID] ...`; verify through UI events, not only state.
- `update`/`draw` stay pure; I/O goes through Effects.
- Lazy by default: no query whose size grows with the number of schemas on connect.
- Passwords never in files or logs. Tests only ever touch the local test Postgres.
- `export PATH="$HOME/.blood/bin:$PATH"`; debug builds for the loop, `--release` for PERF.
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
