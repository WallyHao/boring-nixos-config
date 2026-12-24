"""On-demand controls for the Boring desktop."""
import re
import shutil
import socket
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


def command(*args, data=None, capture=True):
    try:
        return sp.run(args, input=data, stdout=sp.PIPE if capture else sp.DEVNULL,
                      stderr=sp.DEVNULL, timeout=2, check=True).stdout or b""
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
        if isinstance(focus, Gtk.SearchEntry) and event.keyval in (Gdk.KEY_Return, Gdk.KEY_KP_Enter):
            focus.emit("activate")
            return True
        if isinstance(focus, Gtk.Button) and event.keyval in (Gdk.KEY_Return, Gdk.KEY_KP_Enter, Gdk.KEY_space):
            focus.clicked()
            return True
        if event.keyval == Gdk.KEY_Escape:
            self.home() if self.history else self.close()
            return True
        return False

    def page(self, history):
        self.history = history
        for child in self.body.get_children():
            child.destroy()
        header = Gtk.Box()
        header.pack_start(label("Clipboard" if history else "Quick Settings", "title"), True, True, 0)
        header.add(button("Back" if history else "Close", self.home if history else self.close))
        self.body.add(header)
        self.error = label("", "error")
        self.error.set_no_show_all(True)
        self.body.add(self.error)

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

    def home(self):
        self.page(False)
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
        add(line("Clipboard", button("History", self.clipboard)))
        self.section("System")
        self.disk = label("", "value")
        add(line("Storage", self.disk, button("Files", lambda: self.launch("nautilus", "--new-window", str(Path.home())))))
        self.memory = label("", "value")
        self.uptime = label("", "hint")
        add(line("Memory", self.memory))
        add(line(socket.gethostname(), self.uptime, button("Monitor", lambda: self.launch("foot", "-T", "System", "btop"))))
        self.refresh()
        self.show_all()
        self.volume.scale.grab_focus()

    def refresh(self):
        if self.history:
            return True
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
        mem = dict(re.findall(r"^(MemTotal|MemAvailable):\s+(\d+)", read("/proc/meminfo"), re.M))
        total, free = int(mem["MemTotal"]), int(mem["MemAvailable"])
        self.memory.set_text(f"{(total-free)/2**20:.1f} / {total/2**20:.1f} GiB used")
        minutes = int(float(read("/proc/uptime").split()[0])) // 60
        self.uptime.set_text(f"Up {minutes//60}h {minutes%60}m")
        return True

    def clipboard(self):
        self.page(True)
        search = Gtk.SearchEntry(placeholder_text="Search recent items")
        self.body.add(search)
        items = Gtk.ListBox()
        self.body.add(items)
        rows = command("cliphist", "list")
        if rows is None:
            self.fail("Could not read clipboard history")
        for raw in (rows or b"").split(b"\n"):
            key, sep, preview = raw.partition(b"\t")
            if not sep or not key.isdigit():
                continue
            row = Gtk.ListBoxRow()
            row.raw = raw
            title = label(preview.decode(errors="replace"))
            title.set_ellipsize(Pango.EllipsizeMode.END)
            row.add(title)
            items.add(row)
        items.set_placeholder(label("No items", "hint"))
        items.set_filter_func(lambda row: search.get_text().casefold() in row.get_child().get_text().casefold())
        search.connect("changed", lambda _: items.invalidate_filter())
        items.connect("row-activated", lambda _, row: self.copy(row))
        search.connect("activate", lambda _: self.copy(next((r for r in items if r.get_child_visible()), None)))
        self.show_all()
        search.grab_focus()

    def copy(self, row):
        if row is None:
            return
        data = command("cliphist", "decode", data=row.raw)
        if data is None or command("wl-copy", data=data, capture=False) is None:
            self.fail("Could not copy this item")
        else:
            self.close()


def activate(app):
    provider = Gtk.CssProvider()
    provider.load_from_data(STYLE)
    Gtk.StyleContext.add_provider_for_screen(Gdk.Screen.get_default(), provider, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
    (app.get_active_window() or Panel(app)).present()


GLib.set_prgname("boring-quick-settings")
app = Gtk.Application(application_id="org.boring.QuickSettings", flags=Gio.ApplicationFlags.FLAGS_NONE)
app.connect("activate", activate)
app.run()
