# Hearing Aids (StreamController)

One key that pulls the hearing aids over to this PC, e.g. when they are
still connected to the phone. Sits bottom left on the deck.

## What the key shows

- **Idle:** connected = Bluetooth rune with a dot on each side, not
  connected = rune struck through (like `bluetooth-connect` /
  `bluetooth-off` in Nerd Fonts). No text, no colours, no blinking; a
  label only appears when something is broken (e.g. `Kein Bluetooth`).
- **After a press:** a turning circle; the bottom label shows the step:
  `Suche…`, `Gefunden nah/mittel/weit` (signal strength), `Verbinde…`.
- **Worked:** green for a moment, then idle again.
- **Failed:** blinks red twice; the reason stays on the label for a few
  seconds (`Nicht gekoppelt`, `Abgelehnt`, `Zeitüberschr.`, `BT aus`,
  `Kein Bluetooth`, ...).

## How

Connecting runs the host script `hearing-aids-connect`
(`modules/home/bluetooth.nix`) through `flatpak-spawn --host` (`host.py`),
because pairing needs bluetoothctl's agent outside the sandbox. Its ladder,
each step only if the one before gave no sound:

1. Bluetooth on + pairable; already connected with sound -> done.
2. Paired: connect the music profile (A2DP) only, twice.
3. Connected but no sound: disconnect, connect again.
4. Only if the aids rejected the stored key (else `Nicht erreichbar`,
   pairing kept): forget the pairing, search, pair fresh, trust,
   connect. Needs the aids in pairing mode, i.e. switch them off and on,
   then press the key.

Failure = two red blinks with the reason (`Nicht gefunden` = off or not in
pairing mode, `HG aus/an!` = not in pairing mode, `Kein Ton`, ...).

"Connected" (icon and green) only counts when BlueZ says connected AND
PipeWire has the aids' output (`bluez.py`); BlueZ alone sometimes said
connected without sound. The Flatpak reads BlueZ because
`modules/nixos/streamcontroller.nix` grants it `org.bluez`.

Never the speakers, never the headset profile: see
`modules/nixos/audio.nix` (silent fallback output, no HFP/HSP).
The address is `HEARING_AIDS_ADDRESS` in `main.py` and `hearingAid` in
`modules/home/bluetooth.nix`.

## Settings menu (top right key)

The key with three sliders (main page, top right) opens the page
`Hoergeraete.json`, which sets the hearing aids through the Unitron
"Remote Plus" app on the phone, hidden (`remote.py`, host command
`unitron` from `modules/home/unitron.nix` / `scripts/unitron.py`):

    back     L -   L value  L +   mute L
    status   R -   R value  R +   mute R
    app      B <   balance  B >   mute both

- Values: L/R relative to the audiologist's setting (0), balance 0..10
  from surroundings (U) to media (M). A step shows at once and is
  confirmed by the app.
- Status key: tick = everything works. Otherwise it says what is missing
  and what to do: `Handy?` (not in Wi-Fi / Shizuku not started yet),
  `App?`, `HG?` (app does not see the hearing aids), `Kein Bild`,
  `Nicht gesetzt` (app did not react). Press it to check again.
- A failed press blinks that key red twice with the reason.
- `App` opens the app in a window on the PC, for everything else (bass,
  treble, programs), also when the checks fail.
- A sleeping phone is woken first (its screen lights up briefly): asleep,
  Android pauses the hidden app. `Handy schläft` = waking did not work.
- Back by itself after 2 minutes without a press.

All menu keys are the same action (`RemoteKey`); its `role` setting in
the page file says which key it is.

## Installation

Copied into `~/.var/app/com.core447.StreamController/data/plugins/` by
`modules/home/streamcontroller.nix`, like Discord Deafen.
