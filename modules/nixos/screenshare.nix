# modules/nixos/screenshare.nix
# Vesktop: choose what to share inside its own Stream Settings dialog (Hyprland).
#
# Stock Vesktop on Wayland asks the portal first (that is the ~1 s delay before
# the dialog opens) and then shows a dialog where the source can no longer be
# changed. The patch in patches/vesktop-hyprland-share-picker.patch lists
# screens and windows via hyprctl instead, so the dialog opens at once with a
# "What you're streaming" dropdown. After Go Live the choice is written to
# $XDG_RUNTIME_DIR/vesktop-share-target, which the portal picker in
# modules/home/screenshare.nix reads.
#
# Survives updates: Vencord updates never touch it (the patch is in Vesktop
# itself). If a nixpkgs update brings a Vesktop the patch no longer fits, the
# rebuild does NOT fail: Vesktop is built unpatched, the build log says
# "vesktop-hyprland-share-picker: patch skipped", and sharing falls back to the
# main monitor. Then the patch needs a refresh.
{ config, pkgs, ... }:
let
  patch = ./patches/vesktop-hyprland-share-picker.patch;
  hyprctl = "${config.programs.hyprland.package}/bin/hyprctl";
  grim = "${pkgs.grim}/bin/grim";
in
{
  nixpkgs.overlays = [
    (final: prev: {
      vesktop = prev.vesktop.overrideAttrs (old: {
        postPatch = (old.postPatch or "") + ''
          if patch -p1 --forward --dry-run --silent < ${patch} > /dev/null; then
            patch -p1 --forward < ${patch}
            substituteInPlace src/main/hyprlandShare.ts \
              --replace-fail '@hyprctl@' '${hyprctl}' \
              --replace-fail '@grim@' '${grim}'
          else
            echo "vesktop-hyprland-share-picker: patch skipped, does not apply to vesktop ${old.version}" >&2
          fi
        '';
      });
    })
  ];
}
