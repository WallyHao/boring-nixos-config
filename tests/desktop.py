import json

machine.start()
machine.wait_for_unit("greetd.service", timeout=120)
user = "su - wallyhao -c "
machine.wait_until_succeeds(user + "'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user is-active niri.service'", timeout=40)
for unit in ("waybar", "foot", "fcitx5", "swayidle", "mako", "cliphist-text", "cliphist-image"):
    machine.wait_until_succeeds(user + f"'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user is-active {unit}.service'", timeout=12)
machine.succeed(user + "'niri validate && foot -C && rofi -rasi-validate ~/.config/rofi/config.rasi'")


# Check the installed files, not the templates in the repository snapshot.
bindings = machine.succeed(user + "'cat ~/.config/niri/config.kdl'").split("binds {", 1)[1]
chords = [line.split()[0].lower() for line in bindings.splitlines() if "{" in line]
assert len(chords) == len(set(chords)), "Duplicate Niri binding"
for path in (
    "niri/config.kdl", "waybar/config.jsonc", "waybar/style.css", "foot/foot.ini",
    "rofi/zenwritten.rasi", "mako/config", "swaylock/config", "nvim/init.lua",
    "btop/themes/zenwritten.theme",
):
    content = machine.succeed(user + f"'cat ~/.config/{path}'")
    assert "@{" not in content, f"Unexpanded setting in {path}"


for key, relative in {
    "DOCUMENTS": "Documents",
    "DOWNLOAD": "Downloads",
    "PICTURES": "Pictures",
    "SCREENSHOTS": "Pictures/Screenshots",
    "PROJECTS": "Workspace",
}.items():
    expected = "/home/wallyhao/" + relative
    assert machine.succeed(user + f"'xdg-user-dir {key}'").strip() == expected
    machine.succeed(f"test -d {expected}")
for obsolete in ("Desktop", "Music", "Projects", "Public", "Templates", "Videos", "Vault"):
    machine.succeed(f"test ! -e /home/wallyhao/{obsolete}")


def launch(command: str) -> None:
    machine.succeed(user + "'XDG_RUNTIME_DIR=/run/user/1000 systemd-run --user --collect " + command + "'")


def codex_plugin_settings(name: str) -> dict:
    data = machine.succeed(user + f"'cat \"$HOME/.config/Lithe Desktop/plugin-{name}.json\"'")
    return json.loads(data)["plugins"]["io.github.lithe-idea.codex"]


machine.fail(user + "'command -v keepassxc'")
machine.fail(user + "'command -v clashtui'")
machine.succeed(user + "'codex --version && lithe theme current --json | jq -e \".ok and .theme.valid\"'")
assert codex_plugin_settings("state")["enabled"]
version, = codex_plugin_settings("approvals")
machine.succeed(user + f"'test -x ~/.config/lithe-desktop/plugins/io.github.lithe-idea.codex/{version}/bin/backend'")
machine.succeed(user + "'command -v steam && omp --version'")
machine.succeed(user + "'command -v mihomo && test -f ~/.config/systemd/user/metacubexd.service'")
machine.succeed(user + "'command -v age && command -v sops && test ! -e /run/user/1000/age/keys.txt'")
machine.succeed(user + "'test \"$GH_CONFIG_DIR\" = /run/user/1000/gh && test ! -e /run/user/1000/gh/hosts.yml'")
machine.succeed(user + "'git config --get credential.https://github.com.helper | grep -F git-credential'")
machine.sleep(1)
launch("footclient")
machine.wait_until_succeeds("pgrep -x footclient", timeout=15)
launch("zsh -f /home/wallyhao/.config/rofi/launch.zsh")
machine.wait_until_succeeds("pgrep -f '[r]ofi -dmenu'", timeout=15)
machine.sleep(3)
launch("niri msg action screenshot-screen --path /tmp/desktop.png")
machine.wait_until_succeeds("test -s /tmp/desktop.png", timeout=10)
machine.copy_from_machine("/tmp/desktop.png")
machine.succeed("pkill -f '[r]ofi -dmenu'")
launch("swaylock")
machine.sleep(3)
machine.succeed("journalctl -b --no-pager | grep -F 'niri::niri: locking session'")
machine.succeed("pgrep -f '[s]waylock'")
