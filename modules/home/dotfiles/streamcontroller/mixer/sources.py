"""Where each volume of the menu lives, and how to read and set it.

    spotify  Spotify's own volume (MPRIS, via the host's playerctl): the
             slider in Spotify moves with it. 0..100.
    discord  Discord's own output volume (Settings > Voice & Video), via
             the Vesktop bridge (discord-deafen/vesktop/vencord-bridge.js,
             GET /volume). 0..200, 100 = normal, like in Discord.
    app:...  Every other program that plays sound right now (a game,
             Firefox, the phone's sound via scrcpy, ...): the volume of its
             PipeWire stream(s), via wpctl. The program itself does not show
             it, it has no way to be told. 0..100.
    pc       The default output (the hearing aids), via wpctl. 0..100.

Host commands run through `flatpak-spawn --host`, like the other plugins
(the Flatpak has no playerctl/wpctl/pw-dump). Every read returns
(value, muted) or None when the program is not there.
"""

import json
import subprocess
import urllib.error
import urllib.request

PLAYERCTL = "/etc/profiles/per-user/simon/bin/playerctl"
WPCTL = "/run/current-system/sw/bin/wpctl"
PW_DUMP = "/run/current-system/sw/bin/pw-dump"
SINK = "@DEFAULT_AUDIO_SINK@"
BRIDGE = "http://127.0.0.1:6459"

# streams that have their own row already
OWN_ROW = {"spotify", "vesktop", "discord"}
# nicer names for streams whose program calls itself oddly
NAMES = {"scrcpy": "Handy", "java": "Java", "firefox": "Firefox", "steam": "Steam",
         "chromium": "Chromium", "mpv": "mpv"}


def _host(*args, timeout=4):
    try:
        done = subprocess.run(["flatpak-spawn", "--host", "--directory=/", *args],
                              capture_output=True, text=True, timeout=timeout)
    except (OSError, subprocess.TimeoutExpired):
        return None
    return done.stdout.strip() if done.returncode == 0 else None


def _wpctl_read(target):
    out = _host(WPCTL, "get-volume", str(target))       # "Volume: 0.75 [MUTED]"
    try:
        return round(float(out.split()[1]) * 100), "MUTED" in out
    except (AttributeError, IndexError, ValueError):
        return None


class Spotify:
    name, caption, top, step = "spotify", "Spotify", 100, 5

    def read(self):
        out = _host(PLAYERCTL, "-p", "spotify", "volume")
        try:
            value = round(float(out) * 100)
        except (TypeError, ValueError):
            return None
        return value, value == 0

    def write(self, value):
        _host(PLAYERCTL, "-p", "spotify", "volume", f"{value / 100:.2f}")

    def mute(self, on, before):
        # Spotify has no mute of its own: 0 and back, its slider shows that
        self.write(0 if on else (before or 50))


class Discord:
    name, caption, top, step = "discord", "Discord", 200, 10

    def _get(self, query=""):
        try:
            with urllib.request.urlopen(f"{BRIDGE}/volume{query}", timeout=2) as answer:
                return json.loads(answer.read().decode())
        except (urllib.error.URLError, OSError, ValueError):
            return None

    def read(self):
        answer = self._get()
        if not answer or answer.get("volume") is None:
            return None
        value = round(answer["volume"])
        return value, value == 0

    def write(self, value):
        self._get(f"?set={value}")

    def mute(self, on, before):
        self.write(0 if on else (before or 100))


class Pc:
    name, caption, top, step = "pc", "Gesamt", 100, 5

    def read(self):
        return _wpctl_read(SINK)

    def write(self, value):
        _host(WPCTL, "set-volume", SINK, f"{value / 100:.2f}")

    def mute(self, on, before):
        _host(WPCTL, "set-mute", SINK, "1" if on else "0")


class App:
    """All playback streams of one program (Firefox often has several)."""
    top, step = 100, 5

    def __init__(self, key, caption, ids):
        self.name, self.caption, self.ids = f"app:{key}", caption, ids

    def read(self):
        return _wpctl_read(self.ids[0])

    def write(self, value):
        for node in self.ids:
            _host(WPCTL, "set-volume", str(node), f"{value / 100:.2f}")

    def mute(self, on, before):
        for node in self.ids:
            _host(WPCTL, "set-mute", str(node), "1" if on else "0")


def apps():
    """Programs playing sound right now, except the ones with their own row,
    sorted by name. None when PipeWire could not be asked."""
    out = _host(PW_DUMP, timeout=6)
    try:
        objects = json.loads(out)
    except (TypeError, ValueError):
        return None
    found = {}
    for obj in objects:
        props = (obj.get("info") or {}).get("props") or {}
        if obj.get("type") != "PipeWire:Interface:Node" \
                or props.get("media.class") != "Stream/Output/Audio":
            continue
        key = (props.get("application.name") or props.get("node.name") or "").strip()
        if not key or key.lower() in OWN_ROW:
            continue
        key = key.lower()
        caption = NAMES.get(key) or key.capitalize()
        found.setdefault(key, (caption, []))[1].append(obj["id"])
    return [App(key, caption[:9], ids) for key, (caption, ids) in
            sorted(found.items(), key=lambda item: item[1][0].lower())]


FIXED_FIRST = [Spotify(), Discord()]
FIXED_LAST = [Pc()]
