# Clips (StreamController)

One key for the replay buffer from `modules/home/clips.nix` (the last 10
minutes of all three monitors, side by side, plus sound).

- **Press:** save the buffer to `~/Videos/Clips`. Turning circle while it
  is written, green for a moment when done, two red blinks if not (reason
  on the label: `Läuft nicht` = buffer is off, `Fehler` = see the log).
  A notification shows the file; its "Ansehen" button opens it.
- **Double press:** open the newest clip in mpv, 30 s before its end.
  Mouse wheel zooms towards the pointer, left drag moves, `r` resets
  (modules/home/mpv.nix).
- **Hold (0.8 s):** switch the buffer off / on (struck-through symbol = off).

The key runs the host command `clip` through `flatpak-spawn --host`
(`host.py`); StreamController's Flatpak may do that by default
(`org.freedesktop.Flatpak`).

Installed by `modules/home/streamcontroller.nix`, like the other own plugins.
