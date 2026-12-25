# Microphone (StreamController)

Two mute keys, no text, white like the other keys, struck through while on.

- **Full Mute** (bottom right, plain microphone): mutes every real
  microphone on the PC, including the hearing aids' mic. Monitors and the
  `snd_aloop` loopback are left alone. The state is read from the system,
  so a mute from elsewhere shows up too.
- **Discord-only Mute** (bottom row, middle; microphone in a speech
  bubble): mutes only Vesktop's recording stream in PipeWire. Discord just
  gets silence, so it shows no mute icon and plays no mute sound to the
  others in the call. Discord opens a new stream on every call join, so
  while the key is on it re-mutes new Vesktop streams every second. The
  on/off state is kept in `data/settings/plugins/com_simon_Microphone/`
  and survives app restarts.

Vesktop's stream is found by "vesktop" or "discord" in its application
properties (`DISCORD_HINTS` in `audio.py`). Uses pulsectl, which ships with
the StreamController Flatpak (pulseaudio socket, no extra permission).

Installed by `modules/home/streamcontroller.nix`, like the other own plugins.
