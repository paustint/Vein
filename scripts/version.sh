#!/bin/sh
# Prints the app's version: app.VERSION is the one place it is written.
v=$(sed -n 's/^pub const VERSION: str = "\([0-9][0-9.]*\)"$/\1/p' "$(dirname "$0")/../pkg/app/state.blood")
[ -n "$v" ] || { echo "version: no VERSION in pkg/app/state.blood" >&2; exit 1; }
echo "$v"
