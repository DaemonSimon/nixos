# modules/home/spike-tracker.nix
# Spike tracker: proof of who caused a ping spike. A user service pings once a
# second (AWS Frankfurt where Fortnite EU runs, Epic's own EU ping server, the
# router) and records it next to how much this PC was downloading/uploading and
# whether the anti-spike switch (modules/nixos/traffic-shaping.nix) was on.
#
# Per-second samples live only in RAM ($XDG_RUNTIME_DIR/spike-tracker/raw.csv).
# When the service stops (shutdown, logout, rebuild) they are condensed to one
# row per minute and appended to ~/.local/share/spike-tracker/YYYY-MM-DD.csv
# (~110 KB a day, kept 60 days). Plain CSV with a commented header, so any tool
# or AI can read and plot it. A hard power loss loses the unsaved session.
#
#   spike-report                          today (saved + current session)
#   spike-report 2026-12-19               a given day
#   spike-report 2026-12-19 20:00 22:30   a time window
#   spike-report live                     per-second values as they come in
{ pkgs, ... }:
let
  # Ping targets. AWS eu-central-1 = Fortnite EU servers (stable, decides what
  # a spike is); Epic EU = what Fortnite pings for matchmaking (noisier ICMP,
  # for reference); router = local network.
  aws = "dynamodb.eu-central-1.amazonaws.com";
  epic = "ping-eu.ds.on.epicgames.com";
  router = "192.168.178.1";

  spikeMs = 40; # AWS ping above this (normal: ~11 ms) or lost = spike second
  # "loading heavily" (line: 103 down / 53 up). Same values in bar/SpikeStatus.qml.
  heavyDown = 50;
  heavyUp = 25;
  keepDays = 60;

  iface = "enp10s0"; # wired interface, same as in traffic-shaping.nix
  shapingMarker = "/sys/class/net/ifb-shape"; # exists only while shaping is on
  ping = "${pkgs.iputils}/bin/ping"; # unprivileged ICMP (net.ipv4.ping_group_range), no wrapper needed
  ramDir = "$XDG_RUNTIME_DIR/spike-tracker";
  diskDir = "$HOME/.local/share/spike-tracker";

  # raw lines (time,router,aws,epic,down,up,shaping) -> one row per minute.
  # outdir set: append to outdir/<date>.csv. Otherwise: print rows of `day`.
  aggregate = pkgs.writeText "spike-aggregate.awk" ''
    BEGIN { FS = ","
      header = "# Spike tracker, one row per minute. Ping in ms from this PC (wired) to aws = AWS Frankfurt (Fortnite EU servers), epic = Epic EU ping server, router = home router. \"-\" = no reply.\n" \
               "# spike_s = seconds of the minute with aws ping > ${toString spikeMs} ms or lost; spike_s_on = of those, seconds with the anti-spike switch on. my_* = traffic of this PC in Mbit/s. shaping_pct = % of the minute the switch was on. samples = seconds measured.\n" \
               "# heavy_* = seconds in which this PC was loading heavily (down >= ${toString heavyDown} or up >= ${toString heavyUp} Mbit/s), split by switch on/off, and how many of them were spike seconds.\n" \
               "time,aws_avg,aws_max,aws_lost,epic_avg,epic_max,router_max,spike_s,my_down_avg,my_down_max,my_up_avg,my_up_max,shaping_pct,samples,spike_s_on,heavy_s_on,heavy_spike_on,heavy_s_off,heavy_spike_off" }
    function mx(n, v) { return n ? sprintf("%.1f", v) : "-" }
    function av(n, s) { return n ? sprintf("%.1f", s / n) : "-" }
    function emit(   line, f) {
      if (cur == "" || !c) return
      line = sprintf("%s,%s,%s,%d,%s,%s,%s,%d,%.1f,%.1f,%.1f,%.1f,%d,%d,%d,%d,%d,%d,%d", cur,
        av(an, as), mx(an, amax), alost, av(en, es), mx(en, emax), mx(rn, rmax), sp,
        ds / c, dmax, us / c, umax, int(on * 100 / c + 0.5), c, spon, hon, hspon, hoff, hspoff)
      if (outdir == "") { if (substr(cur, 1, 10) == day) print line }
      else {
        f = outdir "/" substr(cur, 1, 10) ".csv"
        if ((getline tmp < f) < 0) print header > f
        close(f); print line >> f; close(f)
      }
      c = an = as = amax = alost = en = es = emax = rn = rmax = sp = ds = dmax = us = umax = on = 0
      spon = hon = hspon = hoff = hspoff = 0
    }
    {
      m = substr($1, 1, 16); if (m != cur) { emit(); cur = m }
      c++
      isSpike = ($3 == "-" || $3 + 0 > ${toString spikeMs})
      heavy = ($5 + 0 >= ${toString heavyDown} || $6 + 0 >= ${toString heavyUp})
      if (isSpike && $7) spon++
      if (heavy) { if ($7) { hon++; hspon += isSpike } else { hoff++; hspoff += isSpike } }
      if ($2 != "-") { rn++; if ($2 + 0 > rmax) rmax = $2 + 0 }
      if ($3 == "-") { alost++; sp++ } else { an++; as += $3; if ($3 + 0 > amax) amax = $3 + 0; if ($3 + 0 > ${toString spikeMs}) sp++ }
      if ($4 != "-") { en++; es += $4; if ($4 + 0 > emax) emax = $4 + 0 }
      ds += $5; if ($5 + 0 > dmax) dmax = $5 + 0
      us += $6; if ($6 + 0 > umax) umax = $6 + 0
      on += $7
    }
    END { emit() }
  '';

  tools = pkgs.lib.makeBinPath [ pkgs.coreutils pkgs.gnused pkgs.gnugrep pkgs.gawk pkgs.getent pkgs.findutils ];

  tracker = pkgs.writeShellScript "spike-tracker" ''
    set -u
    export PATH=${tools}
    mkdir -p "${ramDir}"
    raw="${ramDir}/raw.csv"

    # resolve hostnames once and then every 10 minutes, not on every ping
    resolve() { getent ahostsv4 "$1" | sed -n '1s/ .*//p'; }
    p() { [ -n "$1" ] && ${ping} -n -c1 -W1 "$1" 2>/dev/null | sed -n 's/.*time=\([0-9.]*\) ms.*/\1/p'; }
    rx() { cat /sys/class/net/${iface}/statistics/rx_bytes; }
    tx() { cat /sys/class/net/${iface}/statistics/tx_bytes; }

    i=0; prx=$(rx); ptx=$(tx); pt=$(date +%s%N)
    while true; do
      if [ $((i % 600)) -eq 0 ]; then awsIp=$(resolve ${aws}); epicIp=$(resolve ${epic}); fi
      i=$((i + 1))
      now=$(date +%FT%T)

      # the three pings run in parallel so one sample stays within ~1 s
      exec 3< <(p ${router}) 4< <(p "$awsIp") 5< <(p "$epicIp")
      read -r r <&3 || r=; read -r a <&4 || a=; read -r e <&5 || e=
      exec 3<&- 4<&- 5<&-

      crx=$(rx); ctx=$(tx); ct=$(date +%s%N)
      dt=$(( (ct - pt) / 1000 )); [ "$dt" -le 0 ] && dt=1   # microseconds
      down=$(( (crx - prx) * 800 / dt )); up=$(( (ctx - ptx) * 800 / dt ))  # Mbit/s * 100
      prx=$crx; ptx=$ctx; pt=$ct
      [ -e ${shapingMarker} ] && s=1 || s=0

      printf '%s,%s,%s,%s,%d.%02d,%d.%02d,%s\n' "$now" "''${r:--}" "''${a:--}" "''${e:--}" \
        $((down / 100)) $((down % 100)) $((up / 100)) $((up % 100)) "$s" >> "$raw"

      # sleep to the start of the next second: exactly one sample per second
      rem=$((1000 - 10#$(date +%3N))); [ "$rem" -ge 1000 ] && rem=999
      sleep "$(printf '0.%03d' "$rem")"
    done
  '';

  # RAM -> SSD. Runs before start (leftovers of a crashed run) and after stop.
  flush = pkgs.writeShellScript "spike-tracker-flush" ''
    set -u
    export PATH=${tools}
    mkdir -p "${diskDir}" "${ramDir}"
    cd "${ramDir}"
    # rename first: the tracker keeps writing to a fresh raw.csv meanwhile
    [ -s raw.csv ] && mv raw.csv "flush-$(date +%s%N).csv"
    for f in flush-*.csv; do
      [ -e "$f" ] || continue
      awk -v outdir="${diskDir}" -f ${aggregate} "$f" && rm "$f"
    done
    find "${diskDir}" -name '*.csv' -mtime +${toString keepDays} -delete
    exit 0
  '';

  spike-report = pkgs.writeShellScriptBin "spike-report" ''
    set -u
    export PATH=${tools}
    ram="${ramDir}"; disk="${diskDir}"

    if [ "''${1:-}" = live ]; then
      echo "Zeit      Router  AWS     Epic    | Du ↓ Mbit  ↑ Mbit | Schalter"
      tail -n0 -F "$ram/raw.csv" 2>/dev/null | awk -F, '{ printf "%s %6s  %6s  %6s  | %8s  %6s | %s\n", substr($1,12), $2, $3, $4, $5, $6, ($7 ? "an" : "aus"); fflush() }'
      exit 0
    fi

    day=''${1:-$(date +%F)}; from=''${2:-00:00}; to=''${3:-23:59}
    { [ -f "$disk/$day.csv" ] && grep -v -e '^#' -e '^time,' "$disk/$day.csv"
      cat "$ram"/flush-*.csv "$ram/raw.csv" 2>/dev/null | awk -v day="$day" -f ${aggregate}
    } | awk -F, -v from="$from" -v to="$to" -v day="$day" -v hd=${toString heavyDown} -v hu=${toString heavyUp} '
      { hm = substr($1, 12, 5); if (hm < from || hm > to) next
        n++; spikes += $8; if ($3 != "-") { s += $2 * $14; w += $14 }
        # limiter check, counted per second: heavy-load seconds and their spikes, by switch state
        hs["an"] += $16; hsp["an"] += $17; hs["aus"] += $18; hsp["aus"] += $19
        if ($8 > 0) {
          ev++; son = $15; soff = $8 - $15
          sw = soff == 0 ? "an" : son == 0 ? "aus" : son "an/" soff "aus"
          verdict = ($10 < 10 && $12 < 5) ? "du warst fast still, nicht du" : soff == 0 ? "du hast geladen, Schalter war an" : son == 0 ? "du hast geladen, Schalter war aus" : "du hast geladen, Spikes v.a. bei Schalter " (soff >= son ? "aus" : "an")
          row[ev] = sprintf("%-6s %5ss %8s %8s %8.1f %8.1f %8s  %s", hm, $8, $3, $6, $10, $12, sw, verdict)
        } }
      function pct(k) { return hs[k] ? 100 * hsp[k] / hs[k] : 0 }
      END {
        if (!n) { print "Keine Messwerte für " day " " from "-" to "."; exit }
        printf "Spike-Report %s, %s-%s Uhr: %d Minuten gemessen, %d Spike-Sekunden. AWS-Ping im Schnitt %.1f ms.\n\n", day, from, to, n, spikes, (w ? s / w : 0)
        if (!ev) print "Keine Spikes. Die Leitung war im ganzen Zeitraum stabil."
        else {
          printf "%-6s %6s %8s %8s %8s %8s %8s  %s\n", "Minute", "Spikes", "AWS max", "Epic max", "Du ↓max", "Du ↑max", "Schalter", "Einschätzung"
          for (i = 1; i <= ev; i++) print row[i]
          print "\nPing in ms, \"Du\" = Verbrauch dieses PCs in Mbit/s (Spitze der Minute), Schalter = Zustand in den Spike-Sekunden."
        }
        printf "\nLimiter-Check (Sekunden, in denen du viel geladen hast: ↓ ab %s oder ↑ ab %s Mbit/s):\n", hd, hu
        for (j = 1; j <= 2; j++) { k = (j == 1) ? "an" : "aus"
          if (hs[k]) printf "  Schalter %-3s  %5d s unter Last, davon %4d s Spike (%.1f %%)\n", k, hs[k], hsp[k], pct(k)
          else printf "  Schalter %-3s  keine Daten\n", k }
        if (hs["an"] && hs["aus"]) print (pct("an") < pct("aus") ? "  -> Mit Schalter an gab es weniger Spikes: der Limiter wirkt." : "  -> Mit Schalter an gab es nicht weniger Spikes: Werte in traffic-shaping.nix senken.")
        else print "  -> Für einen Vergleich braucht es Last mit Schalter an UND aus."
      }'

    # bookings from the Discord bot (modules/home/limiter-bot.nix)
    ev="$disk/limiter-events.csv"
    if [ -f "$ev" ] && grep -q "^$day" "$ev"; then
      echo; echo "Limiter-Buchungen deines Bruders (Discord-Bot):"
      grep "^$day" "$ev" | awk -F, '{
        t["planned"] = "gebucht"; t["start"] = "Beginn, Limiter an"; t["end"] = "Ende"
        t["overridden"] = "von dir überschrieben"; t["reactivated"] = "vom Bruder reaktiviert"
        t["re-enabled"] = "war aus, automatisch wieder an"
        printf "  %s  %-11s  %s\n", substr($1, 12), $3, ($2 in t ? t[$2] : $2) }'
    fi
  '';
in
{
  home.packages = [ spike-report ];

  systemd.user.services.spike-tracker = {
    Unit.Description = "Ping spike tracker (RAM, saved to ~/.local/share/spike-tracker on stop)";
    Service = {
      ExecStartPre = "${flush}";
      ExecStart = "${tracker}";
      ExecStopPost = "${flush}"; # after the tracker has exited, so no sample is lost
      Restart = "always";
      RestartSec = 5;
    };
    Install.WantedBy = [ "default.target" ];
  };
}
