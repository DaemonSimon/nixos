# modules/home/roblox.nix
#
# Roblox via Sober (the Flatpak itself is declared in modules/nixos/flatpak.nix).
#
# 1. Launcher entry: the Flatpak ships its entry as "Sober" with the Sober logo.
#    A file with the same desktop ID in ~/.local/share/applications shadows it,
#    so the launcher shows a single "Roblox" entry with the Roblox logo. It keeps
#    the roblox:// link handler, so "Join" buttons on roblox.com open Sober.
# 2. Sober settings: only the starting values. Sober owns its config file: it
#    writes it from its settings menu and puts `//` comment lines on top, so the
#    file isn't plain JSON. (An earlier version merged our keys with jq on every
#    rebuild; jq rejected the comments, so the whole file got overwritten.) Now
#    the values below are written only when the file doesn't exist yet, e.g.
#    after a reinstall. After that, Sober's settings menu is what counts.
#    Options: https://vinegarhq.org/Sober/Configuration/index.html
#
# Window rules (cursor confined to the window etc.) live in
# dotfiles/hypr/settings/windowrules.lua, GameMode and the controller
# permission in modules/nixos/roblox.nix.
{ pkgs, lib, ... }:

let
  appId = "org.vinegarhq.Sober";
  flatpakRun = "flatpak run --branch=stable --arch=x86_64 --command=sober";

  configFile = "$HOME/.var/app/${appId}/config/sober/config.json";

  # Starting values for a fresh config.json. Sober fills in every key missing
  # here with its own default.
  soberSettings = {
    discord_rpc_enabled = true; # "Playing Roblox: <game>" in Discord (Vesktop's arRPC)
    enable_gamemode = true; # ask GameMode for CPU governor/priority while playing
    server_location_indicator_enabled = true; # show which region the server is in
    close_on_leave = true; # close the window when you leave a game instead of going back to the app
    allow_gamepad_permission = true; # controllers; needs the --device=input override (modules/nixos/roblox.nix)
    # Frame cap 180 (DP-2's refresh) so it doesn't have to be set by hand.
    # Roblox only honours FFlags on its allowlist and silently ignores the rest
    # (no penalty), so if this one isn't allowed the cap simply stays as set in
    # Roblox's own menu (Settings -> Maximum Frame Rate, saved for all games).
    fflags.DFIntTaskSchedulerTargetFps = 180;
  };

  settingsJson = pkgs.writeText "sober-settings.json" (builtins.toJSON soberSettings);
in
{
  xdg.dataFile."icons/hicolor/scalable/apps/roblox.svg".source = ./dotfiles/roblox/roblox.svg;

  xdg.dataFile."applications/${appId}.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Roblox
    GenericName=Roblox Player
    Comment=Play Roblox (via Sober)
    Icon=roblox
    Keywords=roblox;sober;vinegar;game;gaming;
    MimeType=x-scheme-handler/roblox;x-scheme-handler/roblox-player;
    Categories=Game;
    Terminal=false
    PrefersNonDefaultGPU=true
    SingleMainWindow=true
    Exec=${flatpakRun} --file-forwarding ${appId} -- @@u %u @@
    Actions=open-settings;

    [Desktop Action open-settings]
    Name=Roblox Settings (Sober)
    Exec=${flatpakRun} ${appId} config
  '';

  home.activation.soberSettings = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    cfg="${configFile}"
    # never touch an existing file: that's Sober's (and your settings menu's)
    if [ ! -e "$cfg" ]; then
      run mkdir -p "$(dirname "$cfg")"
      run install -m 644 ${settingsJson} "$cfg"
    fi
  '';
}
