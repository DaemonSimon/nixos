"""Tiny BlueZ client over the system D-Bus (dbus-python ships with the app).

StreamController runs as a Flatpak; it can only reach BlueZ because
`modules/nixos/streamcontroller.nix` grants it `org.bluez` on the system bus.
All calls are blocking, so callers run them in a worker thread.
"""

import threading
import time

import dbus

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
            "connected": bool(dev.get("Connected", False)),
            "battery": int(battery) if battery is not None else None,
            "rssi": int(rssi) if rssi is not None else None,
        }

    # -- connect -----------------------------------------------------------

    def connect(self, address: str, progress, search_seconds: float = 8.0,
                connect_timeout: float = 30.0) -> dict:
        """Bring the device over to this PC. `progress(text)` reports each step.

        Steps: switch the adapter on, search until the device is heard (or
        `search_seconds` pass), then Device1.Connect. Returns status() after.
        """
        with self._lock:
            device_path, adapter_path, ifaces = self._find(address)
            if ifaces[DEVICE_IFACE].get("Connected"):
                progress("Schon da")
                return self._read(address)

            adapter_props = self._props(adapter_path)
            if not adapter_props.Get(ADAPTER_IFACE, "Powered"):
                progress("BT an…")
                try:
                    adapter_props.Set(ADAPTER_IFACE, "Powered", dbus.Boolean(True))
                except dbus.DBusException as error:
                    raise BluezError("BT aus") from error
                time.sleep(1.0)

            self._search(adapter_path, device_path, progress, search_seconds)

            progress("Verbinde…")
            device = dbus.Interface(self._get_bus().get_object(BLUEZ, device_path), DEVICE_IFACE)
            try:
                device.Connect(timeout=connect_timeout)
            except dbus.DBusException as error:
                name = error.get_dbus_name() or ""
                if name.endswith("InProgress") or name.endswith("AlreadyConnected"):
                    pass  # someone else is connecting; check the result below
                elif "Timeout" in name or "NoReply" in name:
                    raise BluezError("Zeitüberschr.") from error
                else:
                    raise BluezError("Abgelehnt") from error

            # Connect() can return before all profiles are up; give it a moment.
            deadline = time.monotonic() + 5.0
            while time.monotonic() < deadline:
                if self._props(device_path).Get(DEVICE_IFACE, "Connected"):
                    return self._read(address)
                time.sleep(0.3)
            raise BluezError("Nicht verb.")

    def _search(self, adapter_path, device_path, progress, seconds):
        """Scan until the device shows a signal (RSSI) or time runs out.

        The hearing aids are usually busy with the phone, so not hearing them
        here is no failure: Connect() is tried either way.
        """
        progress("Suche…")
        adapter = dbus.Interface(self._get_bus().get_object(BLUEZ, adapter_path), ADAPTER_IFACE)
        started = False
        try:
            adapter.StartDiscovery()
            started = True
        except dbus.DBusException:
            pass  # already discovering (another app) - fine
        try:
            deadline = time.monotonic() + seconds
            while time.monotonic() < deadline:
                try:
                    rssi = self._props(device_path).Get(DEVICE_IFACE, "RSSI")
                except dbus.DBusException:
                    rssi = None
                if rssi is not None:
                    progress(f"Gefunden {_signal_word(int(rssi))}")
                    time.sleep(0.6)  # long enough to read the label
                    return
                time.sleep(0.4)
            progress("Nicht gehört")
            time.sleep(0.6)
        finally:
            if started:
                try:
                    adapter.StopDiscovery()
                except dbus.DBusException:
                    pass


def _signal_word(rssi: int) -> str:
    """RSSI (dBm) as a rough distance word for the label."""
    if rssi >= -60:
        return "nah"
    if rssi >= -75:
        return "mittel"
    return "weit"
