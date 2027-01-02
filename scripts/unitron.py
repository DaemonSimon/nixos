"""unitron - remote control for the hearing aids through the phone.

Built in modules/home/unitron.nix. The Unitron "Remote Plus" app on the
phone is the only thing that can set the hearing aids (volume left/right,
surroundings vs. media balance, mute). This script drives that app over
ADB, without it ever showing on the phone:

  - `unitron serve` (user service unitron-display) keeps a hidden virtual
    display on the phone (scrcpy --new-display, video thrown away) with the
    app running on it. It stops by itself after IDLE_SECONDS without use.
  - every other command makes sure that chain works (phone reachable,
    display there, app on its home screen with all three sliders), then
    taps the app and reads the result back from a screenshot.

Commands (output: one JSON line, exit code 1 on failure):
  unitron status              current values
  unitron step L|R|B +1|-1    one step on a slider (B = balance)
  unitron mute L|R|all        toggle mute (all: both sides)
  unitron show                show the app in a window on the PC

Values: L/R 0..10 (5 = the audiologist's setting), B 0..10 (0 = only
surroundings, 10 = only media). On failure "reason" is a short key label
and "hint" says what to do.

The coordinates below belong to the app's home screen on our 1080x2400
display. If an app update moves things, every command fails with
"App-Layout?" instead of tapping somewhere wrong.
"""

import io
import json
import os
import subprocess
import sys
import time

from PIL import Image

PKG = "com.sonova.unitron.rcapp"
ACTIVITY = PKG + "/com.sonova.mobileapps.userinterface.startup.RoutingActivity"
SERVICE = "unitron-display.service"
DISPLAY_SIZE = "1080x2400/420"
RUNTIME = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
STAMP = os.path.join(RUNTIME, "unitron-used")
IDLE_SECONDS = 15 * 60

TICK0, TICK_STEP, STEPS = 210, 66, 10        # x of slider ticks 0..10
SLIDERS = {"L": (1320, 1350), "R": (1572, 1602), "B": (1845, 1875)}  # y: read, tap
MUTE = {"L": (90, 1326), "R": (90, 1578)}    # button centre; white = muted
HOME_TAB = (108, 2240)


class Fail(Exception):
    def __init__(self, reason, hint):
        super().__init__(reason)
        self.reason = reason
        self.hint = hint


def run(args, timeout=10, binary=False):
    try:
        done = subprocess.run(args, capture_output=True, timeout=timeout)
    except subprocess.TimeoutExpired:
        return 1, b"" if binary else ""
    out = done.stdout if binary else done.stdout.decode(errors="replace")
    return done.returncode, out


def adb(serial, *args, timeout=10, binary=False):
    return run(["adb", "-s", serial, *args], timeout=timeout, binary=binary)


# -- phone -------------------------------------------------------------------

def ready_phones():
    _, out = run(["adb", "devices", "-l"])
    usb, other = [], []
    for line in out.splitlines()[1:]:
        parts = line.split()
        if len(parts) >= 2 and parts[1] == "device":
            (usb if " usb:" in line else other).append(parts[0])
    return usb + other


def find_phone():
    phones = ready_phones()
    if not phones:   # by mDNS: wireless debugging (port changes) or Shizuku's fixed 5555
        _, out = run(["adb", "mdns", "services"])
        for line in out.splitlines():
            parts = line.split()
            if len(parts) >= 3 and parts[1].startswith(("_adb-tls-connect", "_adb._tcp")):
                run(["adb", "connect", parts[2]], timeout=8)
        phones = ready_phones()
    if not phones:
        raise Fail("Handy?", "Handy ins WLAN, Shizuku starten")
    return phones[0]


# -- hidden display ----------------------------------------------------------

def find_display(serial):
    """(logical id, SurfaceFlinger id) of our virtual display, or None."""
    _, sf = adb(serial, "shell", "dumpsys", "SurfaceFlinger", "--display-id")
    sf_ids = {}
    for line in sf.splitlines():
        if "uniqueId=\"virtual:" in line and "scrcpy" in line:
            sf_ids[line.split("uniqueId=\"")[1].split("\"")[0]] = line.split()[1]
    if not sf_ids:
        return None
    _, act = adb(serial, "shell", "dumpsys", "activity", "activities")
    with_app = set()
    current = None
    for line in act.splitlines():
        if line.startswith("Display #"):
            current = line.split("#")[1].split()[0]
        elif PKG in line and current is not None:
            with_app.add(current)
    _, disp = adb(serial, "shell", "dumpsys", "display")
    found = []
    current = None
    for line in disp.splitlines():
        stripped = line.strip()
        if stripped.startswith("mDisplayId="):
            current = stripped.split("=")[1]
        elif stripped.startswith("mPrimaryDisplayDevice=scrcpy(") and current:
            unique = stripped.split("(", 1)[1].rstrip(")")
            if unique in sf_ids:
                found.append((current, sf_ids[unique]))
    if not found:
        return None
    found.sort(key=lambda d: d[0] not in with_app)   # one with the app first
    return found[0]


def awake(serial):
    _, out = adb(serial, "shell", "dumpsys", "power")
    return "mWakefulness=Awake" in out


def ensure_awake(serial):
    """A sleeping phone pauses the app on the hidden display (black screen,
    nothing reacts), so wake it first; its own screen lights up briefly."""
    if awake(serial):
        return
    for key in ("KEYCODE_WAKEUP", "KEYCODE_WAKEUP", "KEYCODE_POWER"):
        adb(serial, "shell", "input", "keyevent", key)
        for _ in range(6):
            time.sleep(0.5)
            if awake(serial):
                time.sleep(1)   # let the app resume
                return
    raise Fail("Handy schläft", "Handy einmal entsperren, dann nochmal")


def ensure_display(serial):
    ensure_awake(serial)
    display = find_display(serial)
    if display:
        return display
    run(["systemctl", "--user", "restart", SERVICE])
    for _ in range(20):
        time.sleep(1)
        display = find_display(serial)
        if display:
            return display
    raise Fail("Kein Bild", "Hakt, nochmal drücken")


# -- the app's screen --------------------------------------------------------

def screenshot(serial, sf_id):
    code, data = adb(serial, "exec-out", "screencap", "-d", sf_id, "-p",
                     timeout=10, binary=True)
    if code != 0 or not data:
        raise Fail("Kein Bild", "Hakt, nochmal drücken")
    return Image.open(io.BytesIO(data)).convert("RGB")


def white(pixel):
    return all(c > 235 for c in pixel)


def knob(img, y):
    """Slider value 0..10 from the white knob on row y, None if not there."""
    start = None
    for x in range(150, 960):
        if white(img.getpixel((x, y))):
            if start is None:
                start = x
        elif start is not None:
            if x - start > 60:
                centre = (start + x) / 2
                value = round((centre - TICK0) / TICK_STEP)
                if 0 <= value <= STEPS and abs(TICK0 + value * TICK_STEP - centre) < 20:
                    return value
            start = None
    return None


def read(img):
    state = {name: knob(img, y) for name, (y, _) in SLIDERS.items()}
    if any(v is None for v in state.values()):
        return None
    for side, xy in MUTE.items():
        state["mute" + side] = white(img.getpixel(xy))
    return state


def app_on(serial, display):
    _, act = adb(serial, "shell", "dumpsys", "activity", "activities")
    current = None
    for line in act.splitlines():
        if line.startswith("Display #"):
            current = line.split("#")[1].split()[0]
        elif "topResumedActivity=" in line and current == display:
            return PKG in line
    return False


def ensure_app(serial):
    """Phone, display and app ready on its home screen -> (ids, img, state)."""
    display, sf_id = ensure_display(serial)
    for attempt in range(3):
        img = screenshot(serial, sf_id)
        state = read(img)
        if state:
            return (display, sf_id), state
        if not app_on(serial, display):
            adb(serial, "shell", "am", "start", "--display", display, "-n", ACTIVITY)
            wait = 6
        else:   # app there but on another page: back to its home tab
            adb(serial, "shell", "input", "-d", display, "tap", *map(str, HOME_TAB))
            wait = 2
        for _ in range(wait * 2):
            time.sleep(0.5)
            state = read(screenshot(serial, sf_id))
            if state:
                return (display, sf_id), state
    if app_on(serial, display):
        raise Fail("HG?", "Hörgeräte an? App verbunden?")
    raise Fail("App?", "App am Handy einmal öffnen")


def tap(serial, display, x, y):
    adb(serial, "shell", "input", "-d", display, "tap", str(x), str(y))


def settle(serial, sf_id, check):
    """Wait up to 3 s for the screen to show the expected change."""
    state = None
    for _ in range(6):
        time.sleep(0.5)
        state = read(screenshot(serial, sf_id))
        if state and check(state):
            return state
    return None


# -- commands ----------------------------------------------------------------

def cmd_status(serial):
    return ensure_app(serial)[1]


def cmd_step(serial, name, delta):
    if name not in SLIDERS:
        raise Fail("Fehler", f"unbekannter Regler {name}")
    (display, sf_id), state = ensure_app(serial)
    target = max(0, min(STEPS, state[name] + int(delta)))
    if target == state[name]:
        return state
    for _ in range(2):
        tap(serial, display, TICK0 + target * TICK_STEP, SLIDERS[name][1])
        done = settle(serial, sf_id, lambda s: s[name] == target)
        if done:
            return done
    raise Fail("Nicht gesetzt", "App reagiert nicht, nochmal")


def cmd_mute(serial, which):
    (display, sf_id), state = ensure_app(serial)
    sides = ["L", "R"] if which == "all" else [which]
    if any(s not in MUTE for s in sides):
        raise Fail("Fehler", f"unbekannte Seite {which}")
    # all: mute both unless both are muted already
    want = not all(state["mute" + s] for s in sides)
    for side in sides:
        if state["mute" + side] != want:
            tap(serial, display, *MUTE[side])
            time.sleep(0.4)
    done = settle(serial, sf_id, lambda s: all(s["mute" + x] == want for x in sides))
    if not done:
        raise Fail("Nicht gesetzt", "App reagiert nicht, nochmal")
    return done


def cmd_show(serial):
    """Show the app in a window. Works also when the checks fail (hearing
    aids off, app on another page): it is the way out for everything."""
    display, _ = ensure_display(serial)
    if not app_on(serial, display):
        adb(serial, "shell", "am", "start", "--display", display, "-n", ACTIVITY)
    subprocess.Popen(["scrcpy", "-s", serial, f"--display-id={display}",
                      "--no-audio", "--window-title=Unitron Remote Plus"],
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     start_new_session=True)
    return {}


# -- hidden display service --------------------------------------------------

def touch():
    with open(STAMP, "a"):
        os.utime(STAMP)


def idle():
    try:
        return time.time() - os.path.getmtime(STAMP) > IDLE_SECONDS
    except OSError:
        return True


def serve():
    while not idle():
        try:
            serial = find_phone()
        except Fail:
            time.sleep(5)
            continue
        proc = subprocess.Popen([
            "scrcpy", "-s", serial, "--no-audio", "--no-window",
            "--record=/dev/null", "--record-format=mkv",     # video thrown away
            "--max-fps=1", "--video-bit-rate=100K",
            f"--new-display={DISPLAY_SIZE}", f"--start-app={PKG}",
        ])
        while proc.poll() is None:
            if idle():
                proc.terminate()
                proc.wait()
                return
            time.sleep(2)
        time.sleep(3)


def main(argv):
    if argv[:1] == ["serve"]:
        serve()
        return 0
    touch()
    commands = {
        "status": lambda s: cmd_status(s),
        "step": lambda s: cmd_step(s, argv[1], argv[2]),
        "mute": lambda s: cmd_mute(s, argv[1]),
        "show": lambda s: cmd_show(s),
    }
    try:
        if not argv or argv[0] not in commands:
            raise Fail("Fehler", "usage: unitron status|step X +1|mute L|R|all|show")
        result = commands[argv[0]](find_phone())
        print(json.dumps({"ok": True, **result}))
        return 0
    except IndexError:
        print(json.dumps({"ok": False, "reason": "Fehler", "hint": "Argument fehlt"}))
    except Fail as fail:
        print(json.dumps({"ok": False, "reason": fail.reason, "hint": fail.hint}))
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
