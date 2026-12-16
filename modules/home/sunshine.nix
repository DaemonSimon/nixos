# modules/home/sunshine.nix
# Sunshine is not autostarted; start/stop it from the app launcher.
{ pkgs, ... }:
let
  toggle = action: pkgs.writeShellScript "sunshine-${action}" ''
    systemctl --user ${action} sunshine
    ${pkgs.libnotify}/bin/notify-send -a Sunshine "Sunshine" "${action}: $(systemctl --user is-active sunshine)"
  '';
in
{
  xdg.desktopEntries = {
    sunshine-start = {
      name = "Sunshine starten";
      comment = "Game-Streaming-Host starten";
      exec = "${toggle "start"}";
      icon = "sunshine";
      terminal = false;
      categories = [ "Game" "Network" ];
    };
    sunshine-stop = {
      name = "Sunshine stoppen";
      comment = "Game-Streaming-Host beenden";
      exec = "${toggle "stop"}";
      icon = "sunshine";
      terminal = false;
      categories = [ "Game" "Network" ];
    };
  };
}
