"""Searchable keyboard reference for Niri. All key sequences are display text."""
import gi

gi.require_version("Gtk", "3.0")
gi.require_version("Gdk", "3.0")
from gi.repository import Gdk, Gio, GLib, Gtk

GROUPS = {
    "Applications": [
        ("Terminal", "@{label.terminal}"),
        ("Launcher", "@{label.launcher}"),
        ("Clipboard history", "@{label.clipboard}"),
        ("Quick settings", "@{label.quickSettings}"),
        ("Unlock secrets", "@{label.unlock}"), # @personal
        ("Files", "@{label.files}"),
        ("Chromium", "@{label.browser}"),
        ("MetaCubeXD", "@{label.dashboard}"), # @personal
        ("Keyboard shortcuts", "@{label.shortcuts}"),
    ],
    "Windows": [
        ("Overview", "@{label.overview}"),
        ("Close window", "@{label.close}"),
        ("Focus", "Win ←↓↑→", "Win HJKL"),
        ("Move", "Win Shift ←↓↑→", "Win Shift HJKL"),
        ("Focus first or last column", "Win Home/End"),
        ("Move to first or last column", "Win Shift Home/End"),
        ("Merge or split left / right", "Win [/]"),
        ("Center column", "@{label.centerColumn}"),
        ("Center visible columns", "@{label.centerVisible}"),
    ],
    "Size": [
        ("Maximize column", "@{label.maximizeColumn}"),
        ("Full screen", "@{label.fullscreen}"),
        ("Maximize to edges", "@{label.maximizeWindow}"),
        ("Next preset width", "@{label.nextWidth}"),
        ("Previous preset width", "@{label.previousWidth}"),
        ("Width − / + 10%", "Win -/="),
        ("Height − / + 10%", "Win Shift -/="),
    ],
    "Workspaces": [
        ("Go to workspace", "Win 1–9"),
        ("Send column to workspace", "Win Shift 1–9"),
        ("Previous workspace", "@{label.previousWorkspace}", "@{label.previousAlternate}"),
        ("Next workspace", "@{label.nextWorkspace}"),
        ("Send column up / down", "Win Ctrl PgUp/PgDn", "Win Ctrl I/U"),
        ("Reorder workspace", "Win Shift PgUp/PgDn", "Win Shift I/U"),
        ("Previous / next workspace", "Win Wheel↕"),
        ("Focus left / right", "Win Shift Wheel↕"),
    ],
    "Capture & session": [
        ("Capture screen", "@{label.screenshot}"),
        ("Select capture area", "@{label.selectArea}"),
        ("Lock screen", "@{label.lock}"),
        ("Turn off displays", "@{label.displaysOff}"),
        ("Log out", "@{label.logout}"),
    ],
    "Input & hardware": [
        ("Switch input method", "Ctrl Space"),
        ("Rime menu", "F4", "Ctrl Shift `"),
        ("Output volume", "Volume−/+", "Mute"),
        ("Mute microphone", "Mic-Mute"),
        ("Media", "Play/Pause", "Stop", "Prev/Next"),
        ("Display brightness", "Brightness−/+"),
    ],
}

STYLE = b"""
* { font-family: "@{fontFamily}"; font-size: @{fontPixels}px; }
entry:focus { outline: none; border-color: transparent; box-shadow: inset 0 0 0 2px #@{base0C}; }
window { background: #@{base00}; color: #@{base05}; }
label { color: #@{base05}; }
#title { font-weight: bold; color: #e0dcd9; }
#section { color: #@{base0A}; font-weight: bold; }
#hint { color: #@{base03}; }
#key { background: #2b2929; color: #@{base07}; border-radius: 6px;
       padding: 3px 9px; box-shadow: inset 0 -2px #433e3d; }
#mod { color: #92babb; }
entry { background: #@{base01}; color: #@{base07}; border-radius: 10px; }
separator { background: #353232; min-height: 1px; }
"""


def label(text, name=""):
    widget = Gtk.Label(label=text, xalign=0)
    if name:
        widget.set_name(name)
    return widget


class Shortcuts(Gtk.Application):
    def __init__(self):
        super().__init__(application_id="org.boring.Shortcuts",
                         flags=Gio.ApplicationFlags.FLAGS_NONE)

    def do_activate(self):
        window = self.get_active_window()
        if window:
            window.present()
            self.search.grab_focus()
            self.search.select_region(0, -1)
            return

        css = Gtk.CssProvider()
        css.load_from_data(STYLE)
        Gtk.StyleContext.add_provider_for_screen(
            Gdk.Screen.get_default(), css, Gtk.STYLE_PROVIDER_PRIORITY_APPLICATION)
        window = Gtk.ApplicationWindow(application=self, title="Keyboard shortcuts")
        window.connect("key-press-event", self.key_press)
        outer = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=16, margin=24)
        window.add(outer)
        top = Gtk.Box(spacing=14)
        top.pack_start(label("Keyboard shortcuts", "title"), True, True, 0)
        top.add(label("Esc  Close", "hint"))
        outer.add(top)
        self.search = Gtk.SearchEntry(placeholder_text="Search actions or keys")
        self.search.connect("search-changed", self.filter_rows)
        outer.add(self.search)
        self.scroll = Gtk.ScrolledWindow()
        self.scroll.set_policy(Gtk.PolicyType.NEVER, Gtk.PolicyType.AUTOMATIC)
        outer.pack_start(self.scroll, True, True, 0)
        content = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=20)
        self.scroll.add(content)
        self.groups = []
        for title, items in GROUPS.items():
            group = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=10)
            group.add(label(title, "section"))
            group.add(Gtk.Separator())
            rows = []
            for action, *alternatives in items:
                row = Gtk.Box(spacing=12)
                caption = label(action)
                caption.set_line_wrap(True)
                caption.set_width_chars(8)
                row.pack_start(caption, True, True, 0)
                keys = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, spacing=6)
                for combo in alternatives:
                    line = Gtk.Box(spacing=10, halign=Gtk.Align.END)
                    parts = combo.split()
                    if len(parts) > 1:
                        line.add(label(" + ".join(parts[:-1]), "mod"))
                    line.add(label(parts[-1], "key"))
                    keys.add(line)
                row.add(keys)
                group.add(row)
                rows.append((row, f"{title} {action}".lower(), [key.lower() for key in alternatives]))
            content.add(group)
            self.groups.append((group, rows))
        self.empty = label("No matching shortcuts", "hint")
        content.add(self.empty)
        window.show_all()
        self.empty.hide()
        self.search.grab_focus()

    def filter_rows(self, entry):
        words = entry.get_text().lower().replace("+", " ").split()
        found = False
        for group, rows in self.groups:
            visible = False
            for row, text, keys in rows:
                if len(words) > 1 and words[0] in ("win", "ctrl"):
                    query = " ".join(words)
                    match = query in keys or any(key.startswith(query + " ") for key in keys)
                else:
                    match = all(word in text or any(word in key for key in keys)
                                for word in words)
                row.set_visible(match)
                visible |= match
            group.set_visible(visible)
            found |= visible
        self.empty.set_visible(not found)
        self.scroll.get_vadjustment().set_value(0)

    def key_press(self, window, event):
        if event.keyval == Gdk.KEY_Escape:
            window.close()
            return True
        if event.keyval == Gdk.KEY_f and event.state & Gdk.ModifierType.CONTROL_MASK:
            self.search.grab_focus()
            self.search.select_region(0, -1)
            return True
        return False


GLib.set_prgname("boring-shortcuts")
Shortcuts().run()
