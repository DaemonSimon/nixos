# modules/home/kdeconnect.nix
#
# KDE Connect, YOUR ROOM side - starts the daemon (kdeconnectd) and the tray
# icon as systemd user services tied to graphical-session.target, which uwsm
# brings up together with Hyprland. The icon shows up in the quickshell tray.
# Firewall ports are opened in modules/nixos/kdeconnect.nix.
#
# Phone: KDE Connect from F-Droid, grant "All files access" (otherwise the
# PC cannot see Android/media, where WhatsApp keeps its pictures), pair once.
#
#   kdeconnect-app   - window: pair, browse the phone's files, send files
#   kdeconnect-cli   - same from the terminal (kdeconnect-cli --list-devices)
#
# "Browse" mounts the phone via sshfs under /run/user/1000/<device-id>/.
# Files shared from the phone ("Share" -> KDE Connect) land in ~/Downloads.
{ ... }:
{
  services.kdeconnect = {
    enable = true;
    indicator = true;
  };
}
