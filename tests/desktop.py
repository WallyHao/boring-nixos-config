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
    "btop/themes/zenwritten.theme", "zathura/zathurarc",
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


machine.succeed(user + """'TERM=xterm-256color zsh -ic "
    whence -w _direnv_hook && test -r .config/direnv/lib/hm-nix-direnv.sh &&
    whence -w fo && ls .config/foot > /tmp/ls &&
    eza -T -L 1 --long --group-directories-first .config/foot | cmp - /tmp/ls &&
    l .config/foot > /tmp/l && ll .config/foot > /tmp/ll && cmp /tmp/l /tmp/ll &&
    eza -T -L 1 --group-directories-first .config/foot | cmp - /tmp/ll &&
    grep -q foot.ini /tmp/ll && printenv SOPS_EDITOR | grep -q nowritebackup
"'""")
machine.succeed(user + "'command -v boring-clipboard && command -v nmtui'")
for obsolete in ("excalidraw", "excalidraw-web", "board", "board-cli"):
    machine.succeed(user + f"'! command -v {obsolete}'")
machine.succeed(user + "'nvfetcher --version && nix-locate --version && , -p shellcheck | grep -q shellcheck.bin'")
machine.wait_until_succeeds(user + "'test -S ~/.codex/app-server-control/app-server-control.sock'", timeout=20)
machine.succeed(user + "'codex --version && rscode --version'")
machine.succeed(user + "'grep -Fxq UseOnTheSpot=True ~/.config/fcitx5/conf/xim.conf'")
machine.succeed(user + "'grep -Fxq \"PreeditMode=Commit preview\" ~/.config/fcitx5/conf/rime.conf'")
fcitx_env = machine.succeed(
    user + "'XDG_RUNTIME_DIR=/run/user/1000 systemctl --user show fcitx5.service -p Environment --value'"
)
assert "FCITX_NO_PREEDIT_APPS=wps.*,wpp.*,et.*,chromium-browser" in fcitx_env.split()
machine.succeed(user + r"""'jq -e ".\"editor.fontFamily\" == \"Maple Mono NF CN\"" ~/.rscode/User/settings.json'""")
machine.succeed(user + r"""'jq -e ".\"editor.fontSize\" == 13 and .\"terminal.integrated.fontSize\" == 13" ~/.rscode/User/settings.json'""")
machine.succeed(user + r"""'jq -e ".\"workbench.activityBar.location\" == \"hidden\" and .\"editor.minimap.enabled\" == false and .\"zenMode.fullScreen\" == false" ~/.rscode/User/settings.json'""")
machine.succeed(user + "'command -v zathura && test -s ~/.config/zathura/zathurarc'")
machine.succeed(user + "'grep -q \"application/pdf=org.pwmt.zathura-pdf-mupdf.desktop\" ~/.config/mimeapps.list'")
machine.succeed(user + "'command -v chatgpt'")
machine.succeed(user + "'command -v steam && omp --version'")
machine.succeed(user + "'command -v mihomo && test -f ~/.config/systemd/user/metacubexd.service'")
machine.succeed(user + "'command -v age && command -v sops && test ! -e /run/user/1000/age/keys.txt'")
machine.succeed(user + "'test \"$GH_CONFIG_DIR\" = /run/user/1000/gh && test ! -e /run/user/1000/gh/hosts.yml'")
machine.succeed(user + "'git config --get credential.https://github.com.helper | grep -F git-credential'")
machine.succeed("mkdir -p /persist")
launch("boring-quick-settings")
machine.wait_until_succeeds(user + "'XDG_RUNTIME_DIR=/run/user/1000 systemd-run --user --pipe --wait niri msg windows | grep -F \"Quick Settings\"'", timeout=20)
launch("footclient")
machine.wait_until_succeeds("pgrep -x footclient", timeout=15)
launch("zsh -f /home/wallyhao/.config/rofi/launch.zsh")
machine.wait_until_succeeds("pgrep -f '[r]ofi -dmenu'", timeout=15)
machine.sleep(3)
launch("niri msg action screenshot-screen --path /tmp/desktop.png")
machine.wait_until_succeeds("test -s /tmp/desktop.png", timeout=10)
machine.copy_from_machine("/tmp/desktop.png")
machine.succeed("pkill -f '[r]ofi -dmenu'")
launch("wl-copy --foreground boring-test-selection")
machine.wait_until_succeeds(user + "'cliphist list | grep -F boring-test-selection'", timeout=12)
launch("boring-clipboard")
machine.wait_until_succeeds("pgrep -f '[r]ofi -dmenu .*Clipboard'", timeout=12)
machine.succeed("pkill -f '[r]ofi -dmenu .*Clipboard'")
launch("swaylock")
machine.sleep(3)
machine.succeed("journalctl -b --no-pager | grep -F 'niri::niri: locking session'")
machine.succeed("pgrep -f '[s]waylock'")
