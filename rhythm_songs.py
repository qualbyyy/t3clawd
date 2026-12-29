#!/usr/bin/env python3
"""Local custom song library helper for t3clawd rhythm modes."""

import json
import os
from pathlib import Path
import subprocess
import sys

AUDIO_EXTS = {".mp3", ".wav", ".ogg", ".flac", ".m4a", ".opus"}
SONGS_DIR = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "t3clawd" / "songs"


def probe_duration(path):
    try:
        out = subprocess.check_output(
            [
                "ffprobe", "-v", "error",
                "-show_entries", "format=duration",
                "-of", "default=noprint_wrappers=1:nokey=1",
                str(path),
            ],
            timeout=1.5,
            stderr=subprocess.DEVNULL,
            text=True,
        ).strip()
        return round(float(out), 1)
    except (OSError, ValueError, subprocess.SubprocessError):
        return 0.0


def list_songs():
    SONGS_DIR.mkdir(parents=True, exist_ok=True)
    songs = []
    for item in sorted(SONGS_DIR.iterdir(), key=lambda p: p.name.lower()):
        if not item.is_file() or item.suffix.lower() not in AUDIO_EXTS:
            continue
        songs.append({
            "id": "custom:" + item.name,
            "title": item.stem[:32],
            "path": str(item),
            "duration": probe_duration(item),
            "builtin": False,
        })
    return songs


def open_folder():
    SONGS_DIR.mkdir(parents=True, exist_ok=True)
    subprocess.Popen(["gio", "open", str(SONGS_DIR)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        print(json.dumps(list_songs(), ensure_ascii=False))
    elif cmd == "open-folder":
        open_folder()
    elif cmd == "path":
        SONGS_DIR.mkdir(parents=True, exist_ok=True)
        print(str(SONGS_DIR))
