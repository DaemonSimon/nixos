# modules/nixos/roblox.nix
# System side for Roblox (Sober): the GameMode daemon. Sober runs inside a
# Flatpak sandbox and reaches it through the GameMode portal, so it only works
# when gamemoded runs on the host. Sober turns it on with `enable_gamemode`
# (modules/home/roblox.nix). Other games can use it too (`gamemoderun %command%`).
{ ... }:

{
  programs.gamemode.enable = true;
}
