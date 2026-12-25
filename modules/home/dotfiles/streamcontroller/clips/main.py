# StreamController plugin - save the replay buffer (last 10 min of all monitors).
from loguru import logger

from src.backend.PluginManager.PluginBase import PluginBase
from src.backend.PluginManager.ActionHolder import ActionHolder

from .actions.ClipAction.ClipAction import ClipAction

PLUGIN_ID = "com_simon_Clips"
GITHUB_REPO = "https://github.com/StreamController/PluginTemplate"


class Clips(PluginBase):
    def __init__(self):
        super().__init__()

        self.add_action_holder(ActionHolder(
            plugin_base=self,
            action_base=ClipAction,
            action_id=f"{PLUGIN_ID}::ClipAction",
            action_name="Clip (letzte 10 Minuten)",
        ))

        self.register(
            plugin_name="Clips",
            github_repo=GITHUB_REPO,
            plugin_version="1.0.0",
            app_version="1.0.0",
        )

    def prepare_action_defaults(self, action) -> None:
        """Let a freshly placed key own its image, label and background."""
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
            if permissions.get_background_control_index() != own_index:
                permissions.set_background_control_index(own_index, reload_pages=False, reload_self=False)
        except Exception as error:
            logger.error(f"Clips: could not claim image/label control: {error}")
