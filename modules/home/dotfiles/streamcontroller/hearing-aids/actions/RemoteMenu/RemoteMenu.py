"""Main page key that opens the hearing aids menu (pages/Hoergeraete.json).

The menu page checks the phone, the app and the hearing aids itself and
shows on its status key what is missing, so this key only switches pages
and starts the first check right away.
"""

import os

from loguru import logger

import globals as gl
from src.backend.PluginManager.ActionBase import ActionBase

from ... import remote_icons as icons

MENU_PAGE = "Hoergeraete.json"


class RemoteMenu(ActionBase):
    def on_ready(self) -> None:
        self.plugin_base.prepare_action_defaults(self)
        try:
            self.set_media(image=icons.menu(), size=0.8)
        except Exception as error:
            logger.error(f"Hearing remote: drawing menu key failed: {error}")

    def on_key_down(self) -> None:
        remote = self.plugin_base.remote
        remote.touch()
        remote.return_page = getattr(self.page, "json_path", None)
        remote.refresh(user=False)
        path = os.path.join(gl.page_manager.PAGE_PATH, MENU_PAGE)
        try:
            page = gl.page_manager.get_page(path, deck_controller=self.deck_controller)
            self.deck_controller.load_page(page)
        except Exception as error:
            logger.error(f"Hearing remote: could not open {path}: {error}")
