# StreamController plugin - a menu page for the volume of Spotify, Discord
# and the whole PC (mixer.py, sources.py; layout in README.md).
from loguru import logger

from src.backend.PluginManager.PluginBase import PluginBase
from src.backend.PluginManager.ActionHolder import ActionHolder

from .mixer import Mixer
from .actions.MixerMenu.MixerMenu import MixerMenu
from .actions.MixerKey.MixerKey import MixerKey

PLUGIN_ID = "com_simon_Mixer"
GITHUB_REPO = "https://github.com/StreamController/PluginTemplate"


class MixerPlugin(PluginBase):
    def __init__(self):
        super().__init__()

        # Shared by all keys: `self.plugin_base.mixer`.
        self.mixer = Mixer()

        self.add_action_holder(
            ActionHolder(
                plugin_base=self,
                action_base=MixerMenu,
                action_id=f"{PLUGIN_ID}::MixerMenu",
                action_name="Lautstärke-Menü öffnen",
            )
        )
        self.add_action_holder(
            ActionHolder(
                plugin_base=self,
                action_base=MixerKey,
                action_id=f"{PLUGIN_ID}::MixerKey",
                action_name="Lautstärke-Menü: Taste (role in settings)",
            )
        )

        self.register(
            plugin_name="Mixer",
            github_repo=GITHUB_REPO,
            plugin_version="1.0.0",
            app_version="1.0.0",
        )

    def prepare_action_defaults(self, action) -> None:
        """Let a freshly placed key own its image, labels and background."""
        try:
            state = action.get_state()
            if state is None:
                return
            permissions = state.action_permission_manager
            own_index = action.get_own_action_index()
            if own_index in (None, -1):
                return
            if permissions.get_image_control_index() != own_index:
                permissions.set_image_control_index(own_index, reload_pages=False, reload_self=False)
            for label in (0, 2):
                if permissions.get_label_control_index(label) != own_index:
                    permissions.set_label_control_index(label, own_index, reload_pages=False, reload_self=False)
            if permissions.get_background_control_index() != own_index:
                permissions.set_background_control_index(own_index, reload_pages=False, reload_self=False)
        except Exception as error:
            logger.error(f"Mixer: could not claim image/label control: {error}")
