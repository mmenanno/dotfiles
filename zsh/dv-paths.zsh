# shellcheck shell=bash
# Folders whose direct children are dv projects, read by bin/dv and
# completions/_dv. Order matters: a duplicate name lists its paths in this order.
# shellcheck disable=SC2034
typeset -ga PROJECT_PATHS=(
    "$HOME/dev"
    "$HOME/dev/git"
    "$HOME/conductor/repos"
    "$HOME/writing"
    "$HOME/tasks"
)
