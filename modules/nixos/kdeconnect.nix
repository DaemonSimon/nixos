# modules/nixos/kdeconnect.nix
#
# KDE Connect - phone <-> PC over the local WLAN, no cloud in between.
# This is the HOUSE side: it installs the package and opens the firewall
# (TCP + UDP 1714-1764) so the phone can find and reach this machine.
# The daemon itself is started per user in modules/home/kdeconnect.nix,
# because Hyprland does not run XDG autostart entries.
{ ... }:
{
  programs.kdeconnect.enable = true;
}
