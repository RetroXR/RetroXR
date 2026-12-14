"""Synthesize R.O.B. gear drives and gyro spinner in mono 48 kHz PCM.

Targets were MEASURED from a third-party video that is not shipped.
No recording is needed for synthesis or verification. Optional --compare
reads reference clips only for plotting. --verify alone tests existing files.

    python Tools/gen/gen_rob_motor_sounds.py --generate --verify --demo
"""
import argparse
import itertools
import pathlib
import wave

import numpy as np
from scipy import signal
from scipy.ndimage import uniform_filter1d

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / "RetroXR/Audio/rob"
SR = 48000
MS = 48
EDGES = np.geomspace(100, 15000, 25)
CENTERS = np.sqrt(EDGES[1:] * EDGES[:-1])
# Mean of plateau Welch levels (dB/Hz), trimmed 450 ms front, 600 ms back.
REF = {
    "turn": [-77,-69.7,-61.3,-70.4,-76.2,-70.3,-69.2,-69.7,-68.8,-64.4,-67.2,-69.1,
             -65.7,-65.2,-68.2,-63.1,-61,-64.7,-62.6,-63.6,-65.5,-67.6,-78.2,-81.7],
    "lift": [-79.6,-74.6,-67.8,-68,-78.8,-78.2,-75,-70.2,-64.5,-71.9,-73.6,-68,
             -62.2,-63.3,-63.4,-63.1,-56.5,-56.8,-57.8,-58,-59.2,-61.9,-70.3,-76.1],
    "lift_loaded": [-75.5,-66.9,-55.1,-65.9,-76.2,-77.1,-75.1,-68.6,-56.1,-56.7,-69.6,-68.7,
                    -61.2,-65.1,-58.5,-61.2,-54.5,-52.7,-56.7,-58.7,-57.5,-61.5,-69.2,-75.6],
    "arm": [-80.1,-74.5,-68.8,-72.5,-78.4,-76.1,-69.1,-71.1,-67.5,-71.8,-72.6,-69.4,
            -66.1,-67,-63.9,-62.3,-58.3,-55.8,-54.8,-58.5,-61.4,-62.3,-73.8,-80.2],
}
# Brightness, chatter, onset, relative RMS, resonances.
DRIVES = {
    "turn": (1, 4.75, -5, -5.8, [162, 407, 648, 1440]),
    "lift": (11, 3, -7, 0, [184, 448, 580, 642, 1410]),
    "lift_loaded": (3, 2.3, -7, -.6, [173, 421, 545, 604, 1325]),
    "arm": (12.5, 2.5, -7, .2, [181, 369, 553, 1250]),
}


def db(power):
    return 10 * np.log10(power + 1e-20)


def gain(level):
    return 10 ** (np.asarray(level) / 20)


def level(x):
    return db(np.mean(x*x))


def spectrum(x):
    f, p = signal.welch(x, SR, nperseg=8192)

    def band(a, b):
        return db(p[(f >= a) & (f < b)].mean())

    return np.array(list(map(band, EDGES, EDGES[1:]))), band(2500, 10000), band(100, 1000)


def wobble(x):
    env = db(np.mean(x.reshape(-1, 480)**2, axis=1))
    return np.std(env - uniform_filter1d(env, 50, mode="wrap"))


def blend(x, y):
    a = np.linspace(0, np.pi/2, len(x))
    return x*np.cos(a) + y*np.sin(a)


def join_edges(start, loop, stop):
    # Even reflection about a half-sample gives a zero-slope join and
    # identical local spectral magnitudes. Blend out over the next 15 ms.
    n, m = 20*MS, 15*MS
    loop[-n-m:-n] = blend(loop[-n-m:-n], loop[n:n+m][::-1])
    loop[-n:] = loop[:n][::-1]
    start[-n-m:-n] = blend(start[-n-m:-n], loop[-n-m:-n])
    start[-n:] = loop[-n:]
    stop[n:n+m] = blend(loop[n:n+m], stop[n:n+m])
    stop[:n] = loop[:n]
    return start, loop, stop


def drive(name, take):
    bright, shake, onset, volume, lines = DRIVES[name]
    rng = np.random.default_rng(8200 + 10*list(DRIVES).index(name) + take)
    speed = [1, .978, 1.024][take-1]
    n = 2*SR
    t = np.arange(n)/SR
    freq = np.fft.rfftfreq(n, 1/SR)
    target = np.array(REF[name])
    # Accentuate housing resonances that distinguish the two bright drives.
    contrast = np.subtract(REF["lift"], REF["arm"])
    target += {"lift": .38, "arm": -.38}.get(name, 0)*contrast
    target += rng.normal(0, .65, len(target))

    def filter_curve(values, absolute=False):
        ends = [-110, -98, -115] if absolute else [values[0], values[-1], values[-1]]
        return gain(np.interp(freq, np.r_[30, CENTERS, 18500, 24000],
                              np.r_[ends[0], values, ends[1:]]))

    # Brush hiss, resonant plastic, and speed-modulated gear lines.
    noise = np.fft.irfft(np.fft.rfft(rng.normal(size=n))*filter_curve(target, True))
    peaks = {"turn": (2900,3334,4950,7770), "lift": (3258,4189,5440),
             "lift_loaded": (3590,4210,5100), "arm": (4178,5080,5300)}
    resonances = sum(np.exp(-.5*((freq-h*speed)/115)**2) for h in peaks[name])
    noise = np.fft.irfft(np.fft.rfft(noise)*gain(5*resonances))
    noise /= noise.std()
    flutter = .008*np.sin(2*np.pi*7*t) + .005*np.sin(2*np.pi*19*t)
    phase = np.cumsum(1 + flutter)/SR
    phases = rng.uniform(0, 2*np.pi, len(lines))

    def tones(clock):
        return sum(amp*np.sin(2*np.pi*round(hz*speed*2)/2*clock + phi)
                   for hz, phi, amp in zip(lines, phases, [.085,.045,.09,.07,.045]))

    mesh = lines[0]*speed/6
    noise *= 1 + .24*np.sin(2*np.pi*mesh*phase) + .13*np.sin(2*np.pi*lines[0]*phase)
    raw = np.fft.rfft(noise + tones(phase))
    # Several incommensurate rates and random tooth loads, without a
    # once-per-revolution accent. Keep a short stable region at the cut.
    chatter = sum(np.sin(2*np.pi*k*t + rng.uniform(0, 6.28))
                  for k in rng.choice(np.arange(7, 64), 17, replace=False))
    chatter = np.tanh(chatter/3)
    chatter *= np.clip((np.minimum(t, 2-t)-.035)/.04, 0, 1)
    chatter /= chatter.std()
    amount = shake
    # Smooth equalization corrects for band leakage and AM sidebands.
    for _ in range(6):
        body = np.fft.irfft(raw)
        loop = body*gain(amount*chatter)
        shape, high, low = spectrum(loop)
        correction = target - shape
        correction -= correction.mean()
        raw *= filter_curve(.76*correction)
        amount *= shake/wobble(loop)
    raw *= filter_curve(np.clip((CENTERS-1000)/1500, 0, 1)*(bright-high+low))
    body = np.fft.irfft(raw)
    loop = body*gain(amount*chatter)
    # Compensate mean energy of modulation at the neutral seam.
    loop *= gain((level(loop)-level(body))*np.clip(1-(np.minimum(t, 2-t)-.035)/.04, 0, 1))
    body *= gain(level(loop)-level(body))

    def transient(ms, contour, rising):
        u = np.arange(ms*MS)/SR
        ramp = np.clip(u/.055 if rising else (.35-u)/.26, 0, 1)
        clock = np.cumsum(.43 + .57*ramp)/SR
        position = np.cumsum(.60 + .40*ramp) + (SR if rising else SR//2)
        # Cubic interpolation of our synthetic texture as the gears slow.
        i = position.astype(int)
        d = position - i
        p, q, r, s = (body[i+j] for j in (-1, 0, 1, 2))
        bed = q + .5*d*(r-p + d*(2*p-5*q+4*r-s + d*(3*(q-r)+s-p)))
        bed += body.std()*1.6*tones(clock)*(1-ramp**4)
        env = np.interp(u, np.arange(0, ms+1, 50)/1000, contour)
        fade = np.clip((u if rising else .35-u)/(.004 if rising else .022), 0, 1)
        return bed*gain(env)*fade

    attack = [-15,-9,onset,-1.6,0,0] if name == "turn" else [-23,-16,onset,-4.6,-2,0]
    start = transient(250, attack, True)
    stop = transient(350, [0,0,-1,-4,-11,-16,-18,-21], False)
    parts = join_edges(start, loop, stop)
    return tuple(x*gain(volume-level(loop)) for x in parts)


def spinner(arm_high):
    rng = np.random.default_rng(623)
    parts = []
    for duration, begin, end in [(10,52,73), (2,77,77), (13,82,46)]:
        t = np.arange(duration*SR)/SR
        hz = np.linspace(begin, end, len(t)) + .13*np.sin(2*np.pi*3*t)
        if duration == 10:
            hz += 4*np.clip((t-9.8)/.2, 0, 1)
        if duration == 13:
            hz -= 5*np.clip(1-t/.2, 0, 1)
        phase = 2*np.pi*np.cumsum(hz)/SR
        # The top excites a low comb over a thinner brush sound.
        comb = sum(np.cos(k*phase + rng.random()*6.28) / (1+(k/5)**1.55)
                   for k in range(1, 21))
        f = np.fft.rfftfreq(len(t), 1/SR)
        color = np.interp(f, [0,100,400,1500,3400,6000,10000,13500,19000,24000],
                         [-50,-10,-12,-9,0,-3,-8,-23,-45,-65])
        hiss = np.fft.irfft(np.fft.rfft(rng.normal(size=len(t)))*gain(color))
        hiss *= 1 + .19*np.cos(phase)
        x = comb + .78*hiss/hiss.std()
        x *= gain(arm_high - 8 - spectrum(x)[1])
        if duration == 10:
            x *= np.clip(t/.12, 0, 1)*(.65+.35*t/10)
        elif duration == 13:
            x *= np.clip((13-t)/.32, 0, 1)*(1-.55*t/13)
        parts.append(x)
    return join_edges(*parts)


def write(path, x):
    assert np.max(abs(x)) < 1
    with wave.open(str(path), "wb") as stream:
        stream.setparams((1, 2, SR, 0, "NONE", "NONE"))
        stream.writeframes(np.rint(x*32767).astype("<i2").tobytes())


def read(path):
    with wave.open(str(path), "rb") as stream:
        if stream.getparams()[:3] != (1, 2, SR):
            raise ValueError(f"Expected mono PCM16 at 48 kHz: {path}")
        return np.frombuffer(stream.readframes(stream.getnframes()), "<i2")/32767.


def banks():
    for name in DRIVES:
        for take in range(1, 4):
            yield name, take
    yield "spinner", 1


def paths(out, name, take):
    parts = ("spinup","loop","rundown") if name == "spinner" else ("start","loop","stop")
    return [out / f"rob_{name}_{part}_{take:02}.wav" for part in parts]


def generate(out):
    out.mkdir(parents=True, exist_ok=True)
    files = {}
    for name, take in banks():
        if name == "spinner":
            parts = spinner(spectrum(files[out / "rob_arm_loop_01.wav"])[1])
        else:
            parts = drive(name, take)
        files.update(zip(paths(out, name, take), parts))
    scale = gain(-3)/max(np.max(abs(x)) for x in files.values())
    for path, data in files.items():
        write(path, data*scale)
        print(f"{path.name:32s} {len(data)/SR:6.2f} s")


def distance(x, y):
    return np.std(np.subtract(x, y))


def seam(x, y):
    a, b = x[-960:], y[:960]
    # Symmetric Hann, 6 octave-like bands, absolute dB step.
    def bands(z):
        power = abs(np.fft.rfft(z*np.hanning(len(z))))**2
        return db(np.array([p.sum() for p in np.split(power[2:300], [6,18,38,78,158])]))
    return abs(level(a)-level(b)), max(abs(bands(a)-bands(b)))


def spacing(x):
    mag = abs(np.fft.rfft(x*np.hanning(len(x)), SR*4))[120:6000]
    ac = signal.correlate(mag, mag, mode="full")[len(mag)-1:]
    return (160+np.argmax(ac[160:361]))/4


def verify(out):
    failed = []

    def check(label, measured, target, tolerance):
        ok = np.all(np.abs(np.subtract(measured, target)) <= tolerance)
        if not ok:
            failed.append(label)
        print(f"{'PASS' if ok else 'FAIL'} {label:32s} {np.atleast_1d(measured).round(2)}"
              f"  ref {np.atleast_1d(target)} +/- {tolerance}")

    shapes = {}
    levels = {}
    for name, take in banks():
        a, x, b = map(read, paths(out, name, take))
        tag = f"{name} {take:02}"
        spin = name == "spinner"
        check(tag+" duration (s)", [len(y)/SR for y in (a,x,b)],
              [10,2,13] if spin else [.25,2,.35], 0)
        for cut, left, right in [("start-loop",a,x), ("loop seam",x,x), ("loop-stop",x,b)]:
            check(tag+" "+cut+" RMS/spec", seam(left,right), [0,0], .5)
        shape, high, low = spectrum(x)
        levels.setdefault(name, []).append([level(x), high])
        if spin:
            check('spinner loop Hz', spacing(x[:SR]), 77, 2)
            continue
        shapes.setdefault(name, []).append(shape)
        bright, shake, onset = DRIVES[name][:3]
        check(tag+" hi-lo dB", high-low, bright, 2.5)
        check(tag+" wobble dB", wobble(x), shake, 1)
        check(tag+" shape RMS dB", distance(shape, REF[name]), 0, 3)
        check(tag+" onset 100 ms", level(a[80*MS:120*MS])-level(x), onset, 3)
        check(tag+" tail 250 ms", level(b[230*MS:270*MS])-level(x), -16, 3)
    means = {k: np.mean(v, axis=0) for k,v in shapes.items()}
    print("Distance matrix (dB), columns", *means)
    for k, v in means.items():
        row = np.array([distance(v, w) for w in means.values()])
        ok = np.sort(row)[1] >= 3.5
        print("PASS" if ok else "FAIL", k, row.round(2), "off-diagonal >= 3.5")
        if not ok:
            failed.append(k+" separation")
        check(k+" max within", max(distance(*p) for p in itertools.combinations(shapes[k],2)), 0, 2.5)
    avg = {k: np.mean(v, axis=0) for k,v in levels.items()}
    print("Plateau RMS and high band dB", {k:v.round(2).tolist() for k,v in avg.items()})
    check("spinner high vs arm", avg["spinner"][1]-avg["arm"][1], -7.5, 2.5)
    check("loaded vs empty", avg["lift_loaded"][0]-avg["lift"][0], -1, 1)
    for label, clip, first, last in [("spinup",a,52,73), ("rundown",b,82,46)]:
        seconds = len(clip)//SR
        for i in range(seconds+1):
            at = np.clip(i*SR, SR//4, len(clip)-SR//4)
            check(f"{label} {i:2} s Hz", spacing(clip[at-SR//4:at+SR//4]),
                  round(first+(last-first)*i/seconds, 2), 3)
    print("Failures:", failed)
    return bool(failed)



def sequence(out, build):
    audio = []
    # Time in seconds includes both ramps. Crossfade a partial loop into stop.
    for name, durations in [("turn",[1.2,1.58]), ("lift",[.7,.7]), ("arm",[.75]),
                            ("lift_loaded",[.7,.7]), ("turn",[1.58,1.2,1.4]), ("arm",[.75])]:
        for seconds in durations:
            a, x, b = map(read, paths(out, name, len(audio)//2 % 3 + 1))
            n = round(seconds*SR)-len(a)-len(b)
            m = 10*MS
            audio.extend([np.r_[a, x[:n], blend(x[n:n+m],b[:m]), b[m:]], np.zeros(180*MS)])
    write(build / "rob_sfx_demo.wav", np.concatenate(audio[:-1]))


def compare(out, clips, build):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    from scipy.io import wavfile

    fig, axes = plt.subplots(5, 3, figsize=(15, 14), layout="constrained")
    groups = [[0,1,8,9,10,17],[2,3],[6,7],[4,5,11],["14b"]]
    for row, name, ids in zip(axes, [*DRIVES,"spinner"], groups):
        spin = name == "spinner"
        refs, synth = [], []
        for i in ids:
            sr, data = wavfile.read(next(clips.glob(f"rob_move_{i:02}_*.wav")))
            assert sr == SR
            refs.append(data.mean(axis=1)[7200:-14400]/32768)
        for take in range(1, 2 if spin else 4):
            a, x, b = map(read, paths(out, name, take))
            synth.append(a if spin else np.r_[a,x,b])
        for ax, group, color in zip(row, [refs,synth], ["#136f80","#cf5723"]):
            y = group[0][:10*SR]
            f, t, p = signal.spectrogram(y/y.std(), SR, nperseg=4096 if spin else 1024,
                                          noverlap=3600 if spin else 800)
            keep = f < (1550 if spin else 15000)
            ax.imshow(db(p[keep]), origin="lower", aspect="auto", cmap="magma",
                      extent=[0,t[-1],0,f[keep][-1]/1000], vmin=-68, vmax=-27)
            shapes = [spectrum(z[:10*SR] if spin else z[14400:-14400])[0] for z in group]
            avg = np.mean(shapes, axis=0)
            row[2].semilogx(CENTERS, avg-avg.mean(), color=color, lw=2)
        row[0].set_ylabel(name.replace("_"," ").title()+"  /  kHz")
        row[2].grid(alpha=.22)
        row[2].set_ylim(-22,19)
        row[2].set_xticks([100,300,1000,3000,10000], ["100","300","1k","3k","10k"])
    for ax, title in zip(axes[0], ["Reference  /  seconds","Synthesis  /  seconds","Mean spectrum  /  dB vs Hz"]):
        ax.set_title(title, pad=12)
    axes[0,2].legend(["Reference","Synthesis"], loc="lower left")
    fig.suptitle("R.O.B.   /   Motor comparison     •     One move per panel, family averages at right",
                 fontsize=16)
    fig.savefig(build / "rob_sfx_compare.png", dpi=140)
    plt.close(fig)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=pathlib.Path, default=OUT)
    parser.add_argument("--generate", action="store_true")
    parser.add_argument("--verify", action="store_true")
    parser.add_argument("--demo", action="store_true")
    parser.add_argument("--compare", type=pathlib.Path, metavar="CLIPS")
    args = parser.parse_args()
    if args.generate or not (args.verify or args.demo or args.compare):
        generate(args.out)
    build = ROOT / "build_out"
    if args.demo or args.compare:
        build.mkdir(exist_ok=True)
    if args.demo:
        sequence(args.out, build)
    if args.compare:
        compare(args.out, args.compare, build)
    return int(args.verify and verify(args.out))


if __name__ == "__main__":
    raise SystemExit(main())


