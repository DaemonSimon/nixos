# modules/home/ark-cheatengine.nix
# Cheat Engine for ARK: Survival Ascended, started and attached together with
# the game. For SINGLE PLAYER without BattlEye.
#
#   ark-cheatengine-install FILE   once: runs the Cheat Engine installer in
#                                  ARK's Proton prefix (ARK must be closed)
#   ark-cheatengine                used in ARK's Steam launch options:
#     /home/simon/.local/bin/ark-cheatengine %command% -NoBattlEye
#
# Why it goes through the launch options: the Steam sandbox on NixOS has its
# own /tmp, where Wine programs find each other. Cheat Engine started from a
# terminal or launcher never sees the game. A separate Steam entry with forced
# Proton would wait until ARK is closed (verb "waitforexitandrun").
#
# Cheat Engine itself is not in nixpkgs and has no installer on GitHub, so it
# is downloaded by hand from cheatengine.org and lives in the prefix.
# Log of the last start: ~/.local/state/ark-cheatengine.log
{ pkgs, ... }:
let
  appId = "2399830"; # ARK: Survival Ascended on Steam
  gameExe = "ArkAscended.exe";
  startDelay = "30"; # seconds between the game process and Cheat Engine

  # Cheat Engine runs every autorun/*.lua at start: open the game by itself.
  autoAttach = pkgs.writeText "ark-attach.lua" ''
    local timer = createTimer(nil, true)
    timer.Interval = 3000
    timer.OnTimer = function(t)
      local pid = getProcessIDFromProcessName('${gameExe}')
      if pid and pid ~= 0 then
        t.destroy()
        openProcess(pid)
      end
    end
  '';

  launch = pkgs.writeShellScript "ark-cheatengine" ''
    log="$HOME/.local/state/ark-cheatengine.log"
    ${pkgs.coreutils}/bin/mkdir -p "$HOME/.local/state"
    : > "$log"
    say() { echo "$*" >> "$log"; }

    # Wine shows Windows paths, so the "\" only matches the real game process,
    # not this script or Proton (they have the Linux path in their arguments).
    running() { LD_LIBRARY_PATH= ${pkgs.procps}/bin/pgrep -f "$1" > /dev/null; }
    pause() { LD_LIBRARY_PATH= ${pkgs.coreutils}/bin/sleep "$1"; }

    # Take Proton and its container from the game's own command: both programs
    # must use the same version, also after a Proton change in Steam.
    entry= proton= battleye= nobattleye=
    for arg in "$@"; do
      case "$arg" in
        */_v2-entry-point) entry="$arg" ;;
        */proton) proton="$arg" ;;
        *ArkAscended_BE.exe) battleye=1 ;;
        -NoBattlEye) nobattleye=1 ;;
      esac
    done

    cheatengine() {
      local exe=
      for exe in "$STEAM_COMPAT_DATA_PATH"/pfx/drive_c/Program\ Files*/Cheat\ Engine*/cheatengine-x86_64.exe; do :; done
      if [ ! -f "$exe" ]; then
        say "Cheat Engine is not installed: run ark-cheatengine-install"
        return
      fi
      if [ -z "$entry" ] || [ -z "$proton" ]; then
        say "No Proton found in the start command: $command_line"
        return
      fi
      local dir="''${exe%/*}"
      ${pkgs.coreutils}/bin/install -Dm644 ${autoAttach} "$dir/autorun/ark-attach.lua"

      until running '\\${gameExe}'; do pause 2; done
      pause ${startDelay}
      if running '\\BEService'; then
        say "BattlEye is running, Cheat Engine stays off"
        return
      fi
      say "Starting $exe"
      cd "$dir" || return
      # runinprefix starts right away instead of waiting for ARK to close
      "$entry" --verb=run -- "$proton" runinprefix "$exe" >> "$log" 2>&1
    }

    command_line="$*"
    watcher=
    if [ -n "$battleye" ] && [ -z "$nobattleye" ]; then
      say "ARK starts with BattlEye, Cheat Engine stays off"
    else
      cheatengine &
      watcher=$!
    fi

    "$@"
    rc=$?

    # Close Cheat Engine with the game, otherwise the prefix stays in use and
    # the next ARK start waits forever.
    if [ -n "$watcher" ]; then
      kill "$watcher" 2> /dev/null
      LD_LIBRARY_PATH= ${pkgs.procps}/bin/pkill -f '^[^ ]*(wine|[A-Z]:).*[/\\]cheatengine-x86_64\.exe'
    fi
    exit "$rc"
  '';

  install = pkgs.writeShellScriptBin "ark-cheatengine-install" ''
    if [ ! -f "$1" ]; then
      echo "Usage: ark-cheatengine-install ~/Downloads/<Cheat Engine installer>.exe" >&2
      exit 1
    fi
    if ${pkgs.procps}/bin/pgrep -f '\\${gameExe}' > /dev/null; then
      echo "Close ARK first." >&2
      exit 1
    fi
    exec ${pkgs.protontricks}/bin/protontricks-launch --appid ${appId} "$1"
  '';
in
{
  home.packages = [ install ];

  # Fixed path for the Steam launch options
  home.file.".local/bin/ark-cheatengine".source = launch;
}
