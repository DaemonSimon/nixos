from ... import audio, icons
from ...mute_key import MuteKey


class FullMuteAction(MuteKey):
    """Mutes every microphone on the PC (all real input sources)."""

    NAME = "Full mute"

    def read_state(self) -> bool:
        return audio.full_mute_state()

    def toggle(self, muted: bool) -> None:
        audio.set_full_mute(muted)

    def draw_icon(self, muted: bool):
        return icons.full_mute(muted)
