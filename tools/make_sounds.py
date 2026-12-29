"""Builds assets/sounds/ from the CC0 downloads (see assets/sounds/CREDITS.md for sources).

Run: python3 -I tools/make_sounds.py <download dir>
  <download dir> holds kurt_gunshots/*.wav, steam/x/*.wav, fantozzi/x/Fantozzi-footsteps/ogg/*.ogg, tinyworlds/x/wood0?.ogg
Gun shots are cut out of the long recordings, turned into mono 44.1 kHz, pitched per gun class, and faded out.
"""
import array, os, shutil, sys, wave

SRC = sys.argv[1]
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "sounds")
RATE = 44100

# gun class: (source file, pitch, max seconds per shot)
CLASSES = {
    "pistol": ("kurt_gunshots/22 Pistol.wav", 1.0, 0.7),
    "smg": ("kurt_gunshots/22 Pistol.wav", 1.2, 0.35),
    "rifle": ("kurt_gunshots/22 Magnum.wav", 0.8, 0.8),
    "marksman": ("kurt_gunshots/22 Magnum.wav", 0.65, 1.0),
    "sniper": ("kurt_gunshots/Unkown.wav", 0.7, 1.6),
    "shotgun": ("kurt_gunshots/Black Powder.wav", 0.85, 1.1),
    "lmg": ("kurt_gunshots/22 Magnum.wav", 0.75, 0.5),
    "launcher": ("kurt_gunshots/Black Powder.wav", 0.55, 1.4),
}


def read_mono(path):
    w = wave.open(path)
    ch, sr = w.getnchannels(), w.getframerate()
    a = array.array("h", w.readframes(w.getnframes()))
    mono = [sum(a[i:i + ch]) / ch for i in range(0, len(a), ch)]
    return mono, sr


def onsets(x, sr):
    """Start of each shot: first 10 ms window after silence that reaches 40 % of the peak."""
    mx = max(abs(v) for v in x) or 1.0
    win = int(sr * 0.01)
    out, quiet = [], 15
    for i in range(0, len(x), win):
        p = max(abs(v) for v in x[i:i + win])
        if p > 0.4 * mx and quiet >= 15:
            out.append(i)
            quiet = 0
        elif p < 0.1 * mx:
            quiet += 1
        else:
            quiet = 0
    return out


def resample(x, step):
    """Read x at `step` source samples per output sample (linear interpolation)."""
    out, pos = [], 0.0
    while pos < len(x) - 1:
        i = int(pos)
        f = pos - i
        out.append(x[i] * (1 - f) + x[i + 1] * f)
        pos += step
    return out


def write_wav(path, x, fade_in=0.0, fade_out=0.04, peak=0.9):
    mx = max(abs(v) for v in x) or 1.0
    n = len(x)
    fi, fo = int(fade_in * RATE), int(fade_out * RATE)
    data = array.array("h")
    for i, v in enumerate(x):
        g = peak / mx
        if fi and i < fi:
            g *= i / fi
        if i > n - fo:
            g *= (n - i) / fo
        data.append(int(max(-32767, min(32767, v * g * 32767 / 32767 * 1.0))))
    w = wave.open(path, "wb")
    w.setnchannels(1)
    w.setsampwidth(2)
    w.setframerate(RATE)
    w.writeframes(data.tobytes())
    w.close()


os.makedirs(os.path.join(OUT, "steps"), exist_ok=True)
cache = {}
for cls, (rel, pitch, max_len) in CLASSES.items():
    if rel not in cache:
        x, sr = read_mono(os.path.join(SRC, rel))
        cache[rel] = (x, sr, onsets(x, sr))
    x, sr, ons = cache[rel]
    step = sr / RATE * pitch
    for n, o in enumerate(ons):
        start = max(0, o - int(0.01 * sr))
        end = ons[n + 1] - int(0.05 * sr) if n + 1 < len(ons) else len(x)
        end = min(end, start + int(max_len * sr * pitch))
        write_wav(os.path.join(OUT, "shot_%s_%d.wav" % (cls, n)), resample(x[start:end], step))
        print("shot", cls, n, round((end - start) / sr / pitch, 2), "s")

for n in range(1, 6):
    x, sr = read_mono(os.path.join(SRC, "steam", "x", "steam hisses - Marker #%d.wav" % n))
    write_wav(os.path.join(OUT, "smoke_hiss_%d.wav" % n), resample(x, sr / RATE), fade_in=0.05, fade_out=0.3)

fz = os.path.join(SRC, "fantozzi", "x", "Fantozzi-footsteps", "ogg")
for surface, key in (("sand", "Sand"), ("stone", "Stone")):
    for side in "LR":
        for n in (1, 2, 3):
            shutil.copy(os.path.join(fz, "Fantozzi-%s%s%d.ogg" % (key, side, n)), os.path.join(OUT, "steps", "%s_%s%d.ogg" % (surface, side, n)))
for n in (1, 2, 3):
    shutil.copy(os.path.join(SRC, "tinyworlds", "x", "wood0%d.ogg" % n), os.path.join(OUT, "steps", "wood_%d.ogg" % n))
print("done")
