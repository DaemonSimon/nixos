# modules/home/bluetooth.nix
# Bluetooth helpers for the mouse and the hearing aid. They used to live by
# hand in ~/.local/bin and ~/.config/systemd/user, so a reinstall lost them.
#
#   bt-connect-priority  SUPER+Insert (dotfiles/hypr/settings/keybinds.lua):
#                        connects mouse + hearing aid, popup says how many
#                        made it.
#   naga-reconnect       user service: watches the mouse and reconnects it
#                        whenever it drops. Log: $XDG_RUNTIME_DIR/naga-reconnect.log
#
# Both only reconnect devices that are already paired. After a reinstall,
# pair them once (bar -> Bluetooth, or `bluetoothctl pair <address>`).
# Sorting the hearing aid to the top of the bar's Bluetooth list is done in
# dotfiles/quickshell/bluetooth/BluetoothModule.qml (matches "unitron").
# Bluetooth itself is switched on in hosts/nixos/default.nix.
{ pkgs, ... }:
let
  # Device addresses, see `bluetoothctl devices`. Change here after a new pairing.
  mouse = "FD:49:8B:8E:1A:FD"; # Razer Naga V2 HyperSpeed
  hearingAid = "80:28:3C:E8:C5:96"; # R-Unitron Hörsystem

  btctl = "${pkgs.bluez}/bin/bluetoothctl";
  grep = "${pkgs.gnugrep}/bin/grep";

  connectPriority = pkgs.writeShellScriptBin "bt-connect-priority" ''
    devices=( "${mouse}" "${hearingAid}" )

    ${btctl} power on >/dev/null 2>&1
    ${btctl} --timeout 15 scan on >/dev/null 2>&1 &
    scanpid=$!
    sleep 6

    ok=0
    for addr in "''${devices[@]}"; do
      for _ in 1 2 3; do
        ${btctl} info "$addr" 2>/dev/null | ${grep} -q "Connected: yes" && break
        ${btctl} connect "$addr" >/dev/null 2>&1
        sleep 2
      done
      if ${btctl} info "$addr" 2>/dev/null | ${grep} -q "Connected: yes"; then
        ok=$((ok + 1))
      fi
    done

    wait "$scanpid" 2>/dev/null
    ${pkgs.libnotify}/bin/notify-send -u low "Bluetooth" "$ok von ''${#devices[@]} Geräten verbunden"
  '';

  mouseReconnect = pkgs.writeShellScript "naga-reconnect" ''
    addr="${mouse}"
    log="''${XDG_RUNTIME_DIR:-/tmp}/naga-reconnect.log"

    log() { echo "$(${pkgs.coreutils}/bin/date '+%F %T') $1" >> "$log"; }
    connected() { ${btctl} info "$addr" 2>/dev/null | ${grep} -q "Connected: yes"; }

    log "watcher started"
    while true; do
      # not paired (yet): nothing to reconnect
      if ! ${btctl} info "$addr" >/dev/null 2>&1; then sleep 5; continue; fi
      if connected; then sleep 8; continue; fi

      log "disconnected, reconnecting"
      ${btctl} connect "$addr" >/dev/null 2>&1
      if ! connected; then
        ${pkgs.coreutils}/bin/timeout 12 ${btctl} scan on >/dev/null 2>&1
        ${btctl} connect "$addr" >/dev/null 2>&1
      fi
      if connected; then log "reconnected"; else log "reconnect failed, will retry"; fi
      sleep 10
    done
  '';
in
{
  home.packages = [ connectPriority ];

  systemd.user.services.naga-reconnect = {
    Unit = {
      Description = "Auto-reconnect Razer Naga V2 HyperSpeed over Bluetooth";
      After = [ "bluetooth.target" ];
    };
    Service = {
      ExecStart = "${mouseReconnect}";
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
