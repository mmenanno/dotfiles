#!/usr/bin/env bats

load helpers

setup() {
    setup_home
    mkdir -p "$HOME/dev/git/alpha" "$HOME/dev/git/both" "$HOME/dev/git/twin" \
        "$HOME/conductor/repos/moved" "$HOME/conductor/repos/both" "$HOME/conductor/repos/twin" \
        "$HOME/conductor/workspaces/repo/city" "$HOME/writing/novel"
}

dv() {
    zsh -f "$REPO_ROOT/bin/dv" "$@"
}

# The names tab completion offers for `dv cd`, one per line
complete_cd() {
    zsh -f -c '
        compdef() { :; }
        _describe() { :; }
        compadd() { shift; print -rl -- "${(@P)1}"; }
        words=(dv cd "") CURRENT=3
        source "$1"
    ' _ "$REPO_ROOT/completions/_dv"
}

@test "cd finds a repo that only exists in ~/conductor/repos" {
    run dv cd moved
    [ "$status" -eq 0 ]
    [ "$output" = "$HOME/conductor/repos/moved" ]
}

@test "cd ignores ~/conductor/workspaces" {
    run dv cd city
    [ "$status" -eq 1 ]
    run dv cd repo
    [ "$status" -eq 1 ]
}

@test "cd offers both copies of a duplicate name, ~/dev/git first" {
    run dv cd both <<< 1
    [ "$status" -eq 0 ]
    [[ "$output" == *"1) $HOME/dev/git/both"* ]]
    [[ "$output" == *"2) $HOME/conductor/repos/both"* ]]
    [ "${lines[${#lines[@]} - 1]##*: }" = "$HOME/dev/git/both" ]
}

@test "cd reaches the ~/conductor/repos copy of a duplicate name" {
    run dv cd both <<< 2
    [ "$status" -eq 0 ]
    [ "${lines[${#lines[@]} - 1]##*: }" = "$HOME/conductor/repos/both" ]
}

@test "sourced dv changes directory to a repo in ~/conductor/repos" {
    run zsh -f -c 'source "$1"; dv cd moved && pwd' _ "$REPO_ROOT/bin/dv"
    [ "$status" -eq 0 ]
    [ "$output" = "$HOME/conductor/repos/moved" ]
}

@test "ls keeps each duplicate name's paths to itself" {
    run dv ls
    [ "$status" -eq 0 ]
    [ "$(grep -c -- "- $HOME.*/both\$" <<< "$output")" -eq 2 ]
    [ "$(grep -c -- "- $HOME.*/twin\$" <<< "$output")" -eq 2 ]
}

@test "ls --dev includes ~/conductor/repos and leaves out writing" {
    run dv ls --dev
    [ "$status" -eq 0 ]
    [[ "$output" == *"$HOME/conductor/repos/moved"* ]]
    [[ "$output" != *novel* ]]
}

@test "completion offers repos from both places, once each" {
    run complete_cd
    [ "$status" -eq 0 ]
    [ "$(grep -cx moved <<< "$output")" -eq 1 ]
    [ "$(grep -cx alpha <<< "$output")" -eq 1 ]
    [ "$(grep -cx both <<< "$output")" -eq 1 ]
    refute grep -qx city <<< "$output"
}

@test "autoloaded completion keeps working after the first Tab" {
    run zsh -f -c '
        compdef() { :; }
        _describe() { :; }
        compadd() { shift; print -rl -- "${(@P)1}"; }
        fpath=("$1" $fpath)
        autoload -Uz _dv
        words=(dv cd "") CURRENT=3
        _dv >/dev/null
        words=(dv cd "") CURRENT=3
        _dv
    ' _ "$REPO_ROOT/completions"
    [ "$status" -eq 0 ]
    [ "$(grep -cx moved <<< "$output")" -eq 1 ]
}
