"""Ambxst Hyprland keybind IPC and persistent Lua state."""
import fcntl
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import time
import uuid


CONFIG = Path(os.getenv("XDG_CONFIG_HOME") or Path.home() / ".config") / "hypr"
STATE = CONFIG / "ambxst-keybinds-state.lua"
MODS = ("SHIFT", "CAPS", "CTRL", "ALT", "MOD2", "MOD3", "SUPER", "MOD5")
ALIASES = {"CONTROL": "CTRL", "WIN": "SUPER", "LOGO": "SUPER", "META": "SUPER",
           "MOD1": "ALT", "MOD4": "SUPER"}
LAUNCHER = "SUPER + K"
ACTIONS = {"command", "close", "float", "workspace", "move_workspace", "special"}
HEADER = "-- ambxst-keybinds-state "


def hyprctl(*args):
    result = subprocess.run(["hyprctl", *args], capture_output=True, text=True, timeout=5)
    if result.returncode or result.stderr.strip():
        raise ValueError(result.stderr.strip() or result.stdout.strip() or "Hyprland did not respond.")
    return result.stdout.strip()


def normalize(text):
    if not isinstance(text, str) or len(text) > 160:
        raise ValueError("Enter a Hyprland key combination.")
    *parts, key = (part.strip().upper() for part in text.split("+"))
    mods = {ALIASES.get(part, part) for part in parts}
    if (not re.fullmatch(r"[A-Z0-9_:-]+", key) or mods.difference(MODS)
            or len(mods) != len(parts)):
        raise ValueError("Use a combination such as SUPER + SHIFT + K or XF86AudioMute.")
    return " + ".join([mod for mod in MODS if mod in mods] + [key])


def chord_for(row):
    mask = row.get("modmask", 0)
    keycode = row.get("keycode", 0)
    key = row.get("key") or (f"code:{keycode}" if keycode > 0 else "")
    if not key and row.get("catch_all"):
        key = "Any key"
    return " + ".join([mod for bit, mod in enumerate(MODS) if mask & (1 << bit)] + [key])


def read_state():
    if not STATE.exists():
        return {"revision": "-", "overrides": {}, "created": {}}
    with STATE.open(encoding="utf-8") as source:
        header = source.readline()
    if not header.startswith(HEADER):
        raise ValueError("The keybind state file has an unexpected format.")
    return json.loads(header[len(HEADER):])


def live_status():
    try:
        lines = hyprctl("repl", 'ambxst_keybinds_status or ""').splitlines()
    except ValueError:
        return "", {}
    entries = {}
    for line in lines[1:]:
        chord, kind, identity = line.split("\t")
        entries[chord] = (kind, identity)
    return (lines[0] if lines else ""), entries


def snapshot():
    raw = json.loads(hyprctl("-j", "binds"))
    if not isinstance(raw, list):
        raise ValueError("Hyprland did not return a bind list.")
    revision, editable = live_status()
    state = read_state()
    ready = revision == state["revision"]
    counts = {}
    rows = []
    for bind in raw:
        combo = chord_for(bind)
        canonical = combo.upper()
        counts[canonical] = counts.get(canonical, 0) + 1
        submap = bind.get("submap") or ""
        handler = bind.get("dispatcher") or bind.get("handler") or "Lua callback"
        argument = bind.get("arg") or ""
        lua_dispatcher = re.fullmatch(r"HL\.Dispatcher\((.+)\)", handler)
        if lua_dispatcher:
            action_name = lua_dispatcher[1]
            handler = "Run command" if action_name == "exec_cmd" else action_name.replace("_", " ").capitalize()
            argument = ""  # Hyprland reports the internal Lua handler ID here.
        elif handler == "__lua" or handler.startswith("function: "):
            handler, argument = "Lua callback", ""
        fallback = " ".join([handler, argument]).strip()
        rows.append({"combo": combo.strip(), "chord": canonical, "submap": submap,
                     "title": bind.get("description") or fallback, "detail": fallback,
                     "description": bind.get("description") or "",
                     "native_description": bind.get("description") or ""})
    for row in rows:
        chord = row["chord"]
        if ready and counts[chord] == 1 and chord in editable and row["submap"] in ("", "reset"):
            kind, identity = editable[chord]
            row.update(kind=kind, identity=identity, record=state["created"].get(identity))
            description = state.get("descriptions", {}).get(identity, row["description"])
            row.update(title=description or row["detail"], description=description)
    return {"rows": rows, "ready": ready, "revision": revision}


def lua(value):
    if isinstance(value, str):
        # Decimal byte escapes avoid Lua/JSON differences and quote arbitrary UTF-8.
        interior = "".join(chr(byte) if 32 <= byte <= 126 and byte not in (34, 92)
                           else f"\\{byte:03d}" for byte in value.encode("utf-8"))
        return '"' + interior + '"'
    return "{\n" + "".join(f"[{lua(key)}] = {lua(item)},\n" for key, item in value.items()) + "}"


def atomic_write(data):
    with tempfile.NamedTemporaryFile(dir=CONFIG, prefix=".ambxst-keybinds-", delete=False) as output:
        path = Path(output.name)
        try:
            output.write(data)
            output.flush()
            os.fsync(output.fileno())
            path.replace(STATE)
        finally:
            path.unlink(missing_ok=True)


def wait_for_revision(expected, errors_before):
    deadline = time.monotonic() + 3
    while time.monotonic() < deadline:
        revision, _ = live_status()
        errors = hyprctl("configerrors")
        if errors and errors != errors_before:
            raise ValueError(errors)
        if revision == expected:
            return
        time.sleep(0.12)
    raise ValueError("Timed out waiting for Hyprland to reload the keybind file.")


def save(request):
    with (CONFIG / ".ambxst-keybinds.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        current = snapshot()
        if not current["ready"]:
            raise ValueError("Load the Ambxst keybind Lua integration before saving.")
        if current["revision"] != request.get("revision"):
            raise ValueError("The bindings changed. Refresh the list and try again.")
        state = read_state()
        identity = request.get("identity")
        source = next((row for row in current["rows"]
                       if identity and row.get("identity") == identity), None)
        if identity and (source is None or source["chord"] != request.get("original")):
            raise ValueError("This binding changed. Refresh the list and try again.")
        chord = normalize(request.get("combo"))
        if chord == LAUNCHER:
            raise ValueError("SUPER + K is reserved for opening this window.")
        if any(row["chord"] == chord and row is not source for row in current["rows"]):
            raise ValueError("That combination is already in use.")
        description = request.get("description", source["description"] if source else "").strip()
        if len(description) > 160:
            raise ValueError("Use 160 characters or fewer for the description.")
        if source and source["kind"] == "existing":
            kind = "existing"
            descriptions = state.setdefault("descriptions", {})
            if description == source["native_description"]:
                descriptions.pop(identity, None)
            else:
                descriptions[identity] = description
            if chord == identity:
                state["overrides"].pop(identity, None)
            else:
                state["overrides"][identity] = chord
        else:
            kind = "created"
            action = request.get("action")
            value = request.get("value", "").strip()
            if action not in ACTIONS or len(value) > 2000:
                raise ValueError("Check the action and description.")
            if action in {"command", "workspace", "move_workspace", "special"} and not value:
                raise ValueError("Enter a command, workspace, or scratchpad name for the action.")
            identity = identity or uuid.uuid4().hex
            state["created"][identity] = {"chord": chord, "kind": action, "value": value,
                                          "description": description}
        state["revision"] = uuid.uuid4().hex
        old = STATE.read_bytes() if STATE.exists() else None
        errors_before = hyprctl("configerrors")
        rendered = HEADER + json.dumps(state) + "\nreturn " + lua(state) + "\n"
        atomic_write(rendered.encode("utf-8"))
        try:
            if hyprctl("reload") != "ok":
                raise ValueError("Hyprland did not accept the reload.")
            wait_for_revision(state["revision"], errors_before)
            applied = snapshot()
            if (applied["revision"] != state["revision"]
                    or not any(row.get("identity") == identity and row.get("kind") == kind
                               and row["chord"] == chord for row in applied["rows"])):
                raise ValueError("Hyprland did not register the requested binding.")
            return applied
        except (ValueError, OSError, subprocess.SubprocessError) as error:
            try:
                if old is None:
                    STATE.unlink(missing_ok=True)
                else:
                    atomic_write(old)
                if hyprctl("reload") != "ok":
                    raise ValueError("Hyprland rejected the restore reload.")
                wait_for_revision(current["revision"], errors_before)
            except (ValueError, OSError, subprocess.SubprocessError) as restore:
                raise ValueError(f"{error} Restore failed: {restore}") from error
            raise ValueError(f"{error} Previous bindings restored.") from error


def main():
    try:
        result = save(json.loads(sys.argv[2])) if sys.argv[1:] and sys.argv[1] == "save" else snapshot()
    except (ValueError, OSError, subprocess.SubprocessError) as error:
        result = {"error": str(error)}
    print(json.dumps(result))


if __name__ == "__main__":
    main()
