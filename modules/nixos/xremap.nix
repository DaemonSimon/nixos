# modules/nixos/xremap.nix
# Paper for remapping keys below the compositor
#
# watch + Restart: the Naga V2 mouse is a Bluetooth device and its keyboard
# part (side buttons) disappears and comes back on every reconnect. `watch`
# makes xremap pick up input devices that appear later, Restart brings the
# service back if it dies. Both used to live in a hand-made
# ~/.config/systemd/user/xremap.service.d/override.conf that pinned an old
# xremap store path; after garbage collection removed that path xremap stopped
# starting at all (see MANUAL-CHANGES.md). Here they follow the package.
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

    # also grab keyboards that show up after start (Bluetooth reconnects)
    watch = true;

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
        {
          # The Naga V2's side buttons 1-12 send numpad keys. Roblox's hotbar
          # listens to the number row, so inside Roblox (Sober) buttons 1-3
          # become 1-3. Everywhere else they stay numpad keys.
          name = "Roblox: Naga side buttons -> hotbar";
          application = {
            only = "org.vinegarhq.Sober";
          };
          remap = {
            "KP1" = "KEY_1";
            "KP2" = "KEY_2";
            "KP3" = "KEY_3";
            # With Ctrl held, xremap would pass Ctrl on and send Ctrl+1-3, which
            # is Hyprland's workspace switch (keybinds.lua). These entries let
            # go of Ctrl for the key press, so only the hotbar slot changes.
            "C-KP1" = "KEY_1";
            "C-KP2" = "KEY_2";
            "C-KP3" = "KEY_3";
          };
        }
      ];
    };
  };

  systemd.user.services.xremap.serviceConfig = {
    Restart = "on-failure";
    RestartSec = 2;
  };
}
