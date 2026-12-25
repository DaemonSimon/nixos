# StreamController plugin - full microphone mute and a hidden Discord-only mute.
from loguru import logger

from src.backend.PluginManager.PluginBase import PluginBase
from src.backend.PluginManager.ActionHolder import ActionHolder

from .actions.FullMuteAction.FullMuteAction import FullMuteAction
from .actions.DiscordMuteAction.DiscordMuteAction import DiscordMuteAction

PLUGIN_ID = "com_simon_Microphone"
GITHUB_REPO = "https://github.com/StreamController/PluginTemplate"


class Microphone(PluginBase):
    def __init__(self):
        super().__init__()
        self._discord_muted = None

        self.add_action_holder(ActionHolder(
            plugin_base=self,
            action_base=FullMuteAction,
            action_id=f"{PLUGIN_ID}::FullMuteAction",
            action_name="Full Mute (alle Mikros)",
        ))
        self.add_action_holder(ActionHolder(
            plugin_base=self,
            action_base=DiscordMuteAction,
            action_id=f"{PLUGIN_ID}::DiscordMuteAction",
            action_name="Discord-only Mute (unsichtbar)",
        ))

        self.register(
            plugin_name="Microphone",
            github_repo=GITHUB_REPO,
            plugin_version="1.0.0",
            app_version="1.0.0",
        )

    # Discord-only mute state: in memory, saved to the plugin's settings.json
    # (data/settings/plugins/, outside the plugin folder) for app restarts.
    def discord_muted(self) -> bool:
        if self._discord_muted is None:
            self._discord_muted = bool(self.get_settings().get("discord_muted", False))
        return self._discord_muted

    def set_discord_muted(self, muted: bool) -> None:
        self._discord_muted = muted
        settings = self.get_settings()
        settings["discord_muted"] = muted
        self.set_settings(settings)

    def prepare_action_defaults(self, action) -> None:
        """Let a freshly placed key own its image and label."""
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
            if permissions.get_label_control_index(2) != own_index:
                permissions.set_label_control_index(2, own_index, reload_pages=False, reload_self=False)
        except Exception as error:
            logger.error(f"Microphone: could not claim image/label control: {error}")
