"""Shared logic of the two mute keys: no text, the icon says it all.

Audio calls run in a worker thread (never on the app's tick/UI thread); the
key polls once a second and only redraws when the state changed.
"""

import threading

from loguru import logger

from src.backend.PluginManager.ActionBase import ActionBase


class MuteKey(ActionBase):
    NAME = ""

    # subclasses: read / flip the state, draw it
    def read_state(self) -> bool:
        raise NotImplementedError

    def toggle(self, muted: bool) -> None:
        raise NotImplementedError

    def draw_icon(self, muted: bool):
        raise NotImplementedError

    # ---------------------------------------------------------------------

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._shown = None
        self._lock = threading.Lock()

    def on_ready(self) -> None:
        self.plugin_base.prepare_action_defaults(self)
        self._shown = None
        self._run(self._poll)

    def on_tick(self) -> None:
        self._run(self._poll)

    def on_key_down(self) -> None:
        self._run(self._press, wait=True)

    def on_key_up(self) -> None:
        pass

    # ---------------------------------------------------------------------

    def _run(self, job, wait: bool = False) -> None:
        def body():
            if not self._lock.acquire(blocking=wait):
                return  # a poll is still running; skip this one
            try:
                job()
            except Exception as error:
                logger.error(f"{self.NAME}: {error}")
            finally:
                self._lock.release()
        threading.Thread(target=body, daemon=True).start()

    def _poll(self) -> None:
        self._draw(self.read_state())

    def _press(self) -> None:
        muted = not self.read_state()
        self.toggle(muted)
        logger.info(f"{self.NAME}: {'muted' if muted else 'unmuted'}")
        self._draw(muted)

    def _draw(self, muted: bool) -> None:
        if muted == self._shown:
            return
        self._shown = muted
        self.set_media(image=self.draw_icon(muted), size=0.75, update=False)
        self.set_bottom_label("", font_size=12)
