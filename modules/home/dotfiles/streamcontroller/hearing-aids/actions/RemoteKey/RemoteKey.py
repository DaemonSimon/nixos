"""One key of the hearing aids menu page; its "role" setting says which.

Menu page (pages/Hoergeraete.json), 5 x 3:

    back     L -   L value  L +   mute L
    status   R -   R value  R +   mute R
    app      B <   balance  B >   mute both

  back      back to the page the menu was opened from (also by itself after
            RETURN_SECONDS without a press)
  status    tick = all fine; otherwise what is wrong and what to do (phone
            missing, app not running, hearing aids not in the app, ...).
            Press = check again. Turning circle while a pressed key waits.
  L/R/B     values from the app; press = read again
  +/-, <>   one step (shown at once, confirmed by the app)
  mute      toggle; "both" mutes both unless both are muted already
  app       shows the app in a window on the PC (fallback for everything
            this menu cannot do, e.g. bass and treble)

A failed press blinks the key red twice and puts the reason on it for a
few seconds; the status key keeps showing it until it works again.
"""

import os
import threading
import time

from loguru import logger

import globals as gl
from src.backend.PluginManager.ActionBase import ActionBase

from ... import remote_icons as icons

RED = [200, 30, 30, 255]
CLEAR = [0, 0, 0, 0]
RETURN_SECONDS = 120
ERROR_LABEL_SECONDS = 4
SPIN_INTERVAL = 0.08
MAIN_PAGE = " main.json"

SIDES = {"L": "L", "R": "R"}


class RemoteKey(ActionBase):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._drawn = None
        self._spinning = False
        self._flashing = False

    @property
    def role(self) -> str:
        return self.get_settings().get("role", "status")

    @property
    def remote(self):
        return self.plugin_base.remote

    # -- StreamController hooks -------------------------------------------

    def on_ready(self) -> None:
        self.plugin_base.prepare_action_defaults(self)
        if self.role == "back":
            # No Spotify cover behind the menu (same as mixer/actions/MixerKey:
            # the main page's cover key paints the whole deck background,
            # which a page without its own background would keep).
            try:
                self.deck_controller.load_background(self.page, force_reload=True)
            except Exception as error:
                logger.error(f"Hearing remote: clearing the background failed: {error}")
        self._drawn = None
        self._draw()

    def on_tick(self) -> None:
        remote = self.remote
        if self.role == "status":
            remote.poke()
            if remote.active and not self._spinning:
                self._spinning = True
                threading.Thread(target=self._spin, daemon=True).start()
        if self.role == "back" and not remote.busy \
                and time.monotonic() - remote.last_use > RETURN_SECONDS:
            self._leave()
            return
        if remote.version != self._drawn and not self._spinning and not self._flashing:
            self._draw()

    def on_key_down(self) -> None:
        remote, role = self.remote, self.role
        remote.touch()
        done = self._after
        if role == "back":
            self._leave()
        elif role in ("status", "L", "R", "B"):
            remote.refresh(done if role != "status" else None)
        elif len(role) == 2 and role[0] in "LRB" and role[1] in "+-":
            remote.step(role[0], 1 if role[1] == "+" else -1, done)
        elif role.startswith("mute"):
            remote.mute(role[4:] or "all", done)
        elif role == "app":
            remote.show(done)
        self._draw()

    # -- drawing -----------------------------------------------------------

    def _image(self):
        remote, role = self.remote, self.role
        state = remote.state if not remote.error else None
        usable = state is not None
        if role == "back":
            return icons.back()
        if role == "status":
            if remote.error:
                return icons.status_error(*remote.error)
            return icons.status_ok() if state else icons.spinner(0)
        if role in SIDES:
            muted = bool(state and state.get("mute" + role))
            return icons.side_value(role, remote.value(role) if usable else None, muted)
        if role == "B":
            return icons.balance_value(remote.value("B") if usable else None)
        if role in ("B-", "B+"):
            return icons.arrow("left" if role == "B-" else "right", usable,
                               "Umgeb." if role == "B-" else "Medien")
        if len(role) == 2 and role[1] in "+-":
            return icons.plus_minus(role[1], usable, "Links" if role[0] == "L" else "Rechts")
        if role.startswith("mute"):
            which = role[4:] or "all"
            sides = ["L", "R"] if which == "all" else [which]
            muted = bool(state) and all(state.get("mute" + s) for s in sides)
            caption = {"L": "Links", "R": "Rechts"}.get(which, "Beide")
            return icons.mute(caption, muted, usable)
        if role == "app":
            return icons.phone_app()
        return icons.status_ok()

    def _draw(self) -> None:
        self._drawn = self.remote.version
        try:
            self.set_media(image=self._image(), size=0.9, update=True)
        except Exception as error:
            logger.error(f"Hearing remote: drawing {self.role} failed: {error}")

    def _spin(self) -> None:
        frames = icons.spinner_frames()
        frame = 0
        try:
            while self.remote.active:
                self.set_media(image=frames[frame], size=0.9)
                frame = (frame + 1) % len(frames)
                time.sleep(SPIN_INTERVAL)
        except Exception as error:
            logger.error(f"Hearing remote: spinner failed: {error}")
        finally:
            self._spinning = False
            self._draw()

    # -- feedback ----------------------------------------------------------

    def _after(self, ok: bool) -> None:
        if ok or self.role == "status":
            return
        self._flashing = True
        try:
            reason = self.remote.error[0] if self.remote.error else "Fehler"
            self.set_bottom_label(reason, font_size=11)
            for _ in range(2):
                self.set_background_color(RED)
                time.sleep(0.35)
                self.set_background_color(CLEAR)
                time.sleep(0.35)
            time.sleep(ERROR_LABEL_SECONDS)
        except Exception as error:
            logger.error(f"Hearing remote: blink failed: {error}")
        finally:
            try:
                self.set_background_color(CLEAR)
                self.set_bottom_label("", font_size=11)
            except Exception:
                pass
            self._flashing = False
            self._draw()

    # -- pages -------------------------------------------------------------

    def _leave(self) -> None:
        path = self.remote.return_page or os.path.join(gl.page_manager.PAGE_PATH, MAIN_PAGE)
        try:
            page = gl.page_manager.get_page(path, deck_controller=self.deck_controller)
            self.deck_controller.load_page(page)
        except Exception as error:
            logger.error(f"Hearing remote: could not go back to {path}: {error}")
