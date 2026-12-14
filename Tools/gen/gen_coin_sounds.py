"""Render RetroXR's coin bank with python Tools/gen/gen_coin_sounds.py (NumPy, SciPy).

See coin_recordings/README.md for the CC0 sources. Cut times are in seconds
relative to those trimmed WAVs. Preserve the Godot import sidecars for PCM
and forward looping. TAKES in coin_audio.gd mirrors the counts here.
"""
import argparse
from functools import cache
from pathlib import Path
import wave

import numpy as np
from scipy import signal

ROOT = Path(__file__).resolve().parents[2]
SR = 48000
# Family: takes, seconds, peak ceiling. The reel plays take 1 in this order.
BANK = {
    'flat': (5, .22, .73), 'edge': (5, .42, .78), 'roll': (3, 1.37, .41),
    'wobble': (4, .49, .55), 'slide': (3, 1.13, .36), 'clink': (6, .25, .68),
    'bucket': (4, .29, .67), 'shift': (4, 1.91, .58), 'shake': (4, 1.67, .7),
    'pour': (3, .55, .64), 'tray': (4, .38, .72),
    'slot': (4, .16, .58), 'box': (3, .32, .68), 'return': (3, .49, .76),
}
LOOPS = {'roll', 'slide', 'shift', 'shake'}
WOOD, FLOOR, ROLL, SPIN = 776504, 265011, 329031, 467191
CLINK, HAND, SPILL = 847340, 847351, 184372
JAR_A, JAR_B, JAR_C = 533780, 533781, 591596
SLOT, RETURN = 637368, 384700
# End before the next bounce. Physics schedules each subsequent impact.
STRIKES = [(.304, .405), (3.377, 3.451), (7.132, 7.219),
           (11.846, 11.928), (14.353, 14.416)]


@cache
def recording(source):
    with wave.open(str(Path(__file__).with_name('coin_recordings') / f'{source}.wav')) as f:
        assert (f.getnchannels(), f.getsampwidth(), f.getframerate()) == (1, 2, SR)
        return np.frombuffer(f.readframes(f.getnframes()), '<i2') / 32768.


def band(x, low, high):
    sos = signal.butter(3, [low, high], 'bandpass', fs=SR, output='sos')
    return signal.sosfiltfilt(sos, x)


def unit(x):
    return x / np.max(np.abs(x))


def cut(source, start, end, rate=1., high=12500, low=120):
    x = recording(source)[round(start*SR):round(end*SR)]
    # Reject rumble and temper the sharp 12-16 kHz ring before changing speed.
    x = band(x, low, min(high, 18000 / rate))
    if rate != 1.:
        x = signal.resample_poly(x, 100, round(rate*100))
    if source in (JAR_A, JAR_B, JAR_C):
        # Keep the ticks but reduce the sustained glass note.
        for hz in (7300, 9100):
            b, a = signal.iirnotch(hz * rate, 3.5, fs=SR)
            x = signal.filtfilt(b, a, x)
    return unit(x)


def fade(x, attack, release):
    a = min(round(attack*SR), len(x)//2)
    b = min(round(release*SR), len(x)//2)
    x[:a] *= np.sin(np.linspace(0, np.pi/2, a))**2
    x[-b:] *= np.cos(np.linspace(0, np.pi/2, b))**2
    return x


def container(kind, rate):
    # Add the short hollow response of the cup or steel tray to the real strike.
    modes = ([(410, .65, .018), (710, .39, .013), (1130, .40, .011), (2070, .15, .008)]
             if kind == 'bucket' else
             [(348, .35, .021), (758, .45, .030), (1314, .31, .027), (1860, .35, .021)])
    t = np.arange(round(.18*SR)) / SR
    return unit(sum(amp*np.sin(2*np.pi*hz*rate*t)*np.exp(-t/tau) for hz, amp, tau in modes))


def render(name, take, duration, peak):
    i = take - 1
    rng = np.random.default_rng(11277 + 101 * list(BANK).index(name) + take)
    n = round(duration*SR)
    # Render past the seam, then overlap the head with the continuation.
    overlap = round(.085*SR) if name in LOOPS else 0
    mix = np.zeros(n + overlap)
    rate = [1., .93, 1.06, .97, 1.03, .89][i]

    def put(x, at=0., gain=1., attack=.0008, release=.012):
        offset = round(at*SR)
        tail = mix[offset:offset+len(x)]
        tail += gain * fade(x[:len(tail)].copy(), attack, release)

    def wood(index, speed=1.):
        return cut(WOOD, *STRIKES[index % len(STRIKES)], speed)

    if name == 'flat':
        put(wood(i, rate))
        put(cut(FLOOR, .768, .902, rate, 6800), .001, .29)
    elif name == 'edge':
        put(cut(FLOOR, .428, .732, .82*rate, 10200), gain=.85, release=.065)
        put(wood(i+2, 1.07*rate), gain=.65)
    elif name == 'roll':
        # Continuous edge motion between the initial strike and the final flop.
        start = [1.16, 1.32, 1.44][i]
        put(cut(ROLL, start, 2.59, [.94, .84, .77][i], 7100), release=.002)
        for j, pos in enumerate([.53, .31, 1.04]):
            put(cut(WOOD, 7.52, 7.91, .86 + .07*j, 3900), pos, .27, .025, .045)
    elif name == 'wobble':
        # Keep the acceleration and decaying rattle of the end of a real spin.
        end = [2.66, 2.635, 2.615, 2.59][i]
        put(cut(SPIN, end - .385*rate, end + .035, rate, 9800), attack=.016)
        put(wood(i, rate), .384, .68)
    elif name == 'slide':
        # Continuous friction under short grains of actual low rolling contact.
        noise = band(rng.normal(size=len(mix)), 550, 6300)
        put(unit(noise), gain=.64, release=.002)
        for t in np.arange(0., duration, .078):
            start = rng.uniform(7.53, 7.745)
            put(cut(WOOD, start, start+.145, rng.uniform(.78, 1.24), 6200),
                t, rng.uniform(.17, .38), .035, .05)
    elif name == 'clink':
        put(cut(CLINK, .017, .18, rate*.81, 10700), release=.045)
        put(cut(HAND, .05 + .009*i, .213, rate, 9300), .004, .49, .003)
        put(wood(i, 1.16), .001, .38)
    elif name in ('bucket', 'tray'):
        put(wood(i, rate), gain=.6)
        put(container(name, rate), .003, .52)
        if name == 'bucket':
            put(cut(CLINK, .017, .084, .8*rate, 8200), gain=.65)
        else:
            put(cut(SLOT, [.013, .049, .128, .625][i],
                    [.049, .12, .21, .72][i], .9*rate), gain=.85)
    elif name == 'shift':
        # Separate short bursts leave air between shifts of the pile.
        for j, t in enumerate(np.arange(.018, duration, .245)):
            source = [JAR_B, HAND, JAR_C, JAR_A][(i+j) % 4]
            start = .012 if source == HAND else rng.uniform(.82, 2.37)
            put(cut(source, start, start+.154, rng.uniform(.74, .94), 9600),
                t+rng.uniform(0, .052), rng.uniform(.35, 1.), .009, .038)
    elif name == 'shake':
        source, start = [(JAR_A, .37), (JAR_B, 1.02), (JAR_C, .78), (JAR_B, .29)][i]
        put(cut(source, start, start+1.85, .86*rate, 9800), release=.002)
        put(cut(SPILL, .78, 2.65, .92*rate, 5000), gain=.31, release=.002)
    elif name == 'pour':
        start = [.725, 1.366, 2.30][i]
        put(cut(SPILL, start, start+.63, rate, 10400), attack=.006, release=.13)
        put(cut(HAND, .016, .29, .91*rate), .019, .48)
    elif name == 'slot':
        # Allow roughly 80 ms for the mouth-to-slot animation.
        source, start, end = [(SLOT, .012, .164), (RETURN, .105, .265),
                              (SLOT, .514, .693), (RETURN, .718, .896)][i]
        put(cut(source, start, end, rate, 11500))
    elif name == 'box':
        start = [.902, 1.223, 1.538][i]
        mechanism = cut(SLOT, start, start+.32, rate*.9, 3800)
        mechanism *= np.exp(-np.arange(len(mechanism)) / (.18*SR))
        put(mechanism, release=.045)
        put(container('tray', rate*.65), .008, .46)
        put(cut(CLINK, .017, .18, rate*.8, 6500), .034, .23)
    elif name == 'return':
        # The last heavy strike in the return recording hits the cup at 220 ms.
        start = [.72, .797, .838][i]
        put(cut(RETURN, start, start+.245, rate, 10400), gain=.61, release=.03)
        put(cut(RETURN, 1.236, 1.523, rate, 11300), .215, release=.044)
    else:
        raise ValueError(name)

    if overlap:
        phase = np.linspace(0, np.pi/2, overlap)
        mix[:overlap] = mix[:overlap]*np.sin(phase) + mix[n:]*np.cos(phase)
        # Rotate the continuous loop to put its seam at a quiet crossing.
        mix = mix[:n]
        seam = np.argmin(np.abs(mix) + np.abs(np.roll(mix, 1)))
        mix = np.roll(mix, -seam)
    else:
        fade(mix, .0003, .012)

    # Aim for consistent energy across variations while retaining transient
    # headroom. Short strikes are deliberately quieter than a whole spill.
    target_db = {'flat': -29, 'edge': -26, 'roll': -27, 'wobble': -26,
                 'slide': -25, 'clink': -26, 'bucket': -27, 'shift': -28,
                 'shake': -23, 'pour': -23, 'tray': -26, 'slot': -23,
                 'box': -23, 'return': -22}[name]
    x = unit(mix)
    target = 10**(target_db/20)
    for drive in (1., 1.5, 2., 2.5):
        y = peak * unit(np.tanh(drive*x))
        rms = np.sqrt(np.mean(y*y))
        if rms >= target:
            return y * target / rms
    return y


def save(path, x):
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), 'wb') as f:
        f.setparams((1, 2, SR, 0, 'NONE', ''))
        f.writeframes(np.round(x*32767).astype('<i2').tobytes())


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--out', type=Path, default=ROOT/'RetroXR/Audio/coins')
    parser.add_argument('--preview', type=Path, default=ROOT/'build_out/coin_audition.wav')
    args = parser.parse_args()
    reel = []
    for name, (count, duration, peak) in BANK.items():
        for take in range(1, count+1):
            x = render(name, take, duration, peak)
            save(args.out/f'{name}_{take:02}.wav', x)
            if take == 1:
                if name in LOOPS:
                    fade(x, .02, .08)
                reel.extend([x, np.zeros(round(.32*SR))])
    save(args.preview, np.concatenate(reel))
