"""Exercise the GTK Bluetooth controls with a fake BlueZ bus. No real hardware."""
import importlib.util
from importlib.machinery import SourceFileLoader
import sys
from pathlib import Path
from unittest.mock import patch
import gi

gi.require_version("Gtk", "3.0")
from gi.repository import GLib, Gtk

source = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / "config/quick-settings/panel.py"
spec = importlib.util.spec_from_loader("panel", SourceFileLoader("panel", str(source)))
panel = importlib.util.module_from_spec(spec)
spec.loader.exec_module(panel)
A = "/org/bluez/hci0"
B = "/org/bluez/hci1"
D = A + "/dev_00_00_00_00_00_01"
E = A + "/dev_00_00_00_00_00_02"
F = B + "/dev_00_00_00_00_00_03"


class FakeBus:
    def __init__(self, objects):
        self.objects = objects
        self.calls = []
    def call(self, service, path, interface, method, params, _signature, _flags, _timeout, _cancel, callback, _data):
        assert service == panel.BLUEZ
        self.calls.append((path, interface, method))
        if method == "GetManagedObjects":
            # GLib.Variant.unpack recursively unwraps the dictionary.
            objects = {p: {i: {k: GLib.Variant("b" if isinstance(v, bool) else "o" if k == "Adapter" else "s", v)
                              for k, v in props.items()} for i, props in entry.items()} for p, entry in self.objects.items()}
            result = GLib.Variant("(a{oa{sa{sv}}})", (objects,))
        else:
            if method == "Set":
                _, k, v = params.unpack()
                self.objects[path][panel.ADAPTER][k] = v
            elif method in ("StartDiscovery", "StopDiscovery"):
                self.objects[path][panel.ADAPTER]["Discovering"] = method == "StartDiscovery"
            elif method in ("Connect", "Disconnect"):
                self.objects[path][panel.DEVICE]["Connected"] = method == "Connect"
            elif method == "Pair":
                self.objects[path][panel.DEVICE]["Paired"] = True
            result = GLib.Variant("()", ())
        callback(self, result, None)
    def call_finish(self, result):
        return result
    def call_sync(self, *_):
        return GLib.Variant("(s)", (":1.99",))
    def register_object(self, *_):
        return 7
    def unregister_object(self, value):
        assert value == 7


class Invocation:
    def return_value(self, value): self.result = value
    def return_dbus_error(self, name, message): self.error = name


def adapter(power=False):
    return {panel.ADAPTER: {"Powered": power, "Discovering": False, "Alias": "Test adapter"}}


def device(adapter, paired=False, connected=False):
    return {panel.DEVICE: {"Adapter": adapter, "Alias": "Test device", "Paired": paired,
                           "Connected": connected, "Blocked": False}}


def methods(bus):
    return [entry[2] for entry in bus.calls]


assert Gtk.init_check()[0], "Run test with an isolated Xvfb display"
parent = Gtk.Window()
with patch.object(panel.Gio, "bus_get_sync", return_value=FakeBus({})):
    dialog = panel.Bluetooth(parent)
    assert dialog.status.get_text() == "No Bluetooth adapter"
    assert not dialog.power.get_sensitive() and not dialog.scan.get_sensitive()
    assert methods(dialog.bus) == ["GetManagedObjects"]
    dialog.destroy()

bus = FakeBus({A: adapter(), B: adapter(True), D: device(A, True), E: device(A), F: device(B, True, True)})
with patch.object(panel.Gio, "bus_get_sync", return_value=bus):
    dialog = panel.Bluetooth(parent)
    assert methods(bus) == ["GetManagedObjects"]
    assert dialog.status.get_text() == "Off"
    assert dialog.power.get_sensitive() and not dialog.scan.get_sensitive()
    assert len(panel.bluetooth_inventory(dialog.objects, A)[1]) == 2
    dialog.toggle()
    assert bus.objects[A][panel.ADAPTER]["Powered"]
    assert dialog.status.get_text() == "On"
    dialog.toggle_scan()
    assert bus.objects[A][panel.ADAPTER]["Discovering"]
    assert dialog.scan.get_label() == "Stop scan"
    dialog.toggle_scan()
    assert not bus.objects[A][panel.ADAPTER]["Discovering"]
    dialog.device_action(D, "Connect")
    assert bus.objects[D][panel.DEVICE]["Connected"]
    dialog.device_action(D, "Disconnect")
    assert not bus.objects[D][panel.DEVICE]["Connected"]
    dialog.ask = lambda *_args, **_kwargs: None
    dialog.device_action(E, "Pair")
    assert "Pair" not in methods(bus)
    dialog.ask = lambda *_args, **_kwargs: True
    dialog.device_action(E, "Pair")
    assert bus.objects[E][panel.DEVICE]["Paired"]
    assert methods(bus).count("RegisterAgent") == methods(bus).count("Pair") == methods(bus).count("UnregisterAgent") == 1
    dialog.bluez_owner = ":1.99"
    dialog.pairing = E
    invocation = Invocation()
    dialog.agent(None, ":1.0", None, None, "RequestConfirmation",
                 GLib.Variant("(ou)", (E, 123456)), invocation)
    assert invocation.error.endswith(".Rejected")
    invocation = Invocation()
    dialog.agent(None, ":1.99", None, None, "RequestConfirmation",
                 GLib.Variant("(ou)", (D, 123456)), invocation)
    assert invocation.error.endswith(".Rejected")
    invocation = Invocation()
    dialog.agent(None, ":1.99", None, None, "RequestConfirmation",
                 GLib.Variant("(ou)", (E, 123456)), invocation)
    assert invocation.result.unpack() == ()
    dialog.pairing = None
    dialog.toggle_scan()
    dialog.destroy()
    assert not bus.objects[A][panel.ADAPTER]["Discovering"]
    assert methods(bus).count("StartDiscovery") == methods(bus).count("StopDiscovery") == 2
parent.destroy()
print("Bluetooth mock: missing adapter, explicit power, 2-adapter isolation, scan lifecycle, connect/disconnect, pair consent and agent sender checks passed")
