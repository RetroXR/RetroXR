#!/usr/bin/env python3
"""Cut the PC's recorded sounds (RetroXR/Audio/pc/) out of four long clips.

    python Tools/audio/cut_pc_sounds.py <clips dir> [--out RetroXR/Audio/pc]

The clips (provenance in RetroXR/Audio/LICENSE-audio.txt): an old desktop PC booting (126 s), a mouse clicking (29 s),
a keyboard typing (10 s) and a computer's hum (23 s). Every cut time below was read off the clips' spectrograms and
envelopes, then checked by drawing the cut again; they are named in one table so a better take is a one-line change.

Needs ffmpeg and numpy. Writes mono 44.1 kHz 16-bit WAVs, and `fan.ogg` (a seamless loop, Vorbis).
"""
import argparse
import subprocess
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100
FAN_RMS = 0.09

CLIPS = {
    "boot": "freesound_community-old-desktop-pc-booting-24280.mp3",
    "mouse": "voicebosch-mouse-click-198485.mp3",
    "keys": "matthewvakaliuk73627-computer-keyboard-typing-290582.mp3",
    "hum": "freesound_community-computer-hum-78343.mp3",
}

# name: (clip, start s, end s, high-pass Hz or 0, peak 0..1). The boot clip sits on a constant hum (100-230 Hz and its lines), so
# its cuts are high-passed above it. The start is the onset of the sound, the end is trimmed to where the envelope has fallen.
CUTS = {
    # the BIOS speaker: one 880 Hz beep with its odd harmonics, 7.24-7.35 s of the boot clip
    "beep": ("boot", 7.235, 7.375, 500, 0.35),
    # the floppy drive's stepper "tune" and read, 10.2-11.1 s
    "floppy": ("boot", 10.15, 11.20, 260, 0.75),
    # mouse button, the first click of the clip: 0.60 is the press, 0.70 the release
    "mouse_down": ("mouse", 0.585, 0.670, 80, 0.8),
    "mouse_up": ("mouse", 0.688, 0.780, 80, 0.7),
    # keys: an ordinary key (1.70 s) and the space bar (3.31 s, the loudest and lowest of the clip)
    "key": ("keys", 1.685, 1.775, 80, 0.7),
    "space": ("keys", 3.295, 3.420, 80, 0.8),
}


def decode(path: Path, hp: float = 0.0, t0: float = 0.0, t1: float = 0.0) -> np.ndarray:
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y"]
    if t1 > t0:
        cmd += ["-ss", f"{t0:.4f}", "-t", f"{t1 - t0:.4f}"]
    cmd += ["-i", str(path), "-ac", "1", "-ar", str(SR)]
    if hp:
        cmd += ["-af", f"highpass=f={hp:.0f}"]
    cmd += ["-f", "s16le", "-"]
    raw = subprocess.run(cmd, check=True, capture_output=True).stdout
    return np.frombuffer(raw, dtype=np.int16).astype(np.float64) / 32768.0


def finish(x: np.ndarray, peak: float) -> np.ndarray:
    fade = int(0.003 * SR)
    x = x - x.mean()
    x[:fade] *= np.linspace(0, 1, fade)
    tail = min(len(x), int(0.012 * SR))
    x[-tail:] *= np.linspace(1, 0, tail)
    m = np.abs(x).max()
    return x * (peak / m) if m > 0 else x


def write_wav(path: Path, x: np.ndarray) -> None:
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("clips")
    ap.add_argument("--out", default="RetroXR/Audio/pc")
    a = ap.parse_args()
    src, out = Path(a.clips), Path(a.out)
    out.mkdir(parents=True, exist_ok=True)
    for name, (clip, t0, t1, hp, peak) in CUTS.items():
        x = finish(decode(src / CLIPS[clip], hp, t0, t1), peak)
        write_wav(out / f"{name}.wav", x)
        print(f"{name}: {len(x) / SR * 1000:.0f} ms")
    # The fan: a seamless loop. b = the hum from 10 s on, a = the first 10 s; b cross-faded into a for 1 s ends where b begins
    # (both at 10 s of the clip), so the loop point is continuous.
    hum = src / CLIPS["hum"]
    tmp = out / "_fan_tmp.wav"
    cmd = ["ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
           "-ss", "10", "-t", "10", "-i", str(hum), "-ss", "0", "-t", "10", "-i", str(hum),
           "-filter_complex", "[0][1]acrossfade=d=1:c1=tri:c2=tri,aformat=sample_rates=44100:channel_layouts=mono",
           str(tmp)]
    subprocess.run(cmd, check=True)
    # The recording is quiet (-29 dBFS RMS); bring it to the level of the synthesised fan it replaces (PcSfx.FAN_DB is set for that).
    gain = FAN_RMS / float(np.sqrt(np.mean(decode(tmp) ** 2)))
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(tmp), "-af", f"volume={gain:.3f},alimiter=limit=0.9",
                    "-c:a", "libvorbis", "-q:a", "3", str(out / "fan.ogg")], check=True)
    tmp.unlink()
    print("fan: loop written")
    return 0


if __name__ == "__main__":
    sys.exit(main())
