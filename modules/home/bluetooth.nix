# modules/home/bluetooth.nix
# Bluetooth helpers for the mouse and the hearing aid. They used to live by
# hand in ~/.local/bin and ~/.config/systemd/user, so a reinstall lost them.
#
#   bt-connect-priority  SUPER+Insert (dotfiles/hypr/settings/keybinds.lua):
#                        connects mouse + hearing aid, popup says how many
#                        made it.
#   hearing-aids-connect fail-safe connect for the hearing aids, used by the
#                        Stream Deck key (dotfiles/streamcontroller/hearing-aids):
#                        reconnect, and if that is refused, forget + pair fresh.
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

  # Fail-safe connect for the hearing aids (Stream Deck key, or run it by
  # hand). Prints "STEP <text>" for every step, then "OK" or "FAIL <reason>".
  # Ladder, each rung only if the one before did not give sound:
  #   1. adapter on + pairable; already connected with an audio output -> done
  #   2. paired: connect the music profile (A2DP) only, twice
  #   3. connected but no audio output: disconnect, connect again
  #   4. still nothing and the aids can be heard nearby: forget the pairing,
  #      search, pair fresh, trust, connect (needs the aids in pairing mode,
  #      i.e. just switched off and on)
  # "Connected" only counts once PipeWire shows the aids' output; then they
  # become the default output and every playing stream is moved there.
  hearingAidsConnect = pkgs.writeShellScriptBin "hearing-aids-connect" ''
    set -u
    addr="${hearingAid}"
    a2dp="0000110b-0000-1000-8000-00805f9b34fb" # A2DP sink (music), no headset profile
    sinkPrefix="bluez_output.$(echo "$addr" | ${pkgs.coreutils}/bin/tr : _)"
    pactl=${pkgs.pulseaudio}/bin/pactl
    sleep=${pkgs.coreutils}/bin/sleep
    timeout=${pkgs.coreutils}/bin/timeout

    step() { echo "STEP $1"; }
    fail() { echo "FAIL $1"; exit 1; }
    info() { ${btctl} info "$addr" 2>/dev/null; }
    has()  { info | ${grep} -q "$1: yes"; }
    sink() { $pactl list sinks short 2>/dev/null | ${pkgs.gawk}/bin/awk -v p="$sinkPrefix" 'index($2, p) == 1 { print $2; exit }'; }
    wait_sink() { # up to $1 seconds for the aids' output to appear
      for _ in $(${pkgs.coreutils}/bin/seq 1 $(( $1 * 2 ))); do
        [ -n "$(sink)" ] && return 0
        $sleep 0.5
      done
      return 1
    }
    finish() {
      s=$(sink)
      $pactl set-default-sink "$s" 2>/dev/null
      $pactl list sink-inputs short 2>/dev/null | while read -r id _; do
        $pactl move-sink-input "$id" "$s" 2>/dev/null
      done
      echo OK; exit 0
    }
    heard() { # aids nearby: classic address or their LE beacon seen in the scan
      info | ${grep} -q "RSSI:" && return 0
      ${btctl} devices 2>/dev/null | ${grep} -i "unitron" | while read -r _ dev _; do
        ${btctl} info "$dev" 2>/dev/null | ${grep} -q "RSSI:" && echo yes
      done | ${grep} -q yes
    }
    log="''${XDG_RUNTIME_DIR:-/tmp}/hearing-aids-connect.log"
    errors="" # everything bluetoothctl said while connecting
    connect_a2dp() {
      out=$($timeout 20 ${btctl} connect "$addr" "$a2dp" 2>&1) \
        || out="$out $($timeout 20 ${btctl} connect "$addr" 2>&1)"
      errors="$errors $out"
      echo "$(${pkgs.coreutils}/bin/date '+%F %T') $out" >> "$log"
      wait_sink 8
    }
    # The aids themselves rejected our stored key (they forgot the pairing).
    # Only then is deleting and re-pairing the pairing worth it; any other
    # failure (out of range, busy with the phone) keeps the stored key.
    key_rejected() {
      echo "$errors" | ${grep} -Eiq 'Authentication|key-missing|key missing|Pin or Key'
    }

    # 1 ----------------------------------------------------------------------
    step "BT an…"
    ${pkgs.util-linux}/bin/rfkill unblock bluetooth 2>/dev/null
    ${btctl} power on >/dev/null 2>&1 || fail "BT aus"
    ${btctl} pairable on >/dev/null 2>&1
    if has Connected && [ -n "$(sink)" ]; then finish; fi

    # 2 + 3 ------------------------------------------------------------------
    if has Paired && has Bonded; then
      step "Verbinde…"
      for _ in 1 2; do connect_a2dp && finish; $sleep 1; done
      if has Connected; then
        step "Neu verbinden…"
        $timeout 10 ${btctl} disconnect "$addr" >/dev/null 2>&1
        $sleep 2
        connect_a2dp && finish
      fi
      # Stored key still good: never throw the pairing away for this,
      # re-pairing would need the aids switched off and on.
      key_rejected || fail "Nicht erreichbar"
      step "Schlüssel abgelehnt"
    fi

    # 4 ----------------------------------------------------------------------
    step "Suche…"
    ${btctl} --timeout 40 scan bredr >/dev/null 2>&1 & # discovery lives as long as this client
    scan=$!
    trap 'kill $scan 2>/dev/null' EXIT
    for _ in $(${pkgs.coreutils}/bin/seq 1 30); do heard && break; $sleep 1; done
    heard || fail "Nicht gefunden"

    step "Entferne alt…"
    $timeout 10 ${btctl} remove "$addr" >/dev/null 2>&1
    $sleep 1
    step "Suche neu…"
    for _ in $(${pkgs.coreutils}/bin/seq 1 30); do
      ${btctl} devices 2>/dev/null | ${grep} -qi "$addr" && break
      $sleep 1
    done
    ${btctl} devices 2>/dev/null | ${grep} -qi "$addr" || fail "Nicht koppelbar"
    kill $scan 2>/dev/null

    step "Kopple…"
    for _ in 1 2; do
      $timeout 30 ${btctl} --agent NoInputNoOutput pair "$addr" >/dev/null 2>&1
      has Paired && break
      $sleep 2
    done
    has Paired || fail "HG aus/an!" # not in pairing mode: switch the aids off and on
    ${btctl} trust "$addr" >/dev/null 2>&1

    step "Verbinde…"
    for _ in 1 2 3; do connect_a2dp && finish; $sleep 2; done
    fail "Kein Ton"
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
  home.packages = [ connectPriority hearingAidsConnect ];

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
