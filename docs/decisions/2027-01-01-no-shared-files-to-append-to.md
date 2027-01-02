# No file that every branch has to add to

Decisions and Blood notes are a file each, the session log is closed, and STATUS.md says only what is true now.

**Why:** every session had to append to LOG.md and rewrite STATUS.md, so any two branches conflicted, whatever they were about. All five merges
of `main` into a branch on 2027-01-01 conflicted in LOG.md. Git and the pull requests hold the history.
**Revisit if:** the files become too many to read at the start of a session.
