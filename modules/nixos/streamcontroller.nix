# modules/nixos/streamcontroller.nix
# System side for StreamController (the Stream Deck app, a Flatpak).
#
# The "Hearing Aids" plugin (modules/home/streamcontroller.nix) connects the
# hearing aids through BlueZ on the system D-Bus. The Flathub build only may
# talk to UPower there, so the plugin would get "Kein Bluetooth". This grants
# it org.bluez, system-wide (/var/lib/flatpak/overrides), like the Sober
# override in roblox.nix.
{ ... }:

{
  services.flatpak.overrides."com.core447.StreamController"."System Bus Policy"."org.bluez" = "talk";
}
