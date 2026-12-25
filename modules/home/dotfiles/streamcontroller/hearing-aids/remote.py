"""Shared state of the hearing aids menu (all its keys use one Remote).

Talks to the host's `unitron` command (modules/home/unitron.nix,
scripts/unitron.py), which drives the Unitron Remote Plus app on the phone.
Every call checks the whole chain itself (phone, hidden display, app,
hearing aids) and answers one JSON line: the values, or a short reason and
a hint what to do. The keys only draw what is stored here.

Calls run one at a time in background threads. A step shows its new value
right away ("pending") and is confirmed by the next answer.
"""

import json
import subprocess
import threading
import time

from loguru import logger

UNITRON = "/etc/profiles/per-user/simon/bin/unitron"
POLL_SECONDS = 6          # status refresh while the menu is on screen
CALL_TIMEOUT = 60


class Remote:
    def __init__(self):
        self.state = None          # last good values: L, R, B, muteL, muteR
        self.error = None          # (reason, hint) of the last failed call
        self.busy = 0              # calls queued or running
        self.active = 0            # of those, started by a key press
        self.version = 0           # bumped on every change, keys redraw then
        self.pending = {}          # slider -> value shown before the answer
        self.last_use = time.monotonic()
        self.return_page = None    # page the menu was opened from
        self._last_refresh = 0.0
        self._queued = []          # sliders of step calls not finished yet
        self._lock = threading.Lock()
        self._count = threading.Lock()

    # -- host call ---------------------------------------------------------

    def _call(self, *args) -> dict:
        try:
            done = subprocess.run(
                ["flatpak-spawn", "--host", "--directory=/", UNITRON, *args],
                capture_output=True, text=True, timeout=CALL_TIMEOUT)
        except subprocess.TimeoutExpired:
            return {"ok": False, "reason": "Zeitüberschr.", "hint": "Handy antwortet nicht"}
        except OSError as error:
            return {"ok": False, "reason": "Fehler", "hint": str(error)}
        lines = done.stdout.strip().splitlines()
        try:
            return json.loads(lines[-1])
        except (IndexError, ValueError):
            logger.error(f"Hearing remote: unitron {args}: {done.stderr.strip()[-300:]}")
            return {"ok": False, "reason": "Fehler", "hint": "unitron lief nicht"}

    def _changed(self) -> None:
        self.version += 1

    def _run(self, args, on_done=None, slider=None, user=True) -> None:
        with self._count:
            self.busy += 1
            self.active += user
        self._changed()

        def job():
            ok = False
            try:
                with self._lock:
                    result = self._call(*args)
                ok = bool(result.get("ok"))
                values = {k: v for k, v in result.items() if k != "ok"}
                if ok:
                    if "L" in values:
                        self.state = values
                    self.error = None
                else:
                    self.error = (result.get("reason", "Fehler"), result.get("hint", ""))
                    logger.info(f"Hearing remote: unitron {' '.join(args)} failed: {self.error}")
                self._last_refresh = time.monotonic()
            finally:
                with self._count:
                    self.busy -= 1
                    self.active -= user
                    if slider:
                        self._queued.remove(slider)
                        if slider not in self._queued:
                            self.pending.pop(slider, None)
                self._changed()
                if on_done:
                    on_done(ok)

        threading.Thread(target=job, daemon=True).start()

    # -- used by the keys --------------------------------------------------

    def touch(self) -> None:
        self.last_use = time.monotonic()

    def poke(self) -> None:
        """Called every second by the menu keys: keep the values fresh."""
        if not self.busy and time.monotonic() - self._last_refresh > POLL_SECONDS:
            self.refresh(user=False)

    def refresh(self, on_done=None, user=True) -> None:
        self._run(["status"], on_done, user=user)

    def value(self, slider: str):
        if slider in self.pending:
            return self.pending[slider]
        return self.state.get(slider) if self.state else None

    def step(self, slider: str, delta: int, on_done=None) -> None:
        self.touch()
        now = self.value(slider)
        if now is not None:
            self.pending[slider] = max(0, min(10, now + delta))
        with self._count:
            self._queued.append(slider)
        self._run(["step", slider, f"{delta:+d}"], on_done, slider)

    def mute(self, which: str, on_done=None) -> None:
        self.touch()
        self._run(["mute", which], on_done)

    def show(self, on_done=None) -> None:
        self.touch()
        self._run(["show"], on_done)
