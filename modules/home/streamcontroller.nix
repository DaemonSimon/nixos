# modules/home/streamcontroller.nix
#
# Installs our own StreamController plugins ("Discord Deafen", "Hearing
# Aids"), and brings back the Stream Deck layout after a reinstall.
# Hearing Aids also needs BlueZ access for the Flatpak, granted in
# modules/nixos/streamcontroller.nix.
#
# StreamController runs as a Flatpak whose sandbox cannot read the Nix store,
# so the plugins cannot simply be symlinked in like most home-manager files.
# Instead we copy them into the app's data directory on every activation. That
# directory is shared by the Flatpak and the Nix build of StreamController.
#
# Layout (which key does what, deck brightness) lives in
# dotfiles/streamcontroller/layout, in the same folders the app uses
# (pages/, decks/). It is only copied in when the app has no pages yet, i.e.
# on a fresh install: afterwards the app's own editor is what counts, and a
# rebuild never undoes a change made there. After changing the layout in the
# app, run `streamdeck-save` to copy it back into this repo.
#
# Store plugins the layout uses (Media for Spotify/Firefox, MicMute) are
# pinned below and also only installed when missing, so the Store's
# auto-update keeps working.
{ lib, pkgs, ... }:

let
  dataDir = "$HOME/.var/app/com.core447.StreamController/data";

  # Own plugins: id = folder name in plugins/ (= "id" in its manifest.json).
  ownPlugins = [
    { id = "com_simon_DiscordDeafen"; src = ./dotfiles/streamcontroller/discord-deafen; }
    { id = "com_simon_HearingAids"; src = ./dotfiles/streamcontroller/hearing-aids; }
  ];

  layoutSource = ./dotfiles/streamcontroller/layout;
  # where `streamdeck-save` writes; the repo checkout, not the store copy
  layoutRepo = "/etc/nixos/modules/home/dotfiles/streamcontroller/layout";

  # Store plugins: id = the app's folder name, rev = the commit the Store
  # installed (it writes it to <plugin>/VERSION).
  storePlugins = [
    {
      id = "com_core447_MediaPlugin";
      src = pkgs.fetchFromGitHub {
        owner = "StreamController";
        repo = "MediaPlugin";
        rev = "e77ea626dc744fda41f43b0a78d11f099aa6d80a";
        hash = "sha256-DwEq4hDQVjbr/b9/UlSzqAKNXJs438Xn6xmr/mrbpuM=";
      };
    }
    {
      id = "com_core447_MicMute";
      src = pkgs.fetchFromGitHub {
        owner = "StreamController";
        repo = "MicMute";
        rev = "f7eb9541bdcd681780c8b8b860fc6be9e335750f";
        hash = "sha256-YhbABzN4qsXhPLmhfpL13DzxCP6RoDUSWHglK0fnwQY=";
      };
    }
  ];

  streamdeckSave = pkgs.writeShellScriptBin "streamdeck-save" ''
    set -eu
    data="${dataDir}"
    for sub in pages decks; do
      from="$data/$sub"; [ "$sub" = decks ] && from="$data/settings/decks"
      ${pkgs.coreutils}/bin/mkdir -p "${layoutRepo}/$sub"
      ${pkgs.coreutils}/bin/rm -f "${layoutRepo}/$sub"/*.json
      ${pkgs.coreutils}/bin/cp "$from"/*.json "${layoutRepo}/$sub/"
    done
    ${pkgs.coreutils}/bin/chmod 644 "${layoutRepo}"/*/*.json
    echo "Stream-Deck-Belegung gespeichert in ${layoutRepo}"
  '';
in
{
  home.packages = [ streamdeckSave ];

  home.activation.installOwnStreamControllerPlugins = lib.hm.dag.entryAfter [ "writeBoundary" ] (''
    tree_checksum() {
      ( cd "$1" && find . -type f ! -path '*/__pycache__/*' -exec cksum {} + | sort ) | cksum
    }
  '' + lib.concatMapStrings (p: ''
    plugin_source="${p.src}"
    plugin_dir="${dataDir}/plugins/${p.id}"
    # Only touch the plugin tree when it differs from the source. Replacing it
    # while StreamController is running makes the live app drop the plugin.
    if [ ! -d "$plugin_dir" ] || [ "$(tree_checksum "$plugin_dir")" != "$(tree_checksum "$plugin_source")" ]; then
      run rm -rf "$plugin_dir"
      run mkdir -p "$plugin_dir"
      run cp -r "$plugin_source/." "$plugin_dir/"
      run chmod -R u+w "$plugin_dir"
    fi
  '') ownPlugins);

  home.activation.restoreStreamDeckLayout = lib.hm.dag.entryAfter [ "writeBoundary" ] (''
    data="${dataDir}"
  '' + lib.concatMapStrings (p: ''
    if [ ! -d "$data/plugins/${p.id}" ]; then
      run mkdir -p "$data/plugins/${p.id}"
      run cp -r "${p.src}/." "$data/plugins/${p.id}/"
      run chmod -R u+w "$data/plugins/${p.id}"
      run sh -c 'echo "${p.src.rev}" > "$1"' _ "$data/plugins/${p.id}/VERSION"
    fi
  '') storePlugins + ''
    if ! ls "$data/pages/"*.json >/dev/null 2>&1; then
      run mkdir -p "$data/pages" "$data/settings/decks"
      run cp "${layoutSource}/pages/." "$data/pages/" -r
      run cp -n "${layoutSource}/decks/." "$data/settings/decks/" -r
      run chmod -R u+w "$data/pages" "$data/settings/decks"
    fi
  '');
}
