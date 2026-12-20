# modules/nixos/roblox.nix
# System side for Roblox (Sober).
#
# - GameMode daemon. Sober runs inside a Flatpak sandbox and reaches it through
#   the GameMode portal, so it only works when gamemoded runs on the host.
#   Sober turns it on with `enable_gamemode`. Other games can use it too
#   (`gamemoderun %command%`).
# - Controller access. With `allow_gamepad_permission` on (Sober settings ->
#   gamepads/controllers), Sober refuses to start and shows "Permission Update
#   Required" asking for `flatpak override --user --device=input`. Declaring the
#   same override here (system-wide, /var/lib/flatpak/overrides) keeps it across
#   reinstalls instead of a one-off command.
{ ... }:

{
  programs.gamemode.enable = true;

  services.flatpak.overrides."org.vinegarhq.Sober".Context.devices = [ "input" ];
}
