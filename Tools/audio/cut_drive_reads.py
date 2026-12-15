"""Build the three drive voices from the supplied MP3s. Usage: python3 cut_drive_reads.py SOURCE_DIR"""
import array
import math
from pathlib import Path
import subprocess
import sys
import wave

RATE = 24000
OUT = Path(__file__).resolve().parents[2] / "RetroXR/Audio/pc"
# Source basename, high-pass Hz, attack start, loop start/end, release start/end.
# CD never spins down in the recording. Reverse its rising motor for the release.
CUTS = {
    "cd": ("cd", 75, 6.36, 7.24, 11.74, 7.32, 6.57),
    "floppy": ("floppy", 110, 1.28, 1.68, 6.87, 13.27, 14.08),
    "hdd": ("hard", 280, 12.22, 12.46, 15.92, 23.29, 23.78),
}


def write(name, samples, gain):
    with wave.open(str(OUT / (name + ".wav")), "wb") as file:
        file.setparams((1, 2, RATE, 0, "NONE", "NONE"))
        file.writeframes(array.array("h", (round(x * gain) for x in samples)).tobytes())


def cut(folder, name, source, highpass, attack, loop, end, release, stop):
    data = array.array("h", subprocess.check_output([
        "ffmpeg", "-v", "error", "-i", str(folder / (source + "_drive.mp3")),
        "-af", f"highpass=f={highpass}", "-ar", str(RATE), "-ac", "1", "-f", "s16le", "-"
    ]))
    a, b, c, d, e = (round(t * RATE) for t in (attack, loop, end, release, stop))
    body = list(data[a:c])
    tail = list(data[d:e:1 if e > d else -1])
    # Equal-power splice into the samples immediately preceding the loop point.
    n = round(0.06 * RATE)
    for i in range(n):
        phase = i / (n - 1) * math.pi / 2
        body[i - n] = body[i - n] * math.cos(phase) + data[b - n + i] * math.sin(phase)
    for i in range(120):
        body[i] *= i / 120
        tail[i] *= i / 120
    for i in range(len(tail)):
        tail[i] *= (1 - i / len(tail)) ** 1.3
    rms = math.sqrt(sum(x * x for x in body) / len(body))
    gain = min(29500 / max(map(abs, body + tail)), 3000 / rms)
    write(name + "_read", body, gain)
    write(name + "_end", tail, gain)
    print(name, "loop frames", b - a, len(body), "gain", round(gain, 2))


if __name__ == "__main__":
    for key, args in CUTS.items():
        cut(Path(sys.argv[1]), key, *args)
