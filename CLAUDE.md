# Dotfiles Repository

Nix-darwin + Home Manager configuration for macOS.

## Commands

```bash
nx check    # Validate flake (ALWAYS run before nx up)
nx diff     # Preview changes before applying
nx up       # Apply full configuration (darwin-rebuild switch)
nx up -hm   # Apply Home Manager only (faster for config changes)
nx lint     # Run statix + deadnix code quality checks
nx build    # Build without applying
nx clean    # Clean old generations (runs `clean --only nix`)
nx managed  # Show mutable config file status (alias: nx m)
nx migrate  # Copy app data/saves/history from an old Mac over SSH (alias: nx mg)
nx syncthing # Syncthing folder status; `promote` makes synced folders send-only (alias: nx st)
```

## Multi-Machine Support

Two `darwinConfigurations`: `macbook_setup` (personal) and `work_macbook` (work).
Auto-detected via hostname matching against 1Password `Nix/Work/hostname`.

- **`isWorkMachine`** boolean passed via `specialArgs`/`extraSpecialArgs`; modules accept with `? false` default
- **Module lists**: `systemModules`/`homeModules` (personal), `workSystemModules`/`workHomeModules` (work) in `default.nix`
- **DRY pattern for lists**: Use `commonItems ++ (if isWorkMachine then [] else personalOnlyItems)` — don't duplicate shared items
- **DRY pattern for env vars**: Use `dotlib.getPersonalEnvOrFallback isWorkMachine` for personal-only secrets (returns `""` on work machine)
- **Conditional attrs**: Use `lib.optionalAttrs (!isWorkMachine) { ... }` for optional attribute sets

## Repository Structure

```text
dotfiles/
├── nix/
│   ├── flake.nix              # Entry point - defines darwinConfigurations
│   ├── home.nix               # Home Manager entry point
│   └── modules/
│       ├── default.nix        # Module index (systemModules + homeModules lists)
│       ├── lib.nix            # dotlib: getEnvOrFallback helper
│       ├── system/            # nix-darwin modules (OS, apps, services)
│       └── home/              # Home Manager modules (user programs, dotfiles)
└── bin/                       # Shell scripts (nx, gbclean, etc.)
```

## Mutable Config Files

`mutable-files.nix` deploys writable copies instead of read-only HM symlinks for files that apps need to modify (VS Code settings, Claude settings). Uses `home.file.*.enable = lib.mkForce false` to suppress symlinks while keeping `.source` evaluable, then an activation script copies with conflict detection. Baselines stored at `~/.local/share/nix-managed-baselines/`.

- `nx m` — status, `nx m d <name>` — diff in VS Code, `nx m r <name>` — revert to Nix version, `nx m a <name>` — apply app changes into Nix module
- Shorthands: `claude`, `op`, `vscode`, `vsmcp`, `zellij`, `all`, plus `gemini` (personal) / `npmrc` (work)
- Zsh completions in `completions/_nx`

## Key Modules

- `ai-globals.nix` - Generates the global `~/.claude/CLAUDE.md`
- `claude.nix` - Claude Code settings and MCP servers
- `claude-skills.nix` - Skill imports from repos (ralph-claude-code)
- `zsh.nix` - Shell config with zinit plugin management
- `mutable-files.nix` - Writable copies of app config files with conflict detection
- `modern-cli-tools.nix` - bat, eza, ripgrep, fd, atuin, etc.
- `ide-extensions.nix` - VS Code extension list; work-only extensions go in `workOnlyExtensions` (gated by `isWorkMachine`)
- `syncthing.nix` - Personal Mac's Syncthing folders, written to `~/.config/dotfiles/syncthing.json`; `bin/syncthing-setup` applies them through Syncthing's API after `nx up`
- `bin/renpy-sdk` - Installs the Ren'Py SDK `ren` uses into `~/Applications/renpy-sdk` at a pinned version and SHA-256 (Homebrew disabled the `renpy` cask); `nx up` runs it on the personal Mac
- `bin/dv` - `dv cd` / `dv ls` find projects in the folders listed in `zsh/dv-paths.zsh`, which `completions/_dv` reads too. Tests: `tests/dv.bats`
- `bin/migrate` - `nx migrate`'s copy list (`MIGRATE_ENTRIES`) and checks. Tests: `nix shell nixpkgs#bats -c bats tests/`

## Adding a New Module

1. Create file in `nix/modules/home/` (user) or `nix/modules/system/` (OS)
2. Use signature: `{ config, pkgs, lib, ... }:`
3. Add to list in `nix/modules/default.nix` (`homeModules` or `systemModules`)
4. Run `nx check` then `nx diff` then `nx up`

## Troubleshooting

```bash
nx check                    # Validate before anything else
nix eval nix/#darwinConfigurations.macbook_setup.system --apply 'x: "ok"'  # Fast eval check (much faster than nx check)
nix log .#darwinConfigurations.mm.system  # View build logs
nix repl --file nix/flake.nix            # Debug expressions
darwin-rebuild --list-generations         # See history
darwin-rebuild --rollback                 # Undo last change
```

## Gotchas

- **`nix flake check` is slow**: Use `nix eval nix/#darwinConfigurations.X.system --apply 'x: "ok"'` for quick validation
- **Atuin drives zsh-autosuggestions**: `atuin init zsh` sets `ZSH_AUTOSUGGEST_STRATEGY=(atuin)` (runs after `initContent`). If you want HISTFILE-driven inline suggestions, override via precmd hook — see `_fix_autosuggest_strategy` in `zsh.nix`
- **Homebrew + Home Manager pattern**: Use `mkHomebrewWrapper` from `mcp-shared.nix` to install via Homebrew but keep Home Manager config (see `claude.nix`, `mise.nix`, `codex.nix`, `gemini.nix`)
- **deadnix catches unused module args**: Don't add `lib` to module args unless it's actually used in the body — use `if/then/else` over `lib.optionalAttrs` when simpler
- **Bootstrap mode**: `NIX_BOOTSTRAP_MODE=1` uses placeholder values; check `dotlib.getEnvOrFallback`
- **Tokens never go through Nix eval**: anything passed via `getEnvOrFallback` ends up in the world-readable `/nix/store`. `nixup-with-secrets` writes tokens (`SECRET_FILES`) to `~/.local/state/nix-secrets/<name>` (0600); modules reference the path with `secretFile "<name>"` (from `mcp-shared.nix`) and read it at runtime (`.zshenv` export, wrapper script, activation)
- **System vs Home**: System = nix-darwin (OS-level), Home = Home Manager (user-level)
- **Interpolate paths into activation scripts, never `toString` them**: `"${./file}"` copies the file into the store and makes it a dependency; `toString ./file` only names a path inside the flake's source copy, which the activation closure doesn't include and a fresh Mac's Nix may never have created. Check with `nix-store -qR <activationPackage> | grep <path>`
- **Removing a cask can zap its data**: `homebrew.onActivation.cleanup = "zap"`, so a cask dropped from the list is zapped on the next `nx up`, including its `zap trash` paths (e.g. `renpy` lists `~/Library/RenPy`, the game saves). Run `brew uninstall --cask <name>` first on machines that have it
- **Quote dotted defaults domains**: in `targets.darwin.defaults` / `CustomUserPreferences`, write `"com.apple.finder" = { … }`. Unquoted `com.apple.finder` is a nested attrset and silently lands in a bogus `com` domain
- **zsh init order**: zinit loads at `lib.mkOrder 550`, `completionInit` (570) adds `completions/` to fpath and runs the cached `compinit`, and the main `initContent` (1000) starts with `zinit cdreplay`. Don't add another `compinit`
- **Global configs are Nix-managed**: `~/.claude/CLAUDE.md` is symlink - edit `ai-globals.nix`
- **Module pattern**: Import in `modules/default.nix`, use `{ config, pkgs, ... }:` signature
- **1Password in scripts**: Use `op plugin run -- <cmd>` in subshells (aliases don't inherit)
- **New Nix files must be `git add`ed before eval**: Nix flakes only see git-tracked files — `nix eval` will error on untracked `.nix` files
- **delta is the git pager**: `git diff --no-index` pipes through delta; use `git -c core.pager= diff` to bypass
- **deadnix warnings**: Remove unused `let` bindings - deadnix (part of `nx lint`) fails on dead code
- **Activation-script output style**: User-facing `echo` in activation scripts (`nix/modules/**`) uses inline ANSI — `\033[0;34mℹ\033[0m` info, `\033[0;32m✓\033[0m` success, `\033[1;33m!\033[0m` warning, `\033[0;31m✗\033[0m` error. Can't source `bin/shared` here. See `ruby.nix`, `mutable-files.nix`, `system-defaults.nix` for examples.
- **`bin/shared` helpers**: Beyond logging, it provides `run_with_timeout <secs> <cmd>` (timeout/gtimeout fallback), `confirm <prompt> [timeout]` (y/N, declines on timeout or no tty), and `start_sudo_keepalive`/`stop_sudo_keepalive`. Set `USE_ICON_STYLE=true` explicitly — inheriting it from a sourced `bin/dv` only works in zsh.
- **Never wrap an external call that can block**: any CLI that talks to a daemon (notably `docker info`) can hang forever with no client-side timeout. Use `run_with_timeout`, and bound polling loops with a `SECONDS` deadline rather than summing `sleep` durations. See `wait_for_docker` in `bin/clean`.
- **Traps must re-raise, not return**: a bash `INT` handler that returns lets execution resume, making the script unkillable by Ctrl-C. Disarm (`trap - INT TERM EXIT`), tear down, then `kill -INT $$`. Also save real stderr up front (`exec {FD}>&2`) — a trap firing during a `&>/dev/null` call inherits that redirection and silently swallows teardown output. See `on_signal`/`do_cleanup` in `bin/clean`.
- **`df /` can't measure cleanup**: on APFS `/` is the sealed read-only system snapshot, so its used-space never moves. Measure *available* space on `$HOME` (`/System/Volumes/Data`) instead.
- **`grep -c` with no matches**: prints `0` *and* exits 1, so `$(grep -c … || echo 0)` yields `"0\n0"` and breaks later `[[ … -gt 0 ]]`/`$(( … ))`. Assign then default: `n=$(grep -c …) || n=0`.
