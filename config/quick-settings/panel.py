"""On-demand controls for the Boring desktop."""
import re
import shutil
import subprocess as sp
from pathlib import Path

import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk, Pango

SINK = "@DEFAULT_AUDIO_SINK@"
DND = "do-not-disturb"
STYLE = b"""
* { font-family: "@{fontFamily}"; font-size: @{fontPixels}px; color: #@{base05}; }
window, viewport, list { background: #@{base00}; }
#title { color: #@{base07}; font-weight: bold; }
#heading { color: #@{base0A}; }
#value { color: #@{base0C}; }
#hint { color: #@{base03}; }
#error { color: #@{base08}; }
separator { background: #@{base02}; min-height: 1px; }
button, entry { background: #@{base00}; border: 1px solid #@{base02};
                border-radius: 10px; padding: 4px 14px; box-shadow: none; }
button:hover, row:hover, row:selected { background: #@{base02}; }
button:focus, entry:focus { border-color: #@{base0A}; }
row { padding: 7px; border-radius: 8px; }
scale trough, scale highlight { border: none; box-shadow: none; min-height: 6px; border-radius: 6px; }
scale trough { background: #@{base02}; }
scale highlight { background: #@{base0C}; }
scale slider { background: #@{base07}; box-shadow: none; }
scale:focus slider { background: #@{base0A}; }
scale:disabled slider { background: #@{base03}; }
label:disabled, #value:disabled { color: #@{base03}; }
"""


def read(path):
    try:
        return Path(path).read_text().strip()
    except OSError:
        return ""


def command(*args):
    try:
        return sp.run(args, stdout=sp.PIPE, stderr=sp.DEVNULL, timeout=2, check=True).stdout
    except (OSError, sp.SubprocessError):
        return None


def label(text="", name=""):
    widget = Gtk.Label(label=text, xalign=0)
    widget.set_name(name)
    return widget


def button(text, action):
    widget = Gtk.Button(label=text)
    widget.connect("clicked", lambda _: action())
    return widget


def line(title, *controls):
    row = Gtk.Box(spacing=14)
    row.pack_start(label(title), True, True, 0)
    for widget in controls:
        row.add(widget)
    return row


def batteries():
    readings = []
    for supply in sorted(Path("/sys/class/power_supply").glob("*")):
        if read(supply / "type") != "Battery" or read(supply / "present") == "0":
            continue
        capacity = read(supply / "capacity")
        level = capacity + "%" if capacity else read(supply / "capacity_level")
        status = read(supply / "status")
        kind = "Device" if read(supply / "scope") == "Device" else "System"
        readings.append(" · ".join(dict.fromkeys(filter(None, [kind, level, status]))))
    return "\n".join(readings) or "No battery"


class Level(Gtk.Box):
    def __init__(self, title, args, minimum=0):
        super().__init__(spacing=14)
        self.args = args
        self.timer = 0
        self.add(label(title))
        self.scale = Gtk.Scale.new_with_range(Gtk.Orientation.HORIZONTAL, minimum, 100, 1)
        self.scale.set_draw_value(False)
        self.pack_start(self.scale, True, True, 0)
        self.value = label("", "value")
        self.value.set_width_chars(4)
        self.handler = self.scale.connect("value-changed", self.changed)
        self.add(self.value)

    def update(self, value):
        if not self.timer:
            with self.scale.handler_block(self.handler):
                self.scale.set_value(value)
            self.value.set_text(f"{value}%")

    def changed(self, scale):
        self.value.set_text(f"{round(scale.get_value())}%")
        if self.timer:
            GLib.source_remove(self.timer)
        self.timer = GLib.timeout_add(80, self.apply)

    def apply(self):
        self.timer = 0
        if command(*self.args, self.value.get_text()) is None:
            self.value.set_text("Error")
        return False


BLUEZ = "org.bluez"
ADAPTER = BLUEZ + ".Adapter1"
DEVICE = BLUEZ + ".Device1"
PROPERTIES = "org.freedesktop.DBus.Properties"
AGENT_MANAGER = BLUEZ + ".AgentManager1"
AGENT_PATH = "/org/boring/QuickSettings/Agent"
AGENT_XML = """<node><interface name="org.bluez.Agent1">
<method name="Release"/>
<method name="Cancel"/>
<method name="RequestPinCode"><arg type="o" direction="in"/><arg type="s" direction="out"/></method>
<method name="DisplayPinCode"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
<method name="RequestPasskey"><arg type="o" direction="in"/><arg type="u" direction="out"/></method>
<method name="DisplayPasskey"><arg type="o" direction="in"/><arg type="u" direction="in"/><arg type="q" direction="in"/></method>
<method name="RequestConfirmation"><arg type="o" direction="in"/><arg type="u" direction="in"/></method>
<method name="RequestAuthorization"><arg type="o" direction="in"/></method>
<method name="AuthorizeService"><arg type="o" direction="in"/><arg type="s" direction="in"/></method>
</interface></node>"""


def bluetooth_inventory(objects, adapter=None):
    adapters = {path: props[ADAPTER] for path, props in objects.items() if ADAPTER in props}
    devices = [(path, props[DEVICE]) for path, props in objects.items()
               if DEVICE in props and props[DEVICE].get("Adapter") == adapter]
    devices.sort(key=lambda item: (not item[1].get("Connected", False),
                                   not item[1].get("Paired", False),
                                   str(item[1].get("Alias", "")).casefold(), item[0]))
    return adapters, devices


class Bluetooth(Gtk.Dialog):
    """Manage BlueZ directly over its standard system D-Bus interfaces."""
    def __init__(self, parent):
        super().__init__(title="Bluetooth", transient_for=parent, modal=True)
        self.set_default_size(640, 560)
        self.add_button("Close", Gtk.ResponseType.CLOSE)
        self.connect("response", lambda *_: self.destroy())
        self.connect("destroy", self.cleanup)
        self.closed = False
        self.reading = False
        self.pending = False
        self.scans = {}
        self.scan_starting = set()
        self.adapter = None
        self.objects = {}
        self.displayed = None
        self.agent_id = None
        self.bluez_owner = None
        self.agent_registered = False
        self.pairing = None
        self.prompt = None
        self.bus = None
        body = self.get_content_area()
        body.set_spacing(14)
        body.set_border_width(20)
        self.status = label("Loading Bluetooth…", "value")
        body.add(self.status)
        self.error = label("", "error")
        self.error.set_line_wrap(True)
        self.error.set_no_show_all(True)
        body.add(self.error)
        self.controllers = Gtk.ComboBoxText()
        self.controllers.connect("changed", self.select)
        body.add(self.controllers)
        self.power = button("Turn on", self.toggle)
        self.scan = button("Scan", self.toggle_scan)
        body.add(line("Adapter", self.power, self.scan))
        self.items = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scroll.add(self.items)
        body.pack_start(scroll, True, True, 0)
        self.power.set_sensitive(False)
        self.scan.set_sensitive(False)
        self.show_all()
        try:
            self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)
        except GLib.Error:
            self.status.set_text("Bluetooth unavailable")
        if self.bus:
            self.refresh()
        self.timer = GLib.timeout_add_seconds(2, self.refresh)

    def fail(self, text):
        if not self.closed:
            self.error.set_text(text)
            self.error.show()

    def call(self, path, interface, method, parameters=None, callback=None, timeout=5000):
        if not self.bus:
            if callback:
                callback(None)
            return
        def done(bus, result, *_):
            try:
                value = bus.call_finish(result)
            except GLib.Error:
                value = None
            if callback:
                callback(value)
        self.bus.call(BLUEZ, path, interface, method, parameters, None,
                      Gio.DBusCallFlags.NO_AUTO_START, timeout, None, done, None)

    def refresh(self):
        if self.closed:
            return False
        if self.bus and not self.reading:
            self.reading = True
            self.call("/", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects",
                      callback=self.updated, timeout=2000)
        return True

    def updated(self, value):
        self.reading = False
        if self.closed:
            return
        if value is None:
            self.objects = {}
            self.status.set_text("Bluetooth unavailable")
        else:
            self.objects, = value.unpack()
        adapters, _ = bluetooth_inventory(self.objects)
        selected = self.controllers.get_active_id()
        ids = tuple(adapters)
        if ids != getattr(self, "controller_ids", None):
            self.controller_ids = ids
            self.controllers.remove_all()
            for path, info in adapters.items():
                self.controllers.append(path, info.get("Alias") or path.rsplit("/", 1)[-1])
            if selected in adapters:
                self.controllers.set_active_id(selected)
            elif adapters:
                self.controllers.set_active(0)
        self.adapter = self.controllers.get_active_id()
        self.redraw(value is not None)

    def select(self, combo):
        self.adapter = combo.get_active_id()
        self.redraw()

    def redraw(self, available=True):
        adapters, devices = bluetooth_inventory(self.objects, self.adapter)
        info = adapters.get(self.adapter)
        powered = bool(info and info.get("Powered"))
        scanning = bool(info and info.get("Discovering"))
        own_scan = self.adapter in self.scans or self.adapter in self.scan_starting
        if not info:
            self.status.set_text("No Bluetooth adapter" if available else "Bluetooth unavailable")
        else:
            self.status.set_text("On · scanning" if powered and scanning else "On" if powered else "Off")
        self.power.set_label("Turn off" if powered else "Turn on")
        self.power.set_sensitive(info is not None and not self.pending)
        self.scan.set_label("Stop scan" if own_scan else "Scan")
        self.scan.set_sensitive(powered and not self.pending and self.adapter not in self.scan_starting)
        self.controllers.set_sensitive(bool(adapters) and not self.pending)
        # Avoid replacing focused buttons while no values have changed.
        rows = tuple((path, d.get("Alias") or d.get("Name") or d.get("Address", "Unknown device"),
                      bool(d.get("Paired")), bool(d.get("Connected")), bool(d.get("Blocked")))
                     for path, d in devices)
        key = (self.adapter, powered, self.pending, rows)
        if key == self.displayed:
            return
        self.displayed = key
        for child in self.items.get_children():
            self.items.remove(child)
        if not rows:
            self.items.add(label("No known devices. Select Scan to discover nearby devices." if powered else "Turn on Bluetooth to manage devices.", "hint"))
        for path, name, paired, connected, blocked in rows:
            action = "Disconnect" if connected else "Connect" if paired else "Pair"
            control = button(action, lambda p=path, a=action: self.device_action(p, a))
            control.set_sensitive(powered and not self.pending and not blocked)
            state = "Connected" if connected else "Paired" if paired else "Available"
            text = label(name)
            text.set_ellipsize(Pango.EllipsizeMode.END)
            row = Gtk.Box(spacing=12)
            row.pack_start(text, True, True, 0)
            row.add(label("Blocked" if blocked else state, "hint"))
            row.add(control)
            self.items.add(row)
        self.items.show_all()

    def change(self, path, interface, method, params=None, timeout=60000):
        self.pending = True
        self.error.hide()
        self.redraw()
        def done(result):
            self.pending = False
            if result is None:
                self.fail(method + " failed. Check adapter, device and permissions.")
            self.refresh()
            if not self.closed:
                self.redraw()
        self.call(path, interface, method, params, done, timeout)

    def toggle(self):
        path = self.adapter
        info = self.objects.get(path, {}).get(ADAPTER)
        if info is None:
            return
        powered = bool(info.get("Powered"))
        if powered and path in self.scans:
            self.stop_scan(path)
        self.change(path, PROPERTIES, "Set",
                    GLib.Variant("(ssv)", (ADAPTER, "Powered", GLib.Variant("b", not powered))))

    def toggle_scan(self):
        path = self.adapter
        if path in self.scans:
            self.stop_scan(path)
            return
        if not path or path in self.scan_starting:
            return
        self.scan_starting.add(path)
        self.error.hide()
        self.redraw()
        def started(result):
            self.scan_starting.discard(path)
            if result is None:
                self.fail("Could not start discovery")
            elif self.closed:
                self.call(path, ADAPTER, "StopDiscovery")
            else:
                self.scans[path] = GLib.timeout_add_seconds(20, lambda: self.stop_scan(path, expired=True))
            if not self.closed:
                self.refresh()
                self.redraw()
        self.call(path, ADAPTER, "StartDiscovery", callback=started)

    def stop_scan(self, path, expired=False):
        timer = self.scans.pop(path, None)
        if timer is None:
            return False
        if not expired:
            GLib.source_remove(timer)
        self.call(path, ADAPTER, "StopDiscovery",
                  callback=lambda result: self.fail("Could not stop discovery") if result is None else None)
        if not self.closed:
            self.refresh()
            self.redraw()
        return False

    def ask(self, message, entry=False):
        if self.closed:
            return None
        dialog = Gtk.Dialog(title="Bluetooth pairing", transient_for=self, modal=True)
        dialog.add_buttons("Cancel", Gtk.ResponseType.CANCEL, "Confirm", Gtk.ResponseType.OK)
        area = dialog.get_content_area()
        area.set_border_width(18)
        area.set_spacing(12)
        question = label(message)
        question.set_line_wrap(True)
        area.add(question)
        field = Gtk.Entry() if entry else None
        if field:
            area.add(field)
            field.connect("activate", lambda *_: dialog.response(Gtk.ResponseType.OK))
        self.prompt = dialog
        dialog.show_all()
        result = dialog.run()
        answer = field.get_text() if field else True
        self.prompt = None
        dialog.destroy()
        return answer if result == Gtk.ResponseType.OK else None

    def agent(self, _bus, sender, _path, _interface, method, params, invocation):
        # This agent is registered only by an explicit Pair action. Never accept
        # requests from another device or unsolicited service authorization.
        if sender != self.bluez_owner:
            invocation.return_dbus_error(BLUEZ + ".Error.Rejected", "Unexpected pairing sender")
            return
        args = params.unpack()
        if method in ("Cancel", "Release"):
            if self.prompt:
                self.prompt.response(Gtk.ResponseType.CANCEL)
            invocation.return_value(None)
            return
        if self.closed or not self.pairing or not args or args[0] != self.pairing:
            invocation.return_dbus_error(BLUEZ + ".Error.Rejected", "Unexpected pairing request")
            return
        answer = None
        reply = None
        if method == "RequestPinCode":
            answer = self.ask("Enter the PIN displayed by the Bluetooth device.", entry=True)
            if answer and 1 <= len(answer) <= 16:
                reply = GLib.Variant("(s)", (answer,))
        elif method == "RequestPasskey":
            answer = self.ask("Enter the device's numeric passkey (0–999999).", entry=True)
            if answer and re.fullmatch(r"[0-9]{1,6}", answer):
                reply = GLib.Variant("(u)", (int(answer),))
        elif method == "RequestConfirmation":
            if self.ask(f"Does the device display the same passkey? {args[1]:06d}"):
                reply = GLib.Variant("()", ())
        elif method in ("RequestAuthorization", "AuthorizeService"):
            if self.ask("Allow this device to complete pairing?"):
                reply = GLib.Variant("()", ())
        elif method in ("DisplayPinCode", "DisplayPasskey"):
            code = str(args[1]) if method == "DisplayPinCode" else f"{args[1]:06d}"
            self.fail(f"Enter {code} on the Bluetooth device.")
            reply = GLib.Variant("()", ())
        if reply is None:
            invocation.return_dbus_error(BLUEZ + ".Error.Rejected", "Pairing declined")
        else:
            invocation.return_value(reply)

    def device_action(self, path, action):
        if not self.bus or self.pending:
            return
        if action != "Pair":
            self.change(path, DEVICE, action)
            return
        name = self.objects.get(path, {}).get(DEVICE, {}).get("Alias", "device")
        if not self.ask(f"Pair with {name}?"):
            return
        self.pending = True
        self.pairing = path
        self.error.hide()
        self.redraw()
        try:
            owner = self.bus.call_sync("org.freedesktop.DBus", "/org/freedesktop/DBus",
                                       "org.freedesktop.DBus", "GetNameOwner",
                                       GLib.Variant("(s)", (BLUEZ,)), GLib.VariantType("(s)"),
                                       Gio.DBusCallFlags.NO_AUTO_START, 1500, None)
            self.bluez_owner, = owner.unpack()
            xml = Gio.DBusNodeInfo.new_for_xml(AGENT_XML)
            self.agent_id = self.bus.register_object(AGENT_PATH, xml.interfaces[0], self.agent, None, None)
        except (GLib.Error, TypeError):
            self.finish_pair(None)
            return
        def registered(result):
            if result is None:
                self.finish_pair(None)
                return
            self.agent_registered = True
            if self.closed:
                self.finish_pair(None)
                return
            self.call(path, DEVICE, "Pair", callback=self.finish_pair, timeout=90000)
        self.call("/org/bluez", AGENT_MANAGER, "RegisterAgent",
                  GLib.Variant("(os)", (AGENT_PATH, "KeyboardDisplay")), registered)

    def finish_pair(self, result):
        self.pairing = None
        self.bluez_owner = None
        self.pending = False
        if self.agent_registered:
            self.call("/org/bluez", AGENT_MANAGER, "UnregisterAgent", GLib.Variant("(o)", (AGENT_PATH,)))
            self.agent_registered = False
        if self.agent_id:
            self.bus.unregister_object(self.agent_id)
            self.agent_id = None
        if not self.closed:
            self.error.hide()
            if result is None:
                self.fail("Pairing failed or was cancelled. Try bluetoothctl if the device requires another pairing method.")
            self.refresh()
            self.redraw()

    def cleanup(self, *_):
        self.closed = True
        if getattr(self, "timer", 0):
            GLib.source_remove(self.timer)
        for path in list(self.scans):
            self.stop_scan(path)
        if self.pairing and self.agent_registered:
            self.call(self.pairing, DEVICE, "CancelPairing")


class Panel(Gtk.ApplicationWindow):
    def __init__(self, app):
        super().__init__(application=app, title="Quick Settings")
        self.set_default_size(720, 760)
        self.connect("key-press-event", self.key)
        self.body = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16, margin=28)
        scroll = Gtk.ScrolledWindow()
        scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        scroll.add(self.body)
        self.add(scroll)
        self.home()
        GLib.timeout_add_seconds(4, self.refresh)

    def key(self, _, event):
        focus = self.get_focus()
        if isinstance(focus, Gtk.Button) and event.keyval in (Gdk.KEY_Return, Gdk.KEY_KP_Enter, Gdk.KEY_space):
            focus.clicked()
            return True
        if event.keyval == Gdk.KEY_Escape:
            self.close()
            return True
        return False

    def home(self):
        header = Gtk.Box()
        header.pack_start(label("Quick Settings", "title"), True, True, 0)
        header.add(button("Close", self.close))
        self.body.add(header)
        self.error = label("", "error")
        self.error.set_no_show_all(True)
        self.body.add(self.error)

        add = self.body.add
        self.section("Controls")
        self.volume = Level("Volume", ["wpctl", "set-volume", "-l", "1.0", SINK])
        self.mute = button("Mute", lambda: self.run("wpctl", "set-mute", SINK, "toggle"))
        self.volume.add(self.mute)
        add(self.volume)
        self.light = next((p for p in sorted(Path("/sys/class/backlight").glob("*"))
                           if int(read(p / "max_brightness") or 0) > 0), None)
        args = ["brightnessctl", "-d", self.light.name, "set"] if self.light else None
        self.brightness = Level("Brightness", args, 1)
        add(self.brightness)
        self.power = label("", "value")
        add(line("Battery", self.power))
        self.section("Desktop")
        self.dnd = button("", lambda: self.run("makoctl", "mode", "-t", DND))
        add(line("Notifications", self.dnd, button("Dismiss all", lambda: self.run("makoctl", "dismiss", "-a"))))
        add(line("Clipboard", button("History", lambda: self.launch("boring-clipboard"))))
        self.section("System")
        self.disk = label("", "value")
        add(line("Storage", self.disk, button("Files", lambda: self.launch("nautilus", "--new-window", str(Path.home())))))
        add(line("Network", button("Manage", lambda: self.launch("footclient", "--", "nmtui"))))
        add(line("Bluetooth", button("Manage", lambda: Bluetooth(self))))
        add(line("Processes", button("Monitor", lambda: self.launch("footclient", "--", "btop"))))
        self.refresh()
        self.show_all()
        self.volume.scale.grab_focus()

    def fail(self, message):
        self.error.set_text(message)
        self.error.show()

    def run(self, *args):
        if command(*args) is None:
            self.fail(f"{args[0]} failed")
        self.refresh()

    def launch(self, *args):
        try:
            sp.Popen(args)
            self.close()
        except OSError:
            self.fail(f"Could not start {args[0]}")

    def section(self, title):
        row = Gtk.Box(spacing=16)
        row.add(label(title, "heading"))
        row.pack_start(Gtk.Separator(valign=Gtk.Align.CENTER), True, True, 0)
        self.body.add(row)

    def refresh(self):
        audio = command("wpctl", "get-volume", SINK) or b""
        match = re.search(rb"Volume: ([0-9.]+)", audio)
        self.volume.set_sensitive(bool(match))
        if match:
            self.volume.update(round(float(match[1]) * 100))
            self.mute.set_label("Unmute" if b"MUTED" in audio else "Mute")
        else:
            self.volume.value.set_text("N/A")
        maximum = int(read(self.light / "max_brightness") or 0) if self.light else 0
        self.brightness.set_sensitive(maximum > 0)
        if maximum:
            self.brightness.update(round(100 * int(read(self.light / "brightness") or 0) / maximum))
        else:
            self.brightness.value.set_text("Unavailable")
        self.power.set_text(batteries())
        modes = command("makoctl", "mode")
        self.dnd.set_sensitive(modes is not None)
        self.dnd.set_label("DND on" if DND.encode() in (modes or b"").split() else "DND off")
        disk = shutil.disk_usage("/persist")
        self.disk.set_text(f"{disk.free / 2**30:.0f} / {disk.total / 2**30:.0f} GiB free")
        return True


def activate(app):
    provider = Gtk.CssProvider()
    provider.load_from_data(STYLE)
    Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
    (app.get_active_window() or Panel(app)).present()


if __name__ == "__main__":
    GLib.set_prgname("boring-quick-settings")
    app = Gtk.Application(application_id="org.boring.QuickSettings", flags=Gio.ApplicationFlags.FLAGS_NONE)
    app.connect("activate", activate)
    app.run()
