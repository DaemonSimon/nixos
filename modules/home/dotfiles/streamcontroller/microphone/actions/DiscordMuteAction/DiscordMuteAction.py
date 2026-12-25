from ... import audio, icons
from ...mute_key import MuteKey


class DiscordMuteAction(MuteKey):
    """Silences only Vesktop's microphone stream, invisibly for Discord.

    The on/off state lives in the plugin settings (kept across app
    restarts); while it is on, every poll re-mutes Vesktop streams that
    appeared since (Discord opens a new one on each call join).
    """

    NAME = "Discord-only mute"

    def read_state(self) -> bool:
        muted = self.plugin_base.discord_muted()
        if muted:
            audio.set_discord_mute(True)
        return muted

    def toggle(self, muted: bool) -> None:
        self.plugin_base.set_discord_muted(muted)
        audio.set_discord_mute(muted)

    def draw_icon(self, muted: bool):
        return icons.discord_mute(muted)
