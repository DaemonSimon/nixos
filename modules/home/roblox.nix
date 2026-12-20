# modules/home/roblox.nix
#
# Roblox via Sober (the Flatpak itself is declared in modules/nixos/flatpak.nix).
#
# 1. Launcher entry: the Flatpak ships its entry as "Sober" with the Sober logo.
#    A file with the same desktop ID in ~/.local/share/applications shadows it,
#    so the launcher shows a single "Roblox" entry with the Roblox logo. It keeps
#    the roblox:// link handler, so "Join" buttons on roblox.com open Sober.
# 2. Sober settings: Sober keeps its options in a JSON file it also writes
#    itself, so it cannot be a read-only store symlink. On every activation we
#    merge the keys below into it with jq and leave all other keys alone.
#    Changing one of these keys in Sober's own settings window only lasts until
#    the next rebuild: change it here instead.
#
# Window rules (cursor confined to the window etc.) live in
# dotfiles/hypr/settings/windowrules.lua, GameMode in modules/nixos/roblox.nix.
{ pkgs, lib, ... }:

let
  appId = "org.vinegarhq.Sober";
  flatpakRun = "flatpak run --branch=stable --arch=x86_64 --command=sober";

  configFile = "$HOME/.var/app/${appId}/config/sober/config.json";

  # Sober options we manage. Everything else in config.json stays as Sober wrote it.
  soberSettings = {
    discord_rpc_enabled = true; # "Playing Roblox: <game>" in Discord (Vesktop's arRPC)
    enable_gamemode = true; # ask GameMode for CPU governor/priority while playing
    server_location_indicator_enabled = true; # show which region the server is in
    close_on_leave = true; # close the window when you leave a game instead of going back to the app
    bring_back_oof = true; # old "oof" death sound
  };

  settingsJson = pkgs.writeText "sober-settings.json" (builtins.toJSON soberSettings);
  jq = "${pkgs.jq}/bin/jq";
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
    run mkdir -p "$(dirname "$cfg")"
    if [ -s "$cfg" ] && ${jq} empty "$cfg" 2>/dev/null; then
      ${jq} -s '.[0] * .[1]' "$cfg" ${settingsJson} > "$cfg.tmp"
    else
      cp ${settingsJson} "$cfg.tmp"
    fi
    if cmp -s "$cfg.tmp" "$cfg"; then
      rm -f "$cfg.tmp"
    else
      run mv "$cfg.tmp" "$cfg"
    fi
  '';
}
