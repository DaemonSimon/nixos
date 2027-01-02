"""Microphone muting through PulseAudio/PipeWire (pulsectl ships with the app).

Full mute:     mutes every real input source (the mics, the hearing aids'
               mic), so nothing on the PC hears you. Monitors and the
               snd_aloop loopback are left alone; they are no microphones.
Discord mute:  mutes only Vesktop's recording stream (a "source output").
               Discord then just gets silence: it shows no mute icon and
               plays no mute sound to the others. Discord opens a new stream
               on every call join, so `enforce()` re-mutes new ones every
               second while it is on.
"""

import os

import pulsectl

CLIENT = "streamdeck-microphone"
# matched case-insensitively against the stream's application properties
DISCORD_HINTS = ("vesktop", "discord")


def connect(client: str):
    """Open a PulseAudio/PipeWire connection that survives audio restarts.

    Inside the Flatpak, PULSE_SERVER points at /run/flatpak/pulse/native, a
    bind mount of the socket file as it was when the app started. When
    pipewire-pulse restarts, that mount keeps pointing at the old, dead
    socket ("Failed to connect to pulseaudio server" until the app is
    restarted; once the stuck Discord mute could not be switched off). The
    runtime directory itself is shared live, so its socket is tried first.
    """
    path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/run/user/1000"), "pulse", "native")
    if os.path.exists(path):
        try:
            return pulsectl.Pulse(client, server=f"unix:{path}")
        except pulsectl.PulseError:
            pass
    return pulsectl.Pulse(client)


def _real_sources(pulse):
    for source in pulse.source_list():
        name = source.name or ""
        if source.proplist.get("device.class") == "monitor" or name.endswith(".monitor"):
            continue
        if "snd_aloop" in name:
            continue
        yield source


def full_mute_state() -> bool:
    """True when every real microphone is muted."""
    with connect(CLIENT) as pulse:
        sources = list(_real_sources(pulse))
        return bool(sources) and all(s.mute for s in sources)


def set_full_mute(muted: bool) -> None:
    with connect(CLIENT) as pulse:
        for source in _real_sources(pulse):
            pulse.source_mute(source.index, muted)


def _is_discord(stream) -> bool:
    props = stream.proplist
    text = " ".join(str(props.get(key, "")) for key in (
        "application.name", "application.process.binary",
        "application.id", "node.name", "application.icon_name"))
    return any(hint in text.lower() for hint in DISCORD_HINTS)


def discord_streams() -> int:
    """How many Vesktop recording streams exist right now (0 = not in a call)."""
    with connect(CLIENT) as pulse:
        return sum(1 for s in pulse.source_output_list() if _is_discord(s))


def set_discord_mute(muted: bool) -> int:
    """Mute/unmute Vesktop's recording streams; returns how many changed."""
    changed = 0
    with connect(CLIENT) as pulse:
        for stream in pulse.source_output_list():
            if _is_discord(stream) and bool(stream.mute) != muted:
                pulse.source_output_mute(stream.index, muted)
                changed += 1
    return changed
