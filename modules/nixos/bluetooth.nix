# modules/nixos/bluetooth.nix
# BlueZ settings for the hearing aids (Bluetooth itself is switched on in
# hosts/nixos/default.nix; helpers in modules/home/bluetooth.nix).
#
# Fixes "Abgelehnt" when reconnecting the hearing aids: the adapter was not
# pairable, so pairings were made without storing a link key ("Bonded: no")
# and the aids refused the next connection. Now:
# - AlwaysPairable: pairing works any time, not only while a UI asks for it,
#   so the Stream Deck key / `hearing-aids-connect` can pair on their own.
# - JustWorksRepairing: after the aids forgot the PC (reset, power cycle in
#   pairing mode), a fresh "just works" pairing is accepted instead of being
#   rejected because an old key exists.
#
# bt-rssi: signal strength of the connected hearing aids, every 2 s, into
# /run/bt-rssi/<address> (one number in dBm, e.g. -52; empty = not
# connected). Reading it needs root (btmgmt conn-info), so a tiny root
# service writes it and the user-side away-lock (modules/home/away-lock.nix)
# only reads the file.
{ pkgs, ... }:

let
  hearingAid = "80:28:3C:E8:C5:96"; # same as in modules/home/bluetooth.nix
in
{
  hardware.bluetooth.settings.General = {
    AlwaysPairable = true;
    JustWorksRepairing = "always";
  };

  systemd.services.bt-rssi = {
    description = "Write the hearing aids' Bluetooth signal strength to /run/bt-rssi";
    after = [ "bluetooth.service" ];
    wantedBy = [ "multi-user.target" ];
    serviceConfig = {
      RuntimeDirectory = "bt-rssi";
      RuntimeDirectoryMode = "0755";
      Restart = "always";
      RestartSec = 5;
    };
    script = ''
      out=/run/bt-rssi/${hearingAid}
      while true; do
        rssi=$(${pkgs.bluez}/bin/btmgmt conn-info -t 0 ${hearingAid} 2>/dev/null \
          | ${pkgs.gawk}/bin/awk '{ for (i = 1; i < NF; i++) if ($i == "RSSI") { print $(i + 1); exit } }')
        echo "$rssi" > "$out.tmp" && mv "$out.tmp" "$out"
        sleep 2
      done
    '';
  };
}
