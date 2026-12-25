# modules/home/hyprlock.nix
#
# Lock screen look, YOUR ROOM side. SUPER+L locks (keybinds.lua); the session
# keeps running underneath, unlock with the normal password. Every monitor
# shows a blurred picture of itself; clock and password field are only on the
# main monitor. Colors follow the bar's default theme (Tokyo Night).
# No automatic lock on idle: only by hand. PAM service: modules/nixos/hyprlock.nix.
{ ... }:
let
  mainMonitor = "DP-2"; # clock + password field only show up here
  font = "Hack Nerd Font";
in
{
  programs.hyprlock = {
    enable = true;
    settings = {
      general = {
        hide_cursor = true;
        ignore_empty_input = true; # Enter on an empty field does nothing
      };

      background = [{
        monitor = ""; # all monitors
        path = "screenshot";
        blur_passes = 3;
        blur_size = 8;
        brightness = 0.6;
      }];

      label = [
        {
          monitor = mainMonitor;
          text = ''cmd[update:1000] date +"%H:%M"'';
          color = "rgb(c0caf5)";
          font_size = 96;
          font_family = font;
          position = "0, 160";
          halign = "center";
          valign = "center";
        }
        {
          monitor = mainMonitor;
          text = ''cmd[update:60000] date +"%A, %d. %B"'';
          color = "rgb(a9b1d6)";
          font_size = 20;
          font_family = font;
          position = "0, 70";
          halign = "center";
          valign = "center";
        }
      ];

      input-field = [{
        monitor = mainMonitor;
        size = "300, 50";
        position = "0, -40";
        halign = "center";
        valign = "center";
        outline_thickness = 2;
        rounding = 25;
        outer_color = "rgb(7aa2f7)";
        inner_color = "rgb(1a1b26)";
        font_color = "rgb(c0caf5)";
        check_color = "rgb(7dcfff)";
        fail_color = "rgb(f7768e)";
        fade_on_empty = false;
        placeholder_text = "Passwort";
        fail_text = "Falsch";
        font_family = font;
        dots_center = true;
      }];
    };
  };
}
