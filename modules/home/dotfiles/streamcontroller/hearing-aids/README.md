# Hearing Aids (StreamController)

One key that pulls the hearing aids over to this PC, e.g. when they are
still connected to the phone. Sits bottom left on the deck.

## What the key shows

- **Idle:** Bluetooth rune, white when the aids are connected, faint when
  not. Bottom label `Verbunden` / `Getrennt`, top label the battery if the
  aids report it. No colours, no blinking.
- **After a press:** a turning circle; the bottom label shows the step:
  `Suche…`, `Gefunden nah/mittel/weit` (signal strength), `Verbinde…`.
- **Worked:** green for a moment, then idle again.
- **Failed:** blinks red twice; the reason stays on the label for a few
  seconds (`Nicht gekoppelt`, `Abgelehnt`, `Zeitüberschr.`, `BT aus`,
  `Kein Bluetooth`, ...).

## How

`bluez.py` talks to BlueZ over the system D-Bus: switch the adapter on if
needed, scan up to 8 s until the aids are heard, then `Device1.Connect`.
Not hearing them is no failure (they are often busy with the phone);
connect is tried anyway.

The Flatpak may only use the system bus because
`modules/nixos/streamcontroller.nix` grants it `org.bluez`.

The address is `HEARING_AIDS_ADDRESS` in `main.py`. The aids must be paired
once (`bluetoothctl pair <address>`); the key only connects.

## Installation

Copied into `~/.var/app/com.core447.StreamController/data/plugins/` by
`modules/home/streamcontroller.nix`, like Discord Deafen.
