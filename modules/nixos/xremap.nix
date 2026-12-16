# modules/nixos/xremap.nix
# Paper for remapping keys below the compositor
{ config, pkgs, ... }:
{
  services.xremap = {
    enable = true;

    # Hyprland implements the wlroots foreign-toplevel protocol used by xremap's wlroots backend
    withWlroots = true;
    # prebuilt from cache.nixos.org instead of compiling the flake's own build
    package = pkgs.xremap;

    # App-specific remaps are only implemented for wlroots in user mode
    serviceMode = "user";
    userName = "simon";

    config = {
      keymap = [
        {
          name = "Firefox URL Dropdown";
          application = {
            # Matches the Hyprland window class
            only = "firefox";
          };
          remap = {
            # KEY_GRAVE is the evdev name for the physical key located at XKB code 49
            "GRAVE" = "C-l";
          };
        }
      ];
    };
  };

}
