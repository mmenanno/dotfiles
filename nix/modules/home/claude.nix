{ config, lib, pkgs, homeDirectory, mcpServers, mkHomebrewWrapper, secretFile, isWorkMachine ? false, ... }:

let
  # --- Development tool commands (npm, cargo, pytest, go, make) ---
  devTools = [
    "npm run lint"
    "npm run test:*"
    "npm run build"
    "yarn lint"
    "cargo check"
    "cargo test"
    "pytest:*"
    "go test:*"
    "make test"
  ];
  # --- Ruby/Rails ecosystem (bundle, rake, rails, rspec, rubocop, etc.) ---
  coreRubyTools = [
    "brakeman"
    "erb_lint"
    "rake"
    "rails"
    "rspec"
    "rubocop"
    "rbs"
    "spoom"
    "srb"
    "toys"
    "tapioca"
    "yard"
  ];
  rubyTools = [
    "bundle:*"
    "bin/bundle:*"
    "ruby --version"
  ] ++ lib.concatMap (tool: [
    "bundle exec ${tool}:*"
    "${tool}:*"
    "bin/${tool}:*"
  ]) coreRubyTools;
  # --- Git operations (status, diff, log, commit, branch, etc.) ---
  gitOps = [
    "git status"
    "git diff:*"
    "git log:*"
    "git show:*"
    "git add:*"
    "git commit:*"
    "git config:*"
    "git branch:*"
    "git stash:*"
    "git fetch:*"
    "git remote:*"
    "git ls-tree:*"
    "git rev-parse:*"
    "git merge-base:*"
  ];
  # --- Safe shell commands (ls, cat, find, stat, curl, mv, touch, etc.) ---
  safeShellCommands = [
    "ls:*"
    "ll:*"
    "la:*"
    "eza:*"
    "pwd"
    "whoami"
    "date"
    "uname:*"
    "which:*"
    "whereis:*"
    "cat:*"
    "head:*"
    "tail:*"
    "wc:*"
    "sort:*"
    "uniq:*"
    "cut:*"
    "awk:*"
    "sed:*"
    "find:*"
    "locate:*"
    "tree:*"
    "du:*"
    "df:*"
    "ps:*"
    "top"
    "htop"
    "env"
    "printenv:*"
    "echo:*"
    "printf:*"
    "basename:*"
    "dirname:*"
    "realpath:*"
    "readlink:*"
    "file:*"
    "stat:*"
    "diff:*"
    "comm:*"
    "cmp:*"
    "md5:*"
    "shasum:*"
    "curl:*"
    "wget:*"
    "ping:*"
    "nslookup:*"
    "dig:*"
    "history:*"
    "alias"
    "type:*"
    "command:*"
    "mv:*"
    "zip:*"
    "unzip:*"
    # Modern CLI tools
    "bat:*"
    "rg:*"
    "fd:*"
    "fzf:*"
    "jq:*"
    "yq:*"
    "delta:*"
    # Additional safe utilities
    "touch:*"
    "ln:*"
    "hostname"
    "id"
    "groups"
    "xargs:*"
    "tee:*"
    "less:*"
    "more:*"
    "tr:*"
    "column:*"
  ];
  # --- Safe file read patterns (package.json, Gemfile, READMEs, etc.) ---
  safeReads = [
    "package.json"
    "Gemfile"
    "Gemfile.lock"
    "Rakefile"
    "Makefile"
    "README.md"
    "**/*.md"
    "~/.zshrc"
    "~/.gitconfig"
    "**/*.toml"
  ];
  # --- Allowed web domains for fetching (GitHub, docs, Nix, Ruby/Rails) ---
  webDomains = [
    "github.com"
    "raw.githubusercontent.com"
    "api.github.com"
    "gist.github.com"
    "starship.rs"
    "www.nerdfonts.com"
    "nix-darwin.github.io"
    "nix-community.github.io"
    "docs.anthropic.com"
    "support.anthropic.com"
    "github.blog"
    "modelcontextprotocol.io"
    "claude.ai"
    "www.anthropic.com"
    "tailscale.com"
    # Ruby/Rails ecosystem
    "rubygems.org"
    "ruby-lang.org"
    "rubyonrails.org"
    "bundler.io"
    "guides.rubyonrails.org"
    "api.rubyonrails.org"
    # Nix ecosystem
    "nixos.org"
    "nixos.wiki"
    "home-manager-options.extranix.com"
    # Apple/macOS admin
    "gdmf.apple.com"
    "ipsw.me"
    "ipswdownloads.docs.apiary.io"
    # General interest
    "steamcommunity.com"
  ];
  # --- Permission list builders ---
  toBashPermissions = commands: map (cmd: "Bash(${cmd})") commands;
  toReadPermissions = files: map (file: "Read(${file})") files;
  toWebFetchPermissions = domains: map (domain: "WebFetch(domain:${domain})") domains;

  # --- GitHub MCP plugin permissions ---
  ghMcp = tool: "mcp__plugin_github_github__${tool}";
  githubMcpReadTools = map ghMcp [
    "get_me"
    "get_commit"
    "get_label"
    "get_latest_release"
    "get_release_by_tag"
    "get_tag"
    "get_team_members"
    "get_teams"
    "get_copilot_job_status"
    "list_branches"
    "list_commits"
    "list_issues"
    "list_issue_types"
    "list_pull_requests"
    "list_releases"
    "list_tags"
    "pull_request_read"
    "search_code"
    "search_issues"
    "search_pull_requests"
    "search_repositories"
    "search_users"
  ];
  githubMcpWriteTools = map ghMcp [
    "create_branch"
    "create_pull_request"
    "update_pull_request"
    "update_pull_request_branch"
    "add_issue_comment"
    "add_reply_to_pull_request_comment"
    "issue_write"
    "request_copilot_review"
    "pull_request_review_write"
    "add_comment_to_pending_review"
  ];
  # --- GitHub MCP tools to deny — use the gh CLI instead (see ~/.claude/CLAUDE.md) ---
  githubMcpDenyTools = map ghMcp [
    "issue_read"
    "get_file_contents"
    "sub_issue_write"
  ];
  githubMcpAskTools = map ghMcp [
    "merge_pull_request"
    "push_files"
    "create_or_update_file"
    "delete_file"
    "create_repository"
    "fork_repository"
    "assign_copilot_to_issue"
    "create_pull_request_with_copilot"
    "run_secret_scanning"
  ];
  # --- Playwright MCP plugin permissions ---
  pwMcp = tool: "mcp__plugin_playwright_playwright__${tool}";
  playwrightMcpReadTools = map pwMcp [
    "browser_snapshot"
    "browser_take_screenshot"
    "browser_console_messages"
    "browser_network_requests"
    "browser_tabs"
  ];
  playwrightMcpInteractionTools = map pwMcp [
    "browser_navigate"
    "browser_navigate_back"
    "browser_click"
    "browser_type"
    "browser_fill_form"
    "browser_select_option"
    "browser_press_key"
    "browser_hover"
    "browser_close"
    "browser_resize"
    "browser_wait_for"
    "browser_handle_dialog"
    "browser_install"
  ];
  playwrightMcpAskTools = map pwMcp [
    # "browser_evaluate"
    # "browser_run_code"
    # "browser_file_upload"
    # "browser_drag"
  ];
  # --- Notion MCP plugin permissions ---
  notionMcp = tool: "mcp__claude_ai_Notion__notion-${tool}";
  notionMcpReadTools = map notionMcp [
    "search"
    "fetch"
    "get-comments"
    "get-teams"
    "get-users"
  ];
  notionMcpAskTools = map notionMcp [
    "create-comment"
    "create-database"
    "create-pages"
    "create-view"
    "duplicate-page"
    "move-pages"
    "update-data-source"
    "update-page"
    "update-view"
  ];
  # --- Work-only claude.ai MCP integrations ---
  # Glean (search/chat — all read)
  gleanMcp = tool: "mcp__claude_ai_Glean__${tool}";
  gleanMcpReadTools = map gleanMcp [ "search" "chat" "gmail_search" "user_activity" ];
  # Gmail
  gmailMcp = tool: "mcp__claude_ai_Gmail__${tool}";
  gmailMcpReadTools = map gmailMcp [
    "gmail_get_profile"
    "gmail_list_drafts"
    "gmail_list_labels"
    "gmail_read_message"
    "gmail_read_thread"
    "gmail_search_messages"
  ];
  gmailMcpAskTools = map gmailMcp [ "gmail_create_draft" ];
  # Google Calendar
  gCalMcp = tool: "mcp__claude_ai_Google_Calendar__${tool}";
  gCalMcpReadTools = map gCalMcp [
    "gcal_list_calendars"
    "gcal_list_events"
    "gcal_get_event"
    "gcal_find_meeting_times"
    "gcal_find_my_free_time"
  ];
  gCalMcpAskTools = map gCalMcp [
    "gcal_create_event"
    "gcal_update_event"
    "gcal_delete_event"
    "gcal_respond_to_event"
  ];
  # Slack (claude.ai integration — distinct from slack plugin)
  slackAiMcp = tool: "mcp__claude_ai_Slack__${tool}";
  slackAiMcpReadTools = map slackAiMcp [
    "slack_read_canvas"
    "slack_read_channel"
    "slack_read_thread"
    "slack_read_user_profile"
    "slack_search_channels"
    "slack_search_public"
    "slack_search_public_and_private"
    "slack_search_users"
  ];
  slackAiMcpAskTools = map slackAiMcp [
    "slack_create_canvas"
    "slack_schedule_message"
    "slack_send_message"
    "slack_send_message_draft"
    "slack_update_canvas"
  ];
  # Snowflake (agentic — always ask)
  snowflakeAiMcpAskTools = [ "mcp__claude_ai_Snowflake__data-doula-agent" ];
  # --- MCP servers to keep disconnected (context bloat / unused connectors) ---
  deniedMcpServerNames = [
    "claude.ai Ahrefs"
    "claude.ai Airtable"
    "claude.ai Amplitude"
    "claude.ai Atlassian"
    "claude.ai BrightHire"
    "claude.ai Canva"
    "claude.ai Cloudinary"
    "claude.ai Docusign"
    "claude.ai Euno"
    "claude.ai Figma"
    "claude.ai Fireflies"
    "claude.ai GeMCP"
    "claude.ai Hex"
    "claude.ai Miro"
    "claude.ai Netsuite DEV"
    "claude.ai Netsuite PROD"
    "claude.ai Netsuite UAT"
    "claude.ai Reclaim.ai"
    "claude.ai Strella"
    "claude.ai Vercel"
    "claude.ai Zapier"
    "claude.ai monday.com"
    "plugin:datadog:datadog"
  ];

  hooksDir = "${homeDirectory}/.claude/hooks";

  # --- iTerm2 Claude Code status integration (cc-status symlink is installed by iTerm2) ---
  ccStatusHook = {
    hooks = [
      { type = "command"; command = "${homeDirectory}/.config/iterm2/cc-status"; }
    ];
  };
  # PreToolUse is excluded here — it's set explicitly alongside rm-guard
  ccStatusEvents = [
    "Notification"
    "PermissionRequest"
    "PostToolUse"
    "SessionEnd"
    "SessionStart"
    "Stop"
    "StopFailure"
    "SubagentStop"
    "UserPromptSubmit"
  ];
in
{
  # For the official Claude Code GitHub plugin. Read from the 0600 file `nx up`
  # writes, in .zshenv so non-interactive shells get it too
  programs.zsh.envExtra = ''
    [[ -r ${secretFile "github-mcp-token"} ]] && export GITHUB_PERSONAL_ACCESS_TOKEN="$(<${secretFile "github-mcp-token"})"
  '';

  home = {
    sessionVariables = {
      CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS = "1";
    };

    # Install it2 CLI for Claude Code agent team split panes in iTerm2
    activation.installIt2 = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if ! ${pkgs.pipx}/bin/pipx list --short 2>/dev/null | grep -q '^it2 '; then
        ${pkgs.pipx}/bin/pipx install it2 >/dev/null 2>&1 || true
      fi
    '';

    file = {
      # Create symlink at ~/.local/bin/claude to satisfy Claude Code's native installation detection
      # This is needed because the TUI checks for the binary at this location when install method is "native"
      ".local/bin/claude".source = config.lib.file.mkOutOfStoreSymlink "/opt/homebrew/bin/claude";

      # Statusline: model name + context progress bar + starship prompt
      ".claude/hooks/statusline.js".text = ''
        let input = "";
        process.stdin.setEncoding("utf8");
        process.stdin.on("data", chunk => input += chunk);
        process.stdin.on("end", () => {
          try {
            const data = JSON.parse(input);
            const model = data.model?.display_name || "";
            const remaining = data.context_window?.remaining_percentage;
            const parts = [];
            if (model) parts.push("\x1b[2m" + model + "\x1b[0m");
            if (remaining != null) {
              const rawUsed = Math.max(0, Math.min(100, 100 - Math.round(remaining)));
              // Scale so the bar hits 100% near the auto-compact trigger (~92% of the
              // real context window), not at full. rawUsed is the true window-used %.
              const used = Math.min(100, Math.round((rawUsed / 92) * 100));
              const filled = Math.floor(used / 10);
              const bar = "▰".repeat(filled) + "▱".repeat(10 - filled);
              let color;
              let prefix = "";
              if (used < 63) color = "32";
              else if (used < 81) color = "33";
              else if (used < 95) color = "38;5;208";
              else { color = "5;31"; prefix = "🚨 "; }
              parts.push("\x1b[" + color + "m" + prefix + bar + " " + used + "%" + "\x1b[0m");
            }
            process.stdout.write(parts.join(" │ "));
          } catch (e) {}
        });
      '';
      ".claude/hooks/statusline.sh" = {
        executable = true;
        text = ''
          #!/bin/bash
          input=$(cat)
          { mkdir -p "$HOME/.claude/state" && printf '%s' "$input" | jq -c 'select(.rate_limits) | {rate_limits: {five_hour: (.rate_limits.five_hour // null | if . then {used_percentage, resets_at} else null end), seven_day: (.rate_limits.seven_day // null | if . then {used_percentage, resets_at} else null end)}, updated_at: now}' > "$HOME/.claude/state/plan-usage.json.tmp" && [ -s "$HOME/.claude/state/plan-usage.json.tmp" ] && mv "$HOME/.claude/state/plan-usage.json.tmp" "$HOME/.claude/state/plan-usage.json" || rm -f "$HOME/.claude/state/plan-usage.json.tmp"; } 2>/dev/null || true
          info=$(echo "$input" | node "${hooksDir}/statusline.js" 2>/dev/null || true)
          star=$(STARSHIP_SHELL=fish STARSHIP_CONFIG="$HOME/.config/starship.toml" starship prompt 2>/dev/null | head -1 || true)
          if [ -n "$info" ] && [ -n "$star" ]; then
            printf '%s %s' "$info" "$star"
          elif [ -n "$info" ]; then
            printf '%s' "$info"
          else
            printf '%s' "$star"
          fi
        '';
      };

      # PreToolUse(Bash) guard: auto-approve `rm` only for temp/project-tmp/
      # git-tracked targets; everything else falls through to the `ask rm:*` rule.
      ".claude/hooks/rm-guard.js".source = ./hooks/rm-guard.js;
      ".claude/hooks/rm-guard.sh" = {
        executable = true;
        text = ''
          #!/bin/bash
          # Fall through to normal permissions if node is unavailable.
          command -v node >/dev/null 2>&1 || exit 0
          exec node "${hooksDir}/rm-guard.js"
        '';
      };
    };
  };

  programs.claude-code = {
    enable = true;
    # Use Homebrew-installed claude-code for faster updates
    package = mkHomebrewWrapper {
      name = "claude-code";
      homebrewBinary = "claude";
      nixBinary = "claude";
    };

    settings = {
      respectGitignore = false;
      skipAllowlistPrompt = true;
      skipAutoPermissionPrompt = true;
      skipWorkflowUsageWarning = true;
      cleanupPeriodDays = 20;
      includeCoAuthoredBy = false;
      model = "opus";
      modelSettings = {
        "claude-opus-5-5".autoCompactWindow = 1000000;
        "claude-fable-5-2".autoCompactWindow = 1000000;
        "claude-sonnet-5-5".autoCompactWindow = 1000000;
        "claude-haiku-5-5".autoCompactWindow = 1000000;
      };
      permissions = {
        allow =
          (toBashPermissions devTools)
          ++ (toBashPermissions rubyTools)
          ++ (toBashPermissions gitOps)
          ++ (toBashPermissions safeShellCommands)
          ++ (toReadPermissions safeReads)
          ++ (toBashPermissions [
            "nix flake update:*"
            "/usr/bin/env nix flake:*"
            "nixup:*"
            "nix flake metadata:*"
            "nix flake check:*"
            "nix-shell:*"
            "nix eval:*"
            "nix build:*"
            "nix develop:*"
            "nix search:*"
            # Starship helpers for status line debugging
            "starship config get:*"
            "starship print-config:*"
            "defaults:*"
            # Common shell helpers and project scripts
            "cp:*"
            "bash:*"
            "nx:*"
            # Git quality-of-life
            "git checkout:*"
            "git pull:*"
            "git reset:*"
          ])
          ++ [ "WebSearch" ]
          ++ (toWebFetchPermissions webDomains)
          # gh CLI fallback — prefer GitHub MCP plugin (see ~/.claude/CLAUDE.md)
          ++ (toBashPermissions [
            "gh repo view:*"
            "gh release:*"
            # gh CLI operations with no MCP equivalent
            "gh run:*"
            "gh pr checkout:*"
            "gh pr view:*"
            "gh pr diff:*"
            # gh CLI replacements for denied GitHub MCP tools (issue_read, get_file_contents)
            "gh issue view:*"
            "gh issue list:*"
            "gh api:*"
          ])
          ++ (toBashPermissions [
            "brew search:*"
            "brew list:*"
            "brew info:*"
            "grep:*"
            "mkdir:*"
            "mise:*"
            # Python tools
            "python3:*"
            "pip3:*"
            # Node/npm tools
            "node:*"
            "npm install:*"
            "npm run:*"
            "npm uninstall:*"
            "npm search:*"
            "npx:*"
            # Document and linting tools
            "pandoc:*"
            "markdownlint:*"
            # 1Password CLI
            "op:*"
            # Claude CLI management
            "claude plugin:*"
            # Full-path grep (Nix PATH resolution)
            "/usr/bin/grep:*"
          ])
          # GitHub MCP plugin
          ++ githubMcpReadTools
          ++ githubMcpWriteTools
          # Playwright MCP plugin
          ++ playwrightMcpReadTools
          ++ playwrightMcpInteractionTools
          # Notion MCP plugin
          ++ notionMcpReadTools
          # Work-only claude.ai MCPs
          ++ (lib.optionals isWorkMachine (
            gleanMcpReadTools
            ++ gmailMcpReadTools
            ++ gCalMcpReadTools
            ++ slackAiMcpReadTools
          ));
        deny = githubMcpDenyTools;
        ask = toBashPermissions [
          # "git push:*"
          # "git rebase:*"
          "git merge:*"
          "rm:*"
          "sudo:*"
          "chmod:*"
          # "brew install:*"
          "brew upgrade:*"
          # gh CLI operations requiring confirmation
          "gh pr merge:*"
          # "gh api:*"
        ]
        ++ githubMcpAskTools
        ++ playwrightMcpAskTools
        ++ notionMcpAskTools
        ++ (lib.optionals isWorkMachine (
          gmailMcpAskTools
          ++ gCalMcpAskTools
          ++ slackAiMcpAskTools
          ++ snowflakeAiMcpAskTools
        ));
        defaultMode = "auto";
        additionalDirectories = [];
      };
      hooks = lib.genAttrs ccStatusEvents (_: [ ccStatusHook ]) // {
        PreToolUse = [
          {
            matcher = "Bash";
            hooks = [
              { type = "command"; command = "${hooksDir}/rm-guard.sh"; }
            ];
          }
          ccStatusHook
        ];
      };
      statusLine = {
        type = "command";
        command = "${hooksDir}/statusline.sh";
      };
      enabledPlugins = {
        "claude-code-setup@claude-plugins-official" = false;
        "claude-md-management@claude-plugins-official" = true;
        "code-simplifier@claude-plugins-official" = false;
        "commit-commands@claude-plugins-official" = true;
        "frontend-design@claude-plugins-official" = true;
        "github@claude-plugins-official" = true;
        "playwright@claude-plugins-official" = true;
        "plugin-dev@claude-plugins-official" = false;
        "pr-review-toolkit@claude-plugins-official" = true;
        "superpowers@claude-plugins-official" = true;
        "security-guidance@claude-plugins-official" = true;
        "gopls-lsp@claude-plugins-official" = true;
        "csharp-lsp@claude-plugins-official" = false;
        "rust-analyzer-lsp@claude-plugins-official" = true;
        "php-lsp@claude-plugins-official" = false;
        "jdtls-lsp@claude-plugins-official" = false;
        "clangd-lsp@claude-plugins-official" = false;
        "swift-lsp@claude-plugins-official" = false;
        "kotlin-lsp@claude-plugins-official" = false;
        "lua-lsp@claude-plugins-official" = false;
        "ruby-lsp@claude-plugins-official" = true;
        "typescript-lsp@claude-plugins-official" = true;
        "notion-markdown@babylist" = isWorkMachine;
        "datadog-analytics@babylist" = isWorkMachine;
        "avo@babylist" = isWorkMachine;
        "context-tools@babylist" = isWorkMachine;
        "datadog@babylist" = isWorkMachine;
        "fight-me@babylist" = isWorkMachine;
        "preflight-review@babylist" = isWorkMachine;
        "skill-creator@claude-plugins-official" = false;
        "create-linear-tickets@babylist" = isWorkMachine;
        "devin@babylist" = isWorkMachine;
        "generated-file-guard@babylist" = isWorkMachine;
        "launchdarkly@babylist" = isWorkMachine;
        "snowflake@babylist" = isWorkMachine;
      };
      extraKnownMarketplaces = lib.optionalAttrs isWorkMachine {
        babylist = {
          source = {
            source = "github";
            repo = "babylist/claude-plugins";
          };
        };
      };
      deniedMcpServers = lib.optionals isWorkMachine (
        map (name: { serverName = name; }) deniedMcpServerNames
      );
      autoDreamEnabled = true;
      autoUpdates = true;
      autoUpdatesChannel = "stable";
      teammateMode = "auto";
      theme = "dark";
      tui = "fullscreen";
      verbose = false;
      agentPushNotifEnabled = true;
      inputNeededNotifEnabled = true;
    };

    # Use shared MCP servers but exclude GitHub (Claude Code has official GitHub plugin)
    mcpServers = builtins.removeAttrs mcpServers [ "github" ];
  };
}
