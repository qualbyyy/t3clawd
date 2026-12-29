import json
import os
from pathlib import Path
import re
import sqlite3
import subprocess
import sys
from urllib.parse import quote

import dbus
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib


T3_ROOT = Path(os.environ.get("T3CODE_HOME", Path.home() / ".t3"))
DATABASE = T3_ROOT / "userdata" / "statev2.sqlite"
APP_NAMES = ("T3 Code", "T3Code", "t3code", "com.t3tools.T3Code")
THEME_ROLES = ("surfaceOverlay", "border", "text", "textMuted", "accent")
ACTIVE_THREADS = """
    SELECT thread.thread_id, thread.title
    FROM orchestration_v2_projection_runs AS run
    JOIN orchestration_v2_projection_threads AS thread USING (thread_id)
    WHERE run.status IN ('queued', 'preparing', 'starting', 'running')
      AND thread.deleted_at IS NULL AND thread.archived_at IS NULL
    GROUP BY thread.thread_id
    ORDER BY MAX(run.requested_at) DESC
"""
WAITING_THREADS = """
    SELECT thread.thread_id, thread.title, MAX(request.kind = 'user_input') AS needs_reply
    FROM orchestration_v2_projection_runtime_requests AS request
    JOIN orchestration_v2_projection_threads AS thread USING (thread_id)
    WHERE request.status = 'pending'
      AND thread.deleted_at IS NULL AND thread.archived_at IS NULL
    GROUP BY thread.thread_id
    ORDER BY MAX(request.created_at) DESC
"""


def emit(**event):
    print(json.dumps(event, ensure_ascii=False), flush=True)


def focus_t3():
    windows = json.loads(subprocess.check_output(["niri", "msg", "--json", "windows"]))
    candidates = [window for window in windows if window.get("app_id") == "com.t3tools.T3Code"]
    if candidates:
        subprocess.run(["niri", "msg", "action", "focus-window", "--id", str(candidates[0]["id"])], check=True)


def open_thread(thread_id):
    environment_id = (DATABASE.parent / "environment-id").read_text().strip()
    if environment_id and thread_id:
        url = f"t3code://threads/{quote(environment_id, safe='')}/{quote(thread_id, safe='')}"
        subprocess.run(["gio", "open", url], check=True)
        focus_t3()


def theme_colors():
    try:
        settings = json.loads((DATABASE.parent / "settings.json").read_text())
        name = settings.get("defaultTheme")
        if not isinstance(name, str) or not re.fullmatch(r"[a-zA-Z0-9_-]+", name):
            return {}
        theme = json.loads((DATABASE.parent / "themes" / (name + ".json")).read_text())
        roles = theme.get("colors") or {}
        variant = (theme.get("variants") or {}).get(theme.get("appearance")) or {}
        roles = roles | (variant.get("colors") or {})
        return {
            role: value
            for role in THEME_ROLES
            if isinstance(value := roles.get(role), str) and re.fullmatch(r"#[0-9a-fA-F]{6}", value)
        }
    except (OSError, ValueError, TypeError, AttributeError):
        return {}


def output_layout():
    try:
        raw = json.loads(subprocess.check_output(
            ["niri", "msg", "--json", "outputs"],
            timeout=0.25,
            stderr=subprocess.DEVNULL,
        ))
        if not isinstance(raw, dict):
            return None
        items = []
        for name, info in raw.items():
            if not isinstance(info, dict):
                continue
            logical = info.get("logical")
            if not isinstance(logical, dict):
                continue
            if all(isinstance(logical.get(k), (int, float)) for k in ("x", "y", "width", "height")):
                items.append({
                    "name": name,
                    "x": logical["x"],
                    "y": logical["y"],
                    "width": logical["width"],
                    "height": logical["height"],
                })
        return sorted(items, key=lambda o: (o["x"], o["y"], o["name"]))
    except (OSError, ValueError, TypeError, subprocess.SubprocessError):
        return None


def watch():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.bus.BusConnection(dbus.bus.BUS_SESSION)

    def notify(_connection, message):
        if message.get_member() != "Notify":
            return
        args = message.get_args_list()
        if len(args) < 8 or str(args[0]) not in APP_NAMES:
            return
        emit(
            type="notice",
            title=str(args[3])[:130],
            body=str(args[4])[:340],
            urgent=int(args[6].get("urgency", 1)) >= 2,
        )

    rules = [
        "type='method_call',interface='org.freedesktop.Notifications',member='Notify',arg0='" + name + "'"
        for name in APP_NAMES
    ]
    bus.add_message_filter(notify)
    bus.call_blocking(
        "org.freedesktop.DBus", "/org/freedesktop/DBus",
        "org.freedesktop.DBus.Monitoring", "BecomeMonitor", "asu",
        (dbus.Array(rules, signature="s"), dbus.UInt32(0)),
    )

    database = None
    version = None
    previous = None
    previous_waiting = None
    previous_colors = None
    previous_outputs = None
    identity = None
    tick = 0

    def update():
        nonlocal database, version, previous, previous_waiting, previous_colors, previous_outputs, identity, tick
        if tick % 5 == 0:
            outputs = output_layout()
            if outputs is not None and outputs != previous_outputs:
                emit(type="outputs", outputs=outputs)
                previous_outputs = outputs
        tick += 1
        colors = theme_colors()
        if colors != previous_colors:
            emit(type="theme", colors=colors)
            previous_colors = colors
        active = []
        waiting = []
        try:
            info = DATABASE.stat()
            database_identity = (info.st_dev, info.st_ino)
            if database is None or identity != database_identity:
                if database is not None:
                    database.close()
                database = None
                database = sqlite3.connect(DATABASE.as_uri() + "?mode=ro", uri=True, timeout=0.25)
                identity = database_identity
                version = None
            current_version = database.execute("PRAGMA data_version").fetchone()[0]
            if current_version == version:
                return GLib.SOURCE_CONTINUE
            active = [
                {"threadId": thread_id, "title": title[:140]}
                for thread_id, title in database.execute(ACTIVE_THREADS)
            ]
            waiting = [
                {"threadId": thread_id, "title": title[:140], "needsReply": bool(needs_reply)}
                for thread_id, title, needs_reply in database.execute(WAITING_THREADS)
            ]
            version = current_version
        except (OSError, sqlite3.Error):
            if database is not None:
                database.close()
                database = None
        if active != previous:
            emit(type="activity", working=bool(active), threads=active)
            previous = active
        if waiting != previous_waiting:
            emit(type="waiting", threads=waiting)
            previous_waiting = waiting
        return GLib.SOURCE_CONTINUE

    update()
    GLib.timeout_add(1500, update)
    GLib.MainLoop().run()


if __name__ == "__main__":
    if sys.argv[1:] == ["focus"]:
        focus_t3()
    elif len(sys.argv) == 3 and sys.argv[1] == "open-thread":
        open_thread(sys.argv[2])
    else:
        watch()
