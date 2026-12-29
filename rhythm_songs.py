#!/usr/bin/env python3
"""Song library and lightweight synthesized beat generator for t3clawd rhythm modes."""

import json
import math
import os
from pathlib import Path
import struct
import subprocess
import sys
import wave

AUDIO_EXTS = {".mp3", ".wav", ".ogg", ".flac", ".m4a", ".opus"}
SONGS_DIR = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local" / "share")) / "t3clawd" / "songs"
BUILTIN_DIR = SONGS_DIR / "builtin"

BUILTINS = [
    {"id": "pulse-120", "title": "Pulse 120", "bpm": 120, "bars": 16, "style": "pulse"},
    {"id": "arcade-140", "title": "Arcade 140", "bpm": 140, "bars": 20, "style": "arcade"},
    {"id": "turbo-170", "title": "Turbo 170", "bpm": 170, "bars": 24, "style": "turbo"},
]


def _clamp(value):
    return max(-32767, min(32767, int(value * 32767)))


def _synth_track(path, bpm, bars, style):
    sr = 22050
    beat_sec = 60.0 / bpm
    total_beats = bars * 4
    total_samples = int(total_beats * beat_sec * sr)
    buf = [0.0] * total_samples

    if style == "pulse":
        bass_notes = [110.0, 110.0, 130.81, 146.83]
        lead_notes = [440.0, 523.25, 659.25, 587.33, 440.0, 392.0, 523.25, 493.88]
    elif style == "arcade":
        bass_notes = [130.81, 164.81, 196.0, 146.83]
        lead_notes = [523.25, 659.25, 783.99, 659.25, 587.33, 698.46, 880.0, 783.99]
    else:
        bass_notes = [146.83, 146.83, 174.61, 196.0]
        lead_notes = [587.33, 739.99, 880.0, 739.99, 659.25, 880.0, 987.77, 880.0]

    # Simple deterministic noise for snare/hat
    seed = 1234567
    def noise():
        nonlocal seed
        seed = (1103515245 * seed + 12345) & 0x7FFFFFFF
        return (seed / 0x3FFFFFFF) - 1.0

    for beat in range(total_beats):
        start = int(beat * beat_sec * sr)
        # Kick on every beat (stronger on 0, 2)
        kick_len = min(int(0.16 * sr), total_samples - start)
        for i in range(kick_len):
            t = i / sr
            freq = 145.0 * math.exp(-t * 22.0) + 42.0
            env = math.exp(-t * 16.0) * (0.48 if beat % 2 == 0 else 0.34)
            buf[start + i] += math.sin(2.0 * math.pi * freq * t) * env

        # Snare on beats 1 and 3
        if beat % 2 == 1:
            snare_len = min(int(0.11 * sr), total_samples - start)
            for i in range(snare_len):
                t = i / sr
                env = math.exp(-t * 24.0) * 0.20
                buf[start + i] += noise() * env

        # Hi-hat on off-beats
        hat_start = start + int(0.5 * beat_sec * sr)
        hat_len = min(int(0.045 * sr), max(0, total_samples - hat_start))
        for i in range(hat_len):
            t = i / sr
            env = math.exp(-t * 55.0) * 0.11
            buf[hat_start + i] += noise() * env

        # Bass note per beat
        b_freq = bass_notes[(beat // 4) % len(bass_notes)]
        bass_len = min(int(beat_sec * 0.85 * sr), total_samples - start)
        for i in range(bass_len):
            t = i / sr
            env = math.exp(-t * 5.0) * 0.18
            wave_val = math.sin(2.0 * math.pi * b_freq * t) + 0.3 * math.sin(4.0 * math.pi * b_freq * t)
            buf[start + i] += wave_val * env

        # Melody eighth notes
        for sub in range(2):
            idx = beat * 2 + sub
            if style == "pulse" and sub == 1 and beat % 2 == 0:
                continue
            l_start = start + int(sub * 0.5 * beat_sec * sr)
            l_freq = lead_notes[idx % len(lead_notes)]
            l_len = min(int(beat_sec * 0.42 * sr), max(0, total_samples - l_start))
            for i in range(l_len):
                t = i / sr
                env = math.exp(-t * 10.0) * 0.14
                # Soft square-ish chiptune harmonic
                s = math.sin(2.0 * math.pi * l_freq * t)
                if style != "pulse":
                    s = 0.7 * s + 0.3 * (1.0 if s >= 0 else -1.0)
                buf[l_start + i] += s * env

    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = struct.pack("<" + "h" * total_samples, *(_clamp(s) for s in buf))
        wf.writeframes(frames)


def ensure_builtins():
    BUILTIN_DIR.mkdir(parents=True, exist_ok=True)
    for track in BUILTINS:
        out = BUILTIN_DIR / f"{track['id']}.wav"
        if not out.exists():
            _synth_track(out, track["bpm"], track["bars"], track["style"])


def list_songs():
    ensure_builtins()
    songs = []
    for track in BUILTINS:
        path = BUILTIN_DIR / f"{track['id']}.wav"
        songs.append({
            "id": track["id"],
            "title": track["title"],
            "path": str(path),
            "bpm": track["bpm"],
            "duration": round((track["bars"] * 4 * 60.0) / track["bpm"], 1),
            "builtin": True,
        })
    for item in sorted(SONGS_DIR.iterdir(), key=lambda p: p.name.lower()):
        if not item.is_file() or item.suffix.lower() not in AUDIO_EXTS:
            continue
        songs.append({
            "id": "custom:" + item.name,
            "title": item.stem[:32],
            "path": str(item),
            "bpm": 128,
            "duration": 0,
            "builtin": False,
        })
    return songs


def open_folder():
    ensure_builtins()
    subprocess.Popen(["gio", "open", str(SONGS_DIR)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "list"
    if cmd == "list":
        print(json.dumps(list_songs(), ensure_ascii=False))
    elif cmd == "open-folder":
        open_folder()
    elif cmd == "path":
        ensure_builtins()
        print(str(SONGS_DIR))
