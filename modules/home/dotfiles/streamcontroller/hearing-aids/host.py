"""Runs the host's `hearing-aids-connect` (modules/home/bluetooth.nix).

Pairing needs bluetoothctl's agent, which only exists outside the Flatpak,
so the whole fail-safe ladder lives in that script; `flatpak-spawn --host`
(allowed by the app's org.freedesktop.Flatpak permission) runs it. The
script prints "STEP <text>" per step and ends with "OK" or "FAIL <reason>".

The spawned command would start in the app's working directory
(/app/bin/StreamController), which does not exist on the host, so the
portal refused to run it; --directory=/ avoids that.
"""

import subprocess

from loguru import logger

SCRIPT = "/etc/profiles/per-user/simon/bin/hearing-aids-connect"
TIMEOUT = 180  # whole ladder incl. search + pairing


def connect(progress) -> tuple[bool, str]:
    """Run the ladder; `progress(text)` gets every step. Returns (ok, reason)."""
    try:
        proc = subprocess.Popen(
            ["flatpak-spawn", "--host", "--directory=/", SCRIPT],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
    except OSError as error:
        logger.error(f"Hearing aids: cannot start {SCRIPT}: {error}")
        return False, "Fehler"
    ok, reason, finished = False, "Fehler", False
    try:
        for line in proc.stdout:
            line = line.strip()
            if line.startswith("STEP "):
                progress(line[5:])
            elif line == "OK":
                ok, reason, finished = True, "", True
            elif line.startswith("FAIL"):
                ok, reason, finished = False, line[5:] or "Fehler", True
        proc.wait(timeout=TIMEOUT)
    except subprocess.TimeoutExpired:
        proc.kill()
        return False, "Zeitüberschr."
    if not finished:  # the script never ran or died: say why in the log
        logger.error(f"Hearing aids: script gave no result: {proc.stderr.read().strip()}")
    return ok, reason
