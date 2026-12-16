# modules/nixos/desktop.nix
# Paper for what you see on the screen
{ config, pkgs, inputs, ... }:
{
  programs.hyprland = {
    enable = true;
    xwayland.enable = true;
  };

  programs.uwsm.enable = true;

  services.greetd.enable = true;
  services.displayManager.regreet = {
    enable = true;
    theme = { package = pkgs.adw-gtk3; name = "adw-gtk3-dark"; };
    iconTheme = { package = pkgs.papirus-icon-theme; name = "Papirus-Dark"; };
    cursorTheme = { package = pkgs.apple-cursor; name = "macOS-White"; };
    font = { package = pkgs.cantarell-fonts; name = "Cantarell"; size = 14; };
    settings = {
      background = {
        path = "${inputs.wallpapers}/images/oled-mountains.jpg";
        fit = "Cover";
      };
      GTK.application_prefer_dark_theme = true;
    };
    extraCss = ''
      frame.background, .background > box > box {
        background-color: alpha(#11111b, 0.7);
        border-radius: 16px;
      }
    '';
  };

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
}
