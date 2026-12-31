"""Named local Excalidraw canvases for board and board-cli."""
import fcntl
import json
import os
from pathlib import Path
import re
import socket
import subprocess
import sys
from contextlib import contextmanager

ROOT = Path("@dataHome@") / "whiteboard"
BOARDS = ROOT / "boards"
LINKS = ROOT / "projects.json"
SYSTEMCTL = ["@systemctl@", "--user"]
CHROMIUM = "@chromium@"
CANVAS = "@canvasCli@"
DEFAULT_PORT = 13777
HELP = """board [open] [NAME]       Open a canvas in Chromium
board codex|omp [NAME]    Open the canvas and launch an agent with BOARD set
board link NAME           Bind this directory and its children to NAME
board unlink              Remove this directory's binding, keeping the canvas
board current             Print the resolved name
board ls [-q]             List canvases (* current, -q names only)
board start|status|stop [NAME]
board-cli [-b NAME] COMMAND ...    Run a canvas command, e.g. selection

Priority: explicit name > BOARD > nearest linked directory > default.
Names: 1-64 letters (ASCII), digits, underscores or hyphens, starting with
a letter or digit. Use 'board open NAME' for names like 'ls' or 'codex'."""


def validate(name):
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_-]{0,63}", name):
        raise ValueError(f"invalid board name {name!r} (see board help)")
    return name


@contextmanager
def locked():
    ROOT.mkdir(mode=0o700, parents=True, exist_ok=True)
    fd = os.open(ROOT, os.O_DIRECTORY)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield
    finally:
        os.close(fd)


def projects():
    return json.loads(LINKS.read_text()) if LINKS.exists() else {}


def link(name):
    here = str(Path.cwd())
    with locked():
        links = projects()
        if name is None:
            if links.pop(here, None) is None:
                raise ValueError("no link in this directory")
        else:
            links[here] = validate(name)
        tmp = LINKS.with_suffix(".tmp")
        tmp.write_text(json.dumps(links, indent=2) + "\n")
        tmp.replace(LINKS)
    print(f"{here} -> {name or current()}")
    if name and os.environ.get("BOARD") and os.environ["BOARD"] != name:
        print("board: BOARD overrides the directory link in this shell", file=sys.stderr)


def current():
    if "BOARD" in os.environ:
        return validate(os.environ["BOARD"])
    links = projects()
    here = Path.cwd()
    for directory in (here, *here.parents):
        if str(directory) in links:
            return validate(links[str(directory)])
    return "default"


def ports():
    result = {"default": DEFAULT_PORT}
    for path in BOARDS.glob("*/port.env"):
        result[path.parent.name] = int(path.read_text().strip().removeprefix("PORT="))
    return result


def reserve(name):
    # Keep even stopped boards' ports reserved. An old window can reconnect.
    with locked():
        assigned = ports()
        if name in assigned:
            return assigned[name]
        used = set(assigned.values())
        for port in range(DEFAULT_PORT + 1, 32768):
            if port in used:
                continue
            with socket.socket() as probe:
                try:
                    probe.bind(("127.0.0.1", port))
                except OSError:
                    continue
                directory = BOARDS / name
                directory.mkdir(mode=0o700, parents=True, exist_ok=True)
                tmp = directory / "port.tmp"
                tmp.write_text(f"PORT={port}\n")
                tmp.replace(directory / "port.env")
                return port
        raise ValueError("no free loopback port for a new board")


def unit(name):
    return "whiteboard.service" if name == "default" else f"whiteboard@{name}.service"


def listing(quiet):
    selected = current()
    assigned = ports()
    names = sorted(set(assigned) | set(projects().values()) | {selected})
    if quiet:
        print(*names, sep="\n")
        return
    output = subprocess.check_output(SYSTEMCTL + [
        "list-units", "--state=active", "--plain", "--no-legend", "whiteboard*.service"
    ], text=True)
    active = {line.split()[0] for line in output.splitlines() if line.strip()}
    for name in names:
        state = "running" if unit(name) in active else "stopped"
        print("*" if name == selected else " ", f"{name:20} {state:8}", assigned.get(name, "-"))


def start(name):
    port = reserve(name)
    subprocess.run(SYSTEMCTL + ["start", unit(name)], check=True)
    return port


def cli(name, args):
    command = args[0] if args else "help"
    if command in {"help", "-h", "--help"} and len(args) <= 1:
        help_text = subprocess.check_output([CANVAS, "help"], text=True)
        print(f"board-cli [-b NAME] COMMAND ...    Current board: {name}")
        print("Use 'board help' to manage boards, 'board-cli help COMMAND' for arguments.\n")
        print("Commands:" + help_text.partition("Commands:")[2].partition("Conventions:")[0].rstrip())
        return
    if any(arg == "--url" or arg.startswith("--url=") for arg in args):
        raise ValueError("use board-cli -b NAME to select a local canvas")
    if command in {"start", "stop", "status"} and len(args) > 1:
        raise ValueError("use board-cli -b NAME " + command)
    if command == "stop":
        os.execv(SYSTEMCTL[0], SYSTEMCTL + ["stop", unit(name)])
    if command == "status":
        port = ports().get(name)
        if not port or subprocess.run(SYSTEMCTL + ["is-active", "--quiet", unit(name)]).returncode:
            print(json.dumps({"running": False, "board": name,
                              "url": f"http://127.0.0.1:{port}" if port else None}))
            sys.exit(3)
    elif command in {"help", "-h", "--help", "version", "-v", "--version", "render"}:
        port = None
    else:
        port = start(name)
    if port:
        os.environ["EXPRESS_SERVER_URL"] = f"http://127.0.0.1:{port}"
    os.environ["EXCALIDRAW_NO_AUTOSTART"] = "1"
    if command in {"start", "status"}:
        result = subprocess.run([CANVAS, "status"], stdout=subprocess.PIPE)
        if result.stdout:
            print(json.dumps({"board": name, **json.loads(result.stdout)}, indent=2))
        sys.exit(result.returncode)
    os.execv(CANVAS, [CANVAS, *args])


def main(tool, *args):
    if tool == "board-cli":
        if args and args[0] in ("-b", "--board"):
            if len(args) < 2:
                raise ValueError("missing board name")
            return cli(validate(args[1]), args[2:])
        return cli(current(), args)

    match args:
        case ["help" | "--help" | "-h"]:
            return print(HELP)
        case ["current"]:
            return print(current())
        case ["ls" | "list"] | ["ls" | "list", "-q"]:
            return listing(len(args) == 2)
        case ["link", name]:
            return link(name)
        case ["unlink"]:
            return link(None)
        case [action, *rest] if action in {"open", "codex", "omp", "start", "stop", "status"} and len(rest) <= 1:
            name = validate(rest[0]) if rest else current()
        case []:
            action, name = "open", current()
        case [name] if name != "link":
            action, name = "open", validate(name)
        case _:
            raise ValueError("invalid arguments (see board help)")

    if action in {"start", "stop", "status"}:
        return cli(name, [action])
    port = start(name)
    browser = [CHROMIUM, f"--app=http://127.0.0.1:{port}/?board={name}"]
    if action == "open":
        os.execv(CHROMIUM, browser)
    subprocess.Popen(browser, start_new_session=True, stdin=subprocess.DEVNULL,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    os.environ["BOARD"] = name
    os.execvp(action, [action])


if __name__ == "__main__":
    try:
        main(*sys.argv[1:])
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(f"board: {error}")
