from ... import icons
from ...toggle_key import BridgeToggleAction


class DeafenAction(BridgeToggleAction):
    """Toggles Discord deafen through the Vesktop bridge (headphones icon)."""

    STATE_KEY = "deafen"
    NAME = "Deafen"

    def draw_icon(self, on: bool, available: bool):
        return icons.headphones(on, available)

    def toggle(self) -> str:
        return self.plugin_base.bridge.toggle_deafen()
