"""Restricted JSONL frontend for one Dot identity. Never forward client frames."""
import json
import os
import re
import stat
import sys
import time
from pathlib import Path

from websockets.exceptions import WebSocketException
from websockets.sync.client import unix_connect

HOME = Path.home()
SOCKET = HOME / ".codex/app-server-control/app-server-control.sock"
GRANTS = HOME / ".config/codex-dot/threads"
MAX_GRANT_BYTES = 16384
THREAD_ID = re.compile(r"[a-zA-Z0-9_-]{1,100}")
METHODS = ("thread/list", "thread/loaded/list", "thread/read")


def grants():
    try:
        fd = os.open(GRANTS, os.O_RDONLY | os.O_NOFOLLOW | os.O_NONBLOCK)
    except FileNotFoundError:
        return set()
    with os.fdopen(fd, "rb") as stream:
        st = os.fstat(fd)
        if (not stat.S_ISREG(st.st_mode) or st.st_uid != os.getuid()
                or st.st_mode & 0o077 or st.st_size > MAX_GRANT_BYTES):
            raise PermissionError
        # Never interpret a truncated ID if the file grows during the read.
        data = stream.read(MAX_GRANT_BYTES + 1)
        if len(data) != st.st_size:
            raise PermissionError
        ids = set(data.decode("ascii").split())
        if len(ids) > 100 or not all(map(THREAD_ID.fullmatch, ids)):
            raise PermissionError
        return ids


def summary(row):
    status = row["status"]["type"]
    if status not in ("idle", "active", "notLoaded", "systemError"):
        raise ValueError
    return {"id": row["id"], "status": {"type": status},
            "updatedAt": int(row["updatedAt"])}


def fetch(method, thread_id, allowed):
    deadline = time.monotonic() + 12
    with unix_connect(str(SOCKET), open_timeout=3, close_timeout=1,
                      max_size=4 * 1024 * 1024, compression=None) as ws:
        def rpc(seq, name, params):
            ws.send(json.dumps({"id": seq, "method": name, "params": params}))
            while time.monotonic() < deadline:
                msg = json.loads(ws.recv(timeout=max(0, deadline - time.monotonic())))
                # Discard notifications and never respond to approval requests.
                if "method" not in msg and msg.get("id") == seq:
                    return msg["result"]
            raise TimeoutError

        rpc(1, "initialize", {"clientInfo": {"name": "dot_readonly", "version": "1.0"}})
        ws.send('{"method":"initialized","params":{}}')
        if method == "thread/read":
            row = rpc(2, method, {"threadId": thread_id, "includeTurns": False})["thread"]
            if row["id"] != thread_id:
                raise PermissionError
            return {"thread": summary(row)}

        params = {"limit": 100}
        if method == "thread/list":
            params.update(includedThreadIds=sorted(allowed), modelProviders=[],
                          sourceKinds=["cli", "vscode", "appServer", "exec"])
        data = []
        for seq in range(2, 22):
            page = rpc(seq, method, params)
            for row in page["data"]:
                if method == "thread/loaded/list":
                    if row in allowed:
                        data.append(row)
                elif row["id"] in allowed:
                    data.append(summary(row))
            if not page.get("nextCursor"):
                return {"data": data, "nextCursor": None}
            params["cursor"] = page["nextCursor"]
        raise ValueError  # Never silently return an incomplete list.


def dispatch(req):
    if set(req) != {"id", "method", "params"} or req["method"] not in METHODS:
        raise PermissionError
    method, params = req["method"], req["params"]
    if not isinstance(params, dict):
        raise PermissionError
    allowed = grants()
    thread_id = params.get("threadId")
    if method == "thread/read":
        if (set(params) != {"threadId"} or not isinstance(thread_id, str)
                or thread_id not in allowed):
            raise PermissionError
    elif params:
        raise PermissionError
    elif not allowed:
        return {"data": [], "nextCursor": None}
    return fetch(method, thread_id, allowed)


def main():
    while line := sys.stdin.buffer.readline(4097):
        if len(line) > 4096:
            return
        seq = None
        try:
            req = json.loads(line)
            if (not isinstance(req, dict) or type(req.get("id")) is not int
                    or not 0 <= req["id"] < 2**53):
                raise PermissionError
            seq = req["id"]
            reply = {"id": seq, "result": dispatch(req)}
        except (PermissionError, json.JSONDecodeError, UnicodeError, RecursionError):
            reply = {"id": seq, "error": {"code": -32600, "message": "Request denied"}}
        except (OSError, WebSocketException, ValueError, TypeError, KeyError,
                AttributeError, OverflowError):
            reply = {"id": seq, "error": {"code": -32000, "message": "Unavailable"}}
        print(json.dumps(reply), flush=True)
        time.sleep(0.1)


if __name__ == "__main__":
    main()
