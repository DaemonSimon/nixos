"""Key that pulls the hearing aids over to this PC.

Idle:      Bluetooth rune with a dot on each side when really connected
           (BlueZ connected AND the aids' audio output exists), struck
           through when not. No text, unless something is broken (e.g.
           "Kein Bluetooth"); top label the battery if the aids report it.
           Refreshed every few seconds, only redrawn when something changed.
Pressed:   a turning circle, the bottom label tells the current step of the
           host's fail-safe ladder `hearing-aids-connect` (Verbinde…, Neu
           verbinden…, Suche…, Entferne alt…, Kopple…), see host.py.
Success:   green background for a moment, then back to idle.
Failure:   red background blinks twice, the reason stays on the label for a
           few seconds, then back to idle.
"""

import threading
import time

from loguru import logger

from src.backend.PluginManager.ActionBase import ActionBase

from ... import host, icons
from ...bluez import BluezError

GREEN = [40, 170, 70, 255]
RED = [200, 30, 30, 255]
CLEAR = [0, 0, 0, 0]

REFRESH_SECONDS = 5      # idle status poll
SPIN_INTERVAL = 0.08     # seconds per spinner frame
ERROR_LABEL_SECONDS = 4  # how long the failure reason stays


class ConnectAction(ActionBase):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._busy = False
        self._busy_lock = threading.Lock()
        self._shown = None        # last idle state drawn, to skip redraws
        self._ticks = 0
        self._frames = icons.spinner_frames()

    # -- StreamController hooks -------------------------------------------

    def on_ready(self) -> None:
        self.plugin_base.prepare_action_defaults(self)
        self._shown = None
        self._refresh_async()

    def on_tick(self) -> None:
        self._ticks += 1
        if self._ticks % REFRESH_SECONDS == 0:
            self._refresh_async()

    def on_key_down(self) -> None:
        with self._busy_lock:
            if self._busy:
                return
            self._busy = True
        threading.Thread(target=self._run_connect, daemon=True,
                         name="hearing-aids-connect").start()

    def on_key_up(self) -> None:
        pass

    # -- idle --------------------------------------------------------------

    def _refresh_async(self) -> None:
        if self._busy:
            return
        threading.Thread(target=self._refresh, daemon=True,
                         name="hearing-aids-status").start()

    def _refresh(self) -> None:
        try:
            status = self.plugin_base.bluez.status(self.plugin_base.address)
            state = (status["connected"], status["battery"], None)
        except BluezError as error:
            # unknown to BlueZ (forgotten) is just "not connected": a press pairs
            state = (False, None, None if "gekoppelt" in str(error) else str(error))
        except Exception as error:  # never let a poll kill the key
            logger.error(f"Hearing aids: status failed: {error}")
            state = (False, None, "Fehler")
        if self._busy or state == self._shown:
            return
        self._draw_idle(state)

    def _draw_idle(self, state) -> None:
        connected, battery, problem = state
        self._shown = state
        try:
            self.set_background_color(CLEAR, update=False)
            self.set_media(image=icons.idle(connected), size=0.8, update=False)
            self.set_top_label(f"{battery}%" if battery is not None else "", font_size=12)
            self.set_bottom_label(problem or "",
                                  font_size=12)
        except Exception as error:
            logger.error(f"Hearing aids: drawing failed: {error}")

    # -- connecting --------------------------------------------------------

    def _run_connect(self) -> None:
        stop_spin = threading.Event()
        spinner = threading.Thread(target=self._spin, args=(stop_spin,), daemon=True,
                                   name="hearing-aids-spinner")
        try:
            self.set_top_label("", font_size=12)
            self._label("Start…")
            spinner.start()
            try:
                ok, reason = host.connect(self._step)
                if ok:  # double check: only green when there really is sound
                    status = self.plugin_base.bluez.status(self.plugin_base.address)
                    if not status["connected"]:
                        ok, reason = False, "Kein Ton"
            except Exception as error:
                logger.error(f"Hearing aids: connect failed: {error}")
                ok, reason = False, "Fehler"
            stop_spin.set()
            spinner.join()

            if ok:
                self.set_media(image=icons.idle(True), size=0.8, update=False)
                self._label("")
                self.set_background_color(GREEN)
                time.sleep(1.2)
                self._draw_idle((True, status.get("battery"), None))
            else:
                logger.info(f"Hearing aids: connect failed: {reason}")
                self.set_media(image=icons.idle(False), size=0.8, update=False)
                self._label(reason)
                for _ in range(2):
                    self.set_background_color(RED)
                    time.sleep(0.35)
                    self.set_background_color(CLEAR)
                    time.sleep(0.35)
                time.sleep(ERROR_LABEL_SECONDS)
                self._shown = None
        except Exception as error:
            logger.error(f"Hearing aids: {error}")
        finally:
            stop_spin.set()
            try:
                self.set_background_color(CLEAR)
            except Exception:
                pass
            self._busy = False
            self._refresh_async()

    def _step(self, text: str) -> None:
        logger.info(f"Hearing aids: {text}")
        self._label(text)

    def _spin(self, stop: threading.Event) -> None:
        frame = 0
        while not stop.is_set():
            try:
                self.set_media(image=self._frames[frame], size=0.8)
            except Exception as error:
                logger.error(f"Hearing aids: spinner failed: {error}")
                return
            frame = (frame + 1) % len(self._frames)
            stop.wait(SPIN_INTERVAL)

    def _label(self, text: str) -> None:
        try:
            self.set_bottom_label(text, font_size=12)
        except Exception as error:
            logger.error(f"Hearing aids: label failed: {error}")
