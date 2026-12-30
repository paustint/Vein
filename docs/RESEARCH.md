# Competitor research (2026-12-29, from web sources; nothing hands-on tested)

| Tool | Copy | Avoid |
|---|---|---|
| Postico 2 | connection organiser, file-based scratch SQL, quick open, keyboard model, FK picker | fetching all schemas to search (open issue since 2017: github.com/jakob/Postico/issues/362) |
| DataGrip | schema picker, introspection levels, pending-SQL preview, WHERE bar, copy extractors | full in-memory model, hidden console storage, IDE weight |
| DBeaver | environment types, smart commit, query log with metadata/user filter | layered preferences, wizard-heavy flows |
| TablePlus | staged edits, safe mode levels, copy formats | |
| Beekeeper | colour-coded staged edits, copy-to-SQL | discarding staged edits on sort/filter |
| pgAdmin | | slow non-virtualized trees |

Real failure reported on HN (news.ycombinator.com/item?id=30798274): an unnoticed open
transaction locked production for about 30 minutes. Hence EDIT-07/08.

Sources: eggerapps.at/postico2/documentation, jetbrains.com/help/datagrip,
dbeaver.com/docs/dbeaver, docs.tableplus.com, docs.beekeeperstudio.io.
