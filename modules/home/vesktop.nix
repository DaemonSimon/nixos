# modules/home/vesktop.nix
#
# Keeps the mute/deafen bridge alive inside Vesktop's Vencord install.
# (The bridge also has /active, used by vesktop-activity.nix.)
# Also installs the scripts the bridge runs inside Discord's page
# (dotfiles/vesktop/: "Lautstärke angleichen" per call user).
#
# Vencord's own updater rewrites vencord-custom/vencordDesktopMain.js every time
# it updates, which throws away the bridge we append to it. So we (1) re-append
# the bridge before every launch through a `vesktop` wrapper, and (2) watch the
# file so the systemd user path unit re-appends it the moment the updater touches
# it - that second bit also covers Vesktop's in-app relaunch, which skips the
# wrapper.
{ config, pkgs, lib, ... }:

let
  vesktopCfg = "${config.home.homeDirectory}/.config/vesktop";
  customDir = "${vesktopCfg}/vencord-custom";
  mainFile = "${customDir}/vencordDesktopMain.js";
  sessionFiles = "${vesktopCfg}/sessionData/vencordFiles";

  bridge = ./dotfiles/streamcontroller/discord-deafen/vesktop/vencord-bridge.js;
  bridgeFile = "${bridge}"; # store path, its hash changes with the bridge's content
  jq = "${pkgs.jq}/bin/jq";
  awk = "${pkgs.gawk}/bin/awk";
  flock = "${pkgs.util-linux}/bin/flock";

  # Idempotent: only (re)places the bridge block, never touches Vencord itself.
  ensureBridge = pkgs.writeShellScript "vesktop-bridge-guard" ''
    set -eu
    cfg=${lib.escapeShellArg vesktopCfg}
    custom=${lib.escapeShellArg customDir}
    main=${lib.escapeShellArg mainFile}
    session=${lib.escapeShellArg sessionFiles}

    # Keep Vesktop pointed at our custom Vencord directory.
    if [ -f "$cfg/state.json" ]; then
      if [ "$(${jq} -r '.vencordDir // ""' "$cfg/state.json")" != "$custom" ]; then
        ${jq} --arg d "$custom" '.vencordDir = $d' "$cfg/state.json" > "$cfg/state.json.tmp"
        mv "$cfg/state.json.tmp" "$cfg/state.json"
      fi
    fi

    # Serialise the wrapper and the watch service so the bridge is appended once.
    mkdir -p "$custom"
    exec 9>"$custom/.bridge.lock"
    ${flock} 9

    # First run ever: assemble a Vencord directory from Vesktop's own files.
    if [ ! -f "$main" ] && [ -f "$session/vencordDesktopMain.js" ]; then
      cp "$session/vencordDesktopMain.js" \
         "$session/vencordDesktopPreload.js" \
         "$session/vencordDesktopRenderer.js" \
         "$session/vencordDesktopRenderer.css" \
         "$session/package.json" \
         "$custom/"
    fi
    [ -f "$main" ] || exit 0

    # The bridge sits between begin/end marks that carry its store hash, so a
    # changed bridge replaces the old one (same scheme as screenshare.nix).
    begin="/* [vc-bridge-begin ${builtins.baseNameOf bridgeFile}] */"
    grep -qF "$begin" "$main" && exit 0

    chmod u+w "$main"
    # Drop an older bridge: a marked block, or the unmarked one from before the
    # marks existed (from its header comment to the closing brace of its try).
    ${awk} '
      index($0, "/* [vc-bridge-begin ") == 1 { marked = 1; next }
      index($0, "/* [vc-bridge-end] */") == 1 { marked = 0; next }
      marked { next }
      index($0, "/* Vesktop control bridge.") == 1 { old = 1; next }
      old == 1 && index($0, "[vc-bridge] failed to start") { old = 2; next }
      old == 2 && $0 == "}" { old = 0; next }
      old { next }
      { print }
    ' "$main" > "$main.bridge.tmp"
    mv "$main.bridge.tmp" "$main"
    {
      printf '\n%s\n' "$begin"
      cat ${bridgeFile}
      printf '\n%s\n' "/* [vc-bridge-end] */"
    } >> "$main"
    echo "vesktop-bridge: bridge (re)applied to $main"
  '';

  # Same launcher name, but the guard runs first.
  vesktopLauncher = pkgs.writeShellScriptBin "vesktop" ''
    ${ensureBridge}
    exec ${pkgs.vesktop}/bin/vesktop "$@"
  '';

  # Join the launcher with the real package so that share/applications/vesktop.desktop
  # and share/icons survive - writeShellScriptBin alone would drop them.
  vesktopWrapped = pkgs.symlinkJoin {
    name = "vesktop-wrapped-${pkgs.vesktop.version}";
    paths = [
      vesktopLauncher
      pkgs.vesktop
    ];
  };
in
{
  home.packages = [ vesktopWrapped ];

  # Scripts the bridge runs inside Discord's page (see vencord-bridge.js):
  # "Lautstärke angleichen" in a call user's right-click menu.
  xdg.configFile."vesktop/vc-renderer/autovolume.js".source = ./dotfiles/vesktop/autovolume.js;

  # A running Vesktop picks up changed scripts at once, no restart.
  home.activation.reloadVesktopRenderer = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run ${pkgs.curl}/bin/curl -s -m 3 http://127.0.0.1:6459/reload-renderer >/dev/null || true
  '';

  # Re-append the bridge as soon as Vencord's updater rewrites the file.
  systemd.user.services.vesktop-bridge-fix = {
    Unit = {
      Description = "Re-apply the Vesktop mute/deafen bridge";
    };
    Service = {
      Type = "oneshot";
      ExecStart = "${ensureBridge}";
    };
  };

  systemd.user.paths.vesktop-bridge-watch = {
    Unit = {
      Description = "Watch Vesktop's Vencord main file for updates";
    };
    Path = {
      Unit = "vesktop-bridge-fix.service";
      PathModified = mainFile;
    };
    Install = {
      WantedBy = [ "default.target" ];
    };
  };
}
