"""Main page key that opens the volume menu (pages/Lautstaerke.json)."""

import os

from loguru import logger

import globals as gl
from src.backend.PluginManager.ActionBase import ActionBase

from ... import icons

MENU_PAGE = "Lautstaerke.json"


class MixerMenu(ActionBase):
    def on_ready(self) -> None:
        self.plugin_base.prepare_action_defaults(self)
        try:
            self.set_media(image=icons.menu(), size=0.8)
        except Exception as error:
            logger.error(f"Mixer: drawing menu key failed: {error}")

    def on_key_down(self) -> None:
        mixer = self.plugin_base.mixer
        mixer.return_page = getattr(self.page, "json_path", None)
        mixer.opened()
        path = os.path.join(gl.page_manager.PAGE_PATH, MENU_PAGE)
        try:
            page = gl.page_manager.get_page(path, deck_controller=self.deck_controller)
            self.deck_controller.load_page(page)
        except Exception as error:
            logger.error(f"Mixer: could not open {path}: {error}")
