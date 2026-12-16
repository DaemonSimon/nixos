# modules/home/hypr.nix
# Hyprland configuration — symlinked to ~/.config/hypr
{ config, pkgs, ... }:
{
  xdg.configFile."hypr" = {
    source = ./dotfiles/hypr;
    force = true; # on every switch: replace whatever is at ~/.config/hypr with the managed link
    recursive = true; # per-file symlinks into the store inside a real directory, so apps can add their own files (e.g. quickshell state)
  };
}
