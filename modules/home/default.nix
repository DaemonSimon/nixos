# modules/home/default.nix
# This box loads all YOUR ROOM papers
{ config, pkgs, ... }:
{
  imports = [
    ./packages.nix
    ./update-preview.nix
    ./yazi.nix
    ./filechooser.nix
    ./firefox.nix
    ./cursor.nix
    ./hypr.nix
    ./hyprshot.nix
    ./hyprlock.nix
    ./clipboard.nix
    ./bluetooth.nix
    ./tresor.nix
    ./quickshell.nix
    ./fish.nix
    ./kitty.nix
    ./lazyvim.nix
    ./streamcontroller.nix
    ./kytyps5.nix
    ./vesktop.nix
    ./vesktop-activity.nix
    ./clips.nix
    ./mpv.nix
    ./wallpapers.nix
    ./awww.nix
    ./kdeconnect.nix
    ./phone-audio.nix
    ./unitron.nix
    ./away-lock.nix
    ./sunshine.nix
    ./screenshare.nix
    ./spike-tracker.nix
    ./spotify.nix
    ./roblox.nix
    ./ark-cheatengine.nix
    ./limiter-bot.nix
  ];

  # Your name and where your room is - MUST match users.users.simon in nixos/users.nix
  home.username = "simon";
  home.homeDirectory = "/home/simon";
  home.stateVersion = "26.05"; # same as system.stateVersion

  # Let home-manager manage itself
  programs.home-manager.enable = true;
}
