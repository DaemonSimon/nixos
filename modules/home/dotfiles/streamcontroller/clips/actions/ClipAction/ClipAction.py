"""Key that saves the replay buffer (the last 10 minutes of all monitors).

Idle:     "history" symbol; struck through while the buffer is off.
Press:    turning circle while the clip is written, then green for a moment
          (saved) or two red blinks (failed, reason on the label for a few s).
          Starts after DOUBLE_SECONDS, to tell it from a double press.
Double:   opens the newest clip in mpv (30 s before its end).
Hold:     (0.8 s) switches the buffer off / on, e.g. for privacy.
"""

import threading
import time

from loguru import logger

from src.backend.PluginManager.ActionBase import ActionBase

from ... import host, icons

GREEN = [40, 170, 70, 255]
RED = [200, 30, 30, 255]
CLEAR = [0, 0, 0, 0]

HOLD_SECONDS = 0.8
DOUBLE_SECONDS = 0.35   # max gap between the two presses of a double press
POLL_SECONDS = 3
SPIN_INTERVAL = 0.08
ERROR_LABEL_SECONDS = 4


class ClipAction(ActionBase):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._busy = False
        self._lock = threading.Lock()
        self._shown = None
        self._ticks = 0
        self._down_at = None
        self._pending = None      # Timer of a single press waiting for a second one
        self._frames = icons.spinner_frames()

    # -- StreamController hooks -------------------------------------------

    def on_ready(self) -> None:
        self.plugin_base.prepare_action_defaults(self)
        self._shown = None
        self._spawn(self._refresh)

    def on_tick(self) -> None:
        self._ticks += 1
        if self._ticks % POLL_SECONDS == 0 and not self._busy:
            self._spawn(self._refresh)

    def on_key_down(self) -> None:
        self._down_at = time.monotonic()

    def on_key_up(self) -> None:
        if self._down_at is None:
            return
        held = time.monotonic() - self._down_at
        self._down_at = None
        if self._busy:
            return
        if held >= HOLD_SECONDS:
            self._start(self._toggle)
        elif self._pending is not None:      # second press in time: open
            self._pending.cancel()
            self._pending = None
            self._spawn(self._open)
        else:                                # maybe the first of two
            self._pending = threading.Timer(DOUBLE_SECONDS, self._single)
            self._pending.daemon = True
            self._pending.start()

    def _single(self) -> None:
        self._pending = None
        self._start(self._save)

    def _start(self, job) -> None:
        with self._lock:
            if self._busy:
                return
            self._busy = True
        self._spawn(job)

    # -- work --------------------------------------------------------------

    @staticmethod
    def _spawn(job) -> None:
        threading.Thread(target=job, daemon=True).start()

    def _refresh(self) -> None:
        running = host.running()
        if not self._busy and running != self._shown:
            self._draw_idle(running)

    def _draw_idle(self, running: bool) -> None:
        self._shown = running
        try:
            self.set_background_color(CLEAR, update=False)
            self.set_media(image=icons.idle(running), size=0.75, update=False)
            self.set_bottom_label("", font_size=12)
        except Exception as error:
            logger.error(f"Clips: drawing failed: {error}")

    def _open(self) -> None:
        ok, out = host.run("open", timeout=10)
        logger.info(f"Clips: open -> {ok} {out}")
        if not ok:
            self._label("Kein Clip" if "Noch kein" in out else "Fehler")
            time.sleep(ERROR_LABEL_SECONDS)
            self._label("")

    def _toggle(self) -> None:
        try:
            ok, out = host.run("toggle", timeout=15)
            logger.info(f"Clips: toggle -> {ok} {out}")
        finally:
            self._busy = False
            self._shown = None
            self._refresh()

    def _save(self) -> None:
        stop = threading.Event()
        spinner = threading.Thread(target=self._spin, args=(stop,), daemon=True)
        try:
            spinner.start()
            ok, out = host.run("save")
            stop.set()
            spinner.join()
            if ok:
                logger.info("Clips: saved")
                self.set_media(image=icons.idle(True), size=0.75, update=False)
                self.set_background_color(GREEN)
                time.sleep(1.2)
            else:
                logger.info(f"Clips: save failed: {out}")
                self.set_media(image=icons.idle(host.running()), size=0.75, update=False)
                self._label("Läuft nicht" if "läuft nicht" in out else "Fehler")
                for _ in range(2):
                    self.set_background_color(RED)
                    time.sleep(0.35)
                    self.set_background_color(CLEAR)
                    time.sleep(0.35)
                time.sleep(ERROR_LABEL_SECONDS)
        except Exception as error:
            logger.error(f"Clips: {error}")
        finally:
            stop.set()
            try:
                self.set_background_color(CLEAR)
                self._label("")
            except Exception:
                pass
            self._busy = False
            self._shown = None
            self._refresh()

    def _spin(self, stop: threading.Event) -> None:
        frame = 0
        while not stop.is_set():
            try:
                self.set_media(image=self._frames[frame], size=0.75)
            except Exception as error:
                logger.error(f"Clips: spinner failed: {error}")
                return
            frame = (frame + 1) % len(self._frames)
            stop.wait(SPIN_INTERVAL)

    def _label(self, text: str) -> None:
        try:
            self.set_bottom_label(text, font_size=12)
        except Exception as error:
            logger.error(f"Clips: label failed: {error}")
