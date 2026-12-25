"""Shared logic of the Deafen and Mute keys.

The key shows the symbol (headphones / microphone), struck through while
deafened / muted, faint while Vesktop or its bridge is not reachable. No
text. The state is polled from the bridge's /state every couple of seconds,
so a click inside Discord shows up on the deck too; only changes redraw.
"""

import threading
import time

from loguru import logger

from src.backend.PluginManager.ActionBase import ActionBase

POLL_SECONDS = 2


class BridgeToggleAction(ActionBase):
    # set by the subclasses
    STATE_KEY = ""        # "deafen" / "mute" in the bridge's /state
    NAME = ""             # for the log

    def draw_icon(self, on: bool, available: bool):
        raise NotImplementedError

    def toggle(self) -> str:
        raise NotImplementedError

    # ---------------------------------------------------------------------

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._on = False          # last known state
        self._shown = None        # (on, available) last drawn
        self._ticks = 0
        self._polling = threading.Lock()

    def on_ready(self) -> None:
        self.plugin_base.prepare_action_defaults(self)
        self._shown = None
        self._draw(self._on, True)
        self._poll_async()

    def on_tick(self) -> None:
        self._ticks += 1
        if self._ticks % POLL_SECONDS == 0:
            self._poll_async()

    def on_key_down(self) -> None:
        threading.Thread(target=self._press, daemon=True).start()

    def on_key_up(self) -> None:
        pass

    # ---------------------------------------------------------------------

    def _press(self) -> None:
        try:
            result = self.toggle()
            logger.info(f"Discord {self.NAME}: bridge replied '{result}'")
        except Exception as error:
            logger.error(f"Discord {self.NAME}: {error}")
            self._draw(self._on, False)
            return
        if result and result not in ("null", "no-window"):
            # Shown at once; the poll below corrects it if Discord disagrees.
            self._on = not self._on
            self._draw(self._on, True)
        time.sleep(0.3)  # let Discord update its button first
        self._poll()

    def _poll_async(self) -> None:
        threading.Thread(target=self._poll, daemon=True).start()

    def _poll(self) -> None:
        if not self._polling.acquire(blocking=False):
            return
        try:
            state = self.plugin_base.bridge.state()
            if state is None:
                self._draw(self._on, False)
                return
            value = state.get(self.STATE_KEY)
            if value is not None:
                self._on = bool(value)
            self._draw(self._on, True)
        except Exception as error:
            logger.error(f"Discord {self.NAME}: poll failed: {error}")
        finally:
            self._polling.release()

    def _draw(self, on: bool, available: bool) -> None:
        if (on, available) == self._shown:
            return
        self._shown = (on, available)
        try:
            self.set_media(image=self.draw_icon(on, available), size=0.75, update=False)
            self.set_bottom_label("", font_size=12)
        except Exception as error:
            logger.error(f"Discord {self.NAME}: drawing failed: {error}")
