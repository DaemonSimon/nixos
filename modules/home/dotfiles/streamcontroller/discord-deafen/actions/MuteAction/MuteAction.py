from ... import icons
from ...toggle_key import BridgeToggleAction


class MuteAction(BridgeToggleAction):
    """Toggles Discord mute through the Vesktop bridge (microphone icon)."""

    STATE_KEY = "mute"
    NAME = "Mute"

    def draw_icon(self, on: bool, available: bool):
        return icons.microphone(on, available)

    def toggle(self) -> str:
        return self.plugin_base.bridge.toggle_mute()
