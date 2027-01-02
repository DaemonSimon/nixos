"""One key of the volume menu page; its "role" setting says which.

Menu page (pages/Lautstaerke.json), 5 x 3, one program per row:

    row 0:  mute   -   %   +   back
    row 1:  mute   -   %   +   next
    row 2:  mute   -   %   +

  rows      fill themselves (mixer.py): Spotify, Discord, then every other
            program playing sound right now, Gesamt (whole PC) last
  roles     "<row>mute", "<row>-", "<row>", "<row>+" with row 0..2;
            "back", "next"
  + / -     one step (5 %, Discord 10 %); held down it keeps stepping
  %         the program's value; press = read again
  mute      Spotify/Discord: their volume to 0 and back to the value before
            (they have no mute of their own); others: mute of their stream
  next      next page of programs, "1/2" = which page (dimmed: all fit)
  back      back to the page the menu was opened from (also by itself after
            RETURN_SECONDS without a press)

Bottom right stays free: it is "full mute" on the main page, a habit press
there must not do anything here. A program that is not there (Spotify
closed, Vesktop off) is dimmed and shows "aus"; pressing it blinks red.
"""

import os
import threading
import time

from loguru import logger

import globals as gl
from src.backend.PluginManager.ActionBase import ActionBase

from ... import icons

RED = [200, 30, 30, 255]
CLEAR = [0, 0, 0, 0]
RETURN_SECONDS = 120
MAIN_PAGE = " main.json"
REPEAT_AFTER = 0.45     # hold + / - this long and it keeps stepping
REPEAT_EVERY = 0.15


def clear_background(action) -> None:
    """No deck background on the menu page.

    The main page's Spotify cover key (MediaPlugin "Thumbnail", fill mode)
    paints the cover as the background of the whole deck. Pages without a
    background of their own keep the last one (the app skips the reload
    when the setting did not change), so the cover stayed behind the menu.
    A forced reload of this page's (empty) background clears it; back on
    the main page the cover key draws it again when it gets ready.
    """
    try:
        action.deck_controller.load_background(action.page, force_reload=True)
    except Exception as error:
        logger.error(f"Mixer: clearing the background failed: {error}")


class MixerKey(ActionBase):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._drawn = None
        self._held = False
        self._flashing = False

    @property
    def role(self) -> str:
        return self.get_settings().get("role", "back")

    @property
    def mixer(self):
        return self.plugin_base.mixer

    def _split(self):
        """(row, kind): '1+' -> (1, '+'), '0' -> (0, ''), 'back' -> (None, 'back')."""
        role = self.role
        if role[:1].isdigit():
            return int(role[0]), role[1:]
        return None, role

    # -- StreamController hooks -------------------------------------------

    def on_ready(self) -> None:
        self.plugin_base.prepare_action_defaults(self)
        if self.role == "back":
            clear_background(self)
        self._drawn = None
        self._draw()

    def on_tick(self) -> None:
        mixer = self.mixer
        mixer.poke()
        if self.role == "back" and time.monotonic() - mixer.last_use > RETURN_SECONDS:
            self._leave()
            return
        if mixer.version != self._drawn and not self._flashing:
            self._draw()

    def on_key_down(self) -> None:
        mixer = self.mixer
        mixer.touch()
        row, kind = self._split()
        if row is None:
            if kind == "next":
                mixer.next_page()
            else:
                self._leave()
                return
            self._draw()
            return
        source = mixer.entry(row)
        if source is None:
            return
        if kind in ("+", "-"):
            sign = 1 if kind == "+" else -1
            if not mixer.step(source, sign):
                self._fail()
                return
            self._held = True
            threading.Thread(target=self._repeat, args=(source, sign), daemon=True).start()
        elif kind == "mute":
            if not mixer.mute(source):
                self._fail()
        else:
            mixer.refresh()
        self._draw()

    def on_key_up(self) -> None:
        self._held = False

    def _repeat(self, source, sign) -> None:
        time.sleep(REPEAT_AFTER)
        while self._held and self.mixer.step(source, sign):
            self._draw()
            time.sleep(REPEAT_EVERY)

    # -- drawing -----------------------------------------------------------

    def _image(self):
        mixer = self.mixer
        row, kind = self._split()
        if row is None:
            if kind == "next":
                return icons.next_page(mixer.page, mixer.pages())
            return icons.back()
        source = mixer.entry(row)
        if source is None:
            return icons.blank()
        name = source.name
        there = mixer.there(name)
        if kind in ("+", "-"):
            return icons.plus_minus(kind, there)
        if kind == "mute":
            return icons.mute(source.caption, mixer.muted(name), there)
        return icons.value(source.caption, mixer.value(name), source.top, mixer.muted(name))

    def _draw(self) -> None:
        self._drawn = self.mixer.version
        try:
            self.set_media(image=self._image(), size=0.9, update=True)
        except Exception as error:
            logger.error(f"Mixer: drawing {self.role} failed: {error}")

    def _fail(self) -> None:
        if self._flashing:
            return
        self._flashing = True

        def blink():
            try:
                for _ in range(2):
                    self.set_background_color(RED)
                    time.sleep(0.3)
                    self.set_background_color(CLEAR)
                    time.sleep(0.3)
            except Exception as error:
                logger.error(f"Mixer: blink failed: {error}")
            finally:
                self._flashing = False
                self._draw()

        threading.Thread(target=blink, daemon=True).start()

    # -- pages -------------------------------------------------------------

    def _leave(self) -> None:
        path = self.mixer.return_page or os.path.join(gl.page_manager.PAGE_PATH, MAIN_PAGE)
        try:
            page = gl.page_manager.get_page(path, deck_controller=self.deck_controller)
            self.deck_controller.load_page(page)
        except Exception as error:
            logger.error(f"Mixer: could not go back to {path}: {error}")
