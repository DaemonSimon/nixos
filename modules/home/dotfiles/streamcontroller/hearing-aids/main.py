# StreamController plugin - connect the hearing aids to this PC, and a menu
# page that sets them through the Unitron app on the phone (remote.py).
from loguru import logger

from src.backend.PluginManager.PluginBase import PluginBase
from src.backend.PluginManager.ActionHolder import ActionHolder

from .bluez import Bluez
from .remote import Remote
from .actions.ConnectAction.ConnectAction import ConnectAction
from .actions.RemoteMenu.RemoteMenu import RemoteMenu
from .actions.RemoteKey.RemoteKey import RemoteKey

PLUGIN_ID = "com_simon_HearingAids"
GITHUB_REPO = "https://github.com/StreamController/PluginTemplate"

# The hearing aids' classic Bluetooth address (bluetoothctl devices:
# "R-Unitron Hörsystem"). They have to be paired once with this PC; the key
# only connects, it does not pair.
HEARING_AIDS_ADDRESS = "80:28:3C:E8:C5:96"


class HearingAids(PluginBase):
    def __init__(self):
        super().__init__()

        # Shared by all keys: `self.plugin_base.bluez` / `.address`.
        self.bluez = Bluez()
        self.address = HEARING_AIDS_ADDRESS
        # Shared by the menu keys: values and errors from the phone.
        self.remote = Remote()

        self.add_action_holder(
            ActionHolder(
                plugin_base=self,
                action_base=ConnectAction,
                action_id=f"{PLUGIN_ID}::ConnectAction",
                action_name="Hörgeräte verbinden",
            )
        )

        self.add_action_holder(
            ActionHolder(
                plugin_base=self,
                action_base=RemoteMenu,
                action_id=f"{PLUGIN_ID}::RemoteMenu",
                action_name="Hörgeräte-Menü öffnen",
            )
        )
        self.add_action_holder(
            ActionHolder(
                plugin_base=self,
                action_base=RemoteKey,
                action_id=f"{PLUGIN_ID}::RemoteKey",
                action_name="Hörgeräte-Menü: Taste (role in settings)",
            )
        )

        self.register(
            plugin_name="Hearing Aids",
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
            logger.error(f"Hearing aids: could not claim image/label control: {error}")
