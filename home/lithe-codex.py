"""Install the pinned Codex plugin alongside Lithe's user-managed plugins."""

import fcntl
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile

PLUGIN = "io.github.lithe-idea.codex"


def digest(directory):
    # Lithe Desktop plugininstall.digestFiles hashes sorted path/NUL/data/NUL.
    result = hashlib.sha256()
    for path in sorted(directory.rglob("*"), key=lambda p: p.as_posix()):
        if path.is_symlink():
            raise ValueError(f"Unexpected plugin symlink: {path}")
        if path.is_file():
            result.update(path.relative_to(directory).as_posix().encode() + b"\0")
            result.update(path.read_bytes() + b"\0")
    return result.hexdigest()


def preferences(path):
    if not path.exists():
        return {"schemaVersion": 1, "plugins": {}}
    data = json.loads(path.read_text())
    if data["schemaVersion"] != 1 or not isinstance(data["plugins"], dict):
        raise ValueError(f"Unsupported Lithe preferences: {path}")
    return data


def save(path, data):
    with tempfile.NamedTemporaryFile(dir=path.parent, mode="w", delete=False) as temp:
        json.dump(data, temp, ensure_ascii=False, indent=2)
        temp.write("\n")
    os.replace(temp.name, path)


def install(package, config):
    src = package / "plugin"
    manifest = json.loads((src / "plugin.json").read_text())
    version = manifest["version"]
    if manifest["id"] != PLUGIN:
        raise ValueError("Unexpected Lithe plugin ID")
    record = {
        **json.loads((package / "review.json").read_text()),
        "pluginID": PLUGIN,
        "version": version,
        "source": "disk",
        "contentDigest": digest(src),
    }
    root = config / "lithe-desktop/plugins"
    dest = root / PLUGIN / version
    approvals = config / "Lithe Desktop/plugin-approvals.json"
    state = approvals.with_name("plugin-state.json")
    approvals.parent.mkdir(parents=True, exist_ok=True)
    root.mkdir(parents=True, exist_ok=True)
    with (root / ".package-changes.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        receipts = preferences(approvals)
        enabled = preferences(state)
        versions = receipts["plugins"].setdefault(PLUGIN, {})
        if dest.is_symlink() or dest.parent.is_symlink():
            raise ValueError(f"Unexpected plugin symlink: {dest}")
        if (
            not os.access(dest / "bin/backend", os.X_OK)
            or digest(dest) != record["contentDigest"]
        ):
            dest.parent.mkdir(exist_ok=True)
            # Keep partial copies outside Lithe's version inventory.
            with tempfile.TemporaryDirectory(dir=root, prefix=".codex-") as temp:
                staged = Path(temp) / "new"
                old = Path(temp) / "old"
                shutil.copytree(src, staged)
                # Nix store directories are read-only. Lithe must be able to
                # remove an installed version when upgrading the plugin.
                for directory, _, _ in os.walk(staged):
                    os.chmod(directory, 0o700)
                if dest.exists():
                    dest.rename(old)
                try:
                    staged.rename(dest)
                except OSError:
                    if old.exists():
                        old.rename(dest)
                    raise
        if versions.get(version) != record:
            versions[version] = record
            save(approvals, receipts)
        entry = enabled["plugins"].setdefault(PLUGIN, {"pluginID": PLUGIN})
        if entry.get("enabled") is not True:
            entry["enabled"] = True
            save(state, enabled)


if __name__ == "__main__":
    os.umask(0o077)
    install(Path(sys.argv[1]), Path(sys.argv[2]))
