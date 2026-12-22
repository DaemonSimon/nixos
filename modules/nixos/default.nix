# modules/nixos/default.nix
# This box loads all house papers.
{ ... }:
{
  imports = [
    ./boot.nix
    ./networking.nix
    ./locale.nix
    ./audio.nix
    ./desktop.nix
    ./star-citizen.nix
    ./users.nix
    ./nix.nix
    ./packages.nix
    ./quickemu.nix
    ./xremap.nix
    ./flatpak.nix
    ./roblox.nix
    ./streamcontroller.nix
    ./update.nix
    ./sunshine.nix
    ./kdeconnect.nix
    ./filechooser.nix
    ./traffic-shaping.nix
  ];
}
