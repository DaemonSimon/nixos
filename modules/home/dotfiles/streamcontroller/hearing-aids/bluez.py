"""Reads the hearing aids' state: BlueZ (system D-Bus) + PipeWire.

StreamController runs as a Flatpak; it can only reach BlueZ because
`modules/nixos/streamcontroller.nix` grants it `org.bluez` on the system bus.
BlueZ alone is not enough: it can say "Connected" while no audio profile is
up (no sound). So "connected" here means BlueZ connected AND PipeWire has
the aids' output (pulsectl, ships with the app). Connecting itself is done
by the host script, see host.py. Calls block; run them in a worker thread.
"""

import os
import threading

import dbus
import pulsectl


def connect(client: str):
    """PulseAudio connection that survives audio restarts (same as
    microphone/audio.py): the Flatpak's /run/flatpak/pulse/native mount
    keeps pointing at the old socket after pipewire-pulse restarts, the
    shared runtime directory has the live one."""
    path = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/run/user/1000"), "pulse", "native")
    if os.path.exists(path):
        try:
            return pulsectl.Pulse(client, server=f"unix:{path}")
        except pulsectl.PulseError:
            pass
    return pulsectl.Pulse(client)

BLUEZ = "org.bluez"
ADAPTER_IFACE = "org.bluez.Adapter1"
DEVICE_IFACE = "org.bluez.Device1"
BATTERY_IFACE = "org.bluez.Battery1"
PROPS_IFACE = "org.freedesktop.DBus.Properties"
OM_IFACE = "org.freedesktop.DBus.ObjectManager"


class BluezError(RuntimeError):
    """A step failed. The message is short: it goes on the key label."""


class Bluez:
    def __init__(self):
        self._bus = None
        self._lock = threading.Lock()

    # -- plumbing ----------------------------------------------------------

    def _get_bus(self):
        if self._bus is None:
            try:
                self._bus = dbus.SystemBus()
            except dbus.DBusException as error:
                raise BluezError("Kein D-Bus") from error
        return self._bus

    def _objects(self) -> dict:
        manager = dbus.Interface(self._get_bus().get_object(BLUEZ, "/"), OM_IFACE)
        try:
            return manager.GetManagedObjects()
        except dbus.DBusException as error:
            self._bus = None  # reconnect next time (e.g. bluetoothd restarted)
            raise BluezError("Kein Bluetooth") from error

    def _props(self, path: str):
        return dbus.Interface(self._get_bus().get_object(BLUEZ, path), PROPS_IFACE)

    def _find(self, address: str):
        """Return (device_path, adapter_path, device_props) or raise."""
        address = address.upper()
        for path, ifaces in self._objects().items():
            dev = ifaces.get(DEVICE_IFACE)
            if dev and str(dev.get("Address", "")).upper() == address:
                return str(path), str(dev.get("Adapter")), ifaces
        raise BluezError("Nicht gekoppelt")

    # -- read --------------------------------------------------------------

    def status(self, address: str) -> dict:
        """{'connected': bool, 'battery': int|None, 'rssi': int|None}."""
        with self._lock:
            return self._read(address)

    def _read(self, address: str) -> dict:
        _, _, ifaces = self._find(address)
        dev = ifaces[DEVICE_IFACE]
        battery = ifaces.get(BATTERY_IFACE, {}).get("Percentage")
        rssi = dev.get("RSSI")
        return {
            "connected": bool(dev.get("Connected", False)) and _has_sink(address),
            "battery": int(battery) if battery is not None else None,
            "rssi": int(rssi) if rssi is not None else None,
        }



def _has_sink(address: str) -> bool:
    """True when PipeWire has an output for this device (= real sound)."""
    prefix = "bluez_output." + address.replace(":", "_").upper()
    try:
        with connect("streamdeck-hearing-aids") as pulse:
            return any(s.name.upper().startswith(prefix) for s in pulse.sink_list())
    except Exception:
        return False
