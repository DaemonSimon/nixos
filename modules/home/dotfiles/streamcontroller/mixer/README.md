# Mixer (StreamController)

A menu page for the volume of every program that plays sound. Opened by
the key with three faders, top right on the main page.

```
mute   -   %   +   back
mute   -   %   +   next  (1/2)
mute   -   %   +
```

One program per row; the rows fill themselves: **Spotify** and
**Discord** always first (dimmed with `aus` when closed), then every other
program playing sound right now (a game, Firefox, `Handy` = the phone's
sound via scrcpy, ...) by name, **Gesamt** (the whole PC) last. Three per
page; **next** turns the page, `1/2` says which one. Opening the menu
starts on page 1.

- **+ / -**: one step (5 %, Discord 10 %). Hold the key and it keeps
  going. The new value shows at once.
- **%**: the current value; press to read it again.
- **mute**: Spotify and Discord go to 0 % and back to the value before
  (they have no mute of their own); everything else uses its mute.
- **back**: back to the main page; also by itself after 2 min without a
  press.
- A program that is not there blinks red twice when pressed.

Bottom right is free on purpose: it is "full mute" on the main page, a
press there out of habit must not do anything.

The Spotify cover the main page shows across the deck is cleared on this
page (the "back" key reloads the page's empty background when it gets
ready); the main page draws it again.

## Who shows the change

- **Spotify**: its own volume slider moves, set over MPRIS (`playerctl
  -p spotify volume`, on the host via `flatpak-spawn --host`).
- **Discord**: its own output volume in Settings > Voice & Video (0-200 %,
  100 % = normal), through the Vesktop bridge's `/volume` endpoint
  (`../discord-deafen/vesktop/vencord-bridge.js`), which sends the same
  action as Discord's slider. A Vesktop started before the bridge had
  `/volume` shows `aus` until Vesktop is restarted.
- **Other programs**: the volume of their PipeWire stream(s) (`pw-dump`
  finds them, `wpctl` sets them). A game cannot be told from outside, so
  its own settings do not show it.
- **Gesamt**: the default output (the hearing aids), `wpctl`.

Code: `sources.py` (read/write per program, the stream list), `mixer.py`
(rows, pages, one worker thread, steps merged while a program answers),
`icons.py`, `actions/MixerMenu` (main page key), `actions/MixerKey` (the
menu keys, role in their settings).
