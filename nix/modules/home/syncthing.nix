{ dotlib, ... }:
# Scope: Home (Home Manager), personal machine. Declares the Syncthing folders
# this Mac shares with the Unraid server. Syncthing.app itself comes from
# Homebrew; bin/syncthing-setup reads this file after `nx up` and adds any
# missing device or folder through Syncthing's API (receive-only until
# `nx syncthing promote`).
let
  # Not a secret: a device ID only identifies a device
  unraidDeviceId = dotlib.getEnvOrFallback "NIX_SYNCTHING_UNRAID_ID" "" "";

  # Caches and environments that rebuild themselves. Thousands of tiny files
  # make a new Mac's first sync crawl, and none of them are worth copying.
  # (?d) lets Syncthing delete them when they're all that's left in a folder
  # another device deleted; otherwise that folder can never be removed and the
  # whole Syncthing folder stays out of sync
  regenerable = map (pattern: "(?d)${pattern}") [
    "**/tmp"
    "**/__pycache__"
    "**/*_env"
    "**/.venv*"
    "**/node_modules"
  ];

  # For a folder of git repositories. The first matching pattern wins, so the
  # leading rule keeps every file in each repo's .git, whatever it's called
  # (a worktree or branch can be named like a build folder). No **/dist or
  # **/build: some repos track source files under those names
  repositories = [ "!/*/.git" ] ++ regenerable ++ map (pattern: "(?d)${pattern}") [
    "**/vendor/bundle"
    "**/.build"
    "**/coverage"
    "**/.rumdl_cache"
    "**/.ruby-lsp"
  ];

  folder = name: path: ignores: {
    id = "michael-macbook-${name}";
    label = name;
    inherit path ignores;
  };
in
{
  xdg.configFile."dotfiles/syncthing.json".text = builtins.toJSON {
    inherit unraidDeviceId;
    unraidName = "Unraid Server";
    folderDefaults = {
      fsWatcherEnabled = true;
      rescanIntervalS = 3600;
      order = "random";
    };
    folders = [
      # Conductor's repositories, not its workspaces. originatesHere: the files
      # start on this Mac, so a populated folder is added send-only (see
      # bin/syncthing-setup)
      (folder "conductor-repos" "~/conductor/repos" repositories // { originatesHere = true; })
      (folder "desktop" "~/Desktop" [ ".DS_Store" ])
      (folder "dev" "~/dev" regenerable)
      (folder "documents" "~/Documents" [ ])
      (folder "downloads" "~/Downloads" [ ])
      (folder "minecraft" "~/minecraft" [ ])
      (folder "movies" "~/Movies" [ ".DS_Store" ])
      (folder "music" "~/Music" [ ".DS_Store" ])
      (folder "pictures" "~/Pictures" [ ".DS_Store" "Photo Booth Library" "Photos Library.photoslibrary" ])
      (folder "tasks" "~/tasks" ([ "/bunkr/downloads" "/bunkr/logs" ] ++ regenerable))
      (folder "writing" "~/writing" regenerable)
    ];
  };
}
