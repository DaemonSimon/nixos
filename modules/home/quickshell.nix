# modules/home/quickshell.nix
# Quickshell desktop shell — symlinked to ~/.config/quickshell
{ config, pkgs, ... }:
{
  xdg.configFile."quickshell" = {
    source = ./dotfiles/quickshell;
    force = true; # on every switch: replace whatever is at ~/.config/quickshell with the managed link
    recursive = true; # per-file symlinks into the store inside a real directory, so apps can add their own files (e.g. quickshell state)
  };
}