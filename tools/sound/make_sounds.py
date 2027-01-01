"""Makes the sounds of the game out of free recordings (see fetch_sounds.py) and our own code.
usage: make_sounds.py [NAME ...]      without names it makes all of them
Shared sounds go to art/sounds/, those of a time period to worlds/ID/art/sounds/. Sources: docs/LICENSES.md
Never use Alligatorbellowedit.ogg: that edit is CC-BY-SA, the other recordings are public domain or CC0."""
import os, subprocess, sys
import numpy as np
from scipy import signal
SR = 44100
SRC = os.path.expanduser('~/games/tools/sounds/')
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))) + '/'
WORLD = 'worlds/early_cretaceous/art/sounds/'
SHARED = 'art/sounds/'
B1, B2, HISS = 'animals/Alligatorbellow1.ogg', 'animals/27alligator2bellow.ogg', 'animals/Alligatorhiss.ogg'
S2, WET, WOOD, LOOPS = 'oga_100-cc0-sfx-2/sfx100v2_', 'oga_40-cc0-water-splash-slime-sfx/', 'oga_100-cc0-metal-and-wood-sfx/', 'oga_30-cc0-sfx-loops/'
rng = np.random.default_rng(7)
_cache = {}


def load(f, a=0.0, b=None):
    if f not in _cache:
        raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', SRC + f, '-ac', '1', '-ar', str(SR), '-f', 'f32le', '-'], capture_output=True, check=True).stdout
        _cache[f] = np.frombuffer(raw, np.float32).astype(float)
    x = _cache[f][int(a * SR):None if b is None else int(b * SR)]
    assert len(x) > 200, 'nothing in ' + f
    return x.copy()


def slow(x, k):
    """Plays it at k times the speed: 0.5 is an octave lower and twice as long, like a much bigger animal."""
    return np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)


def band(x, lo=None, hi=None, order=4):
    if lo: x = signal.sosfilt(signal.butter(order, lo, 'high', fs=SR, output='sos'), x)
    if hi: x = signal.sosfilt(signal.butter(order, hi, 'low', fs=SR, output='sos'), x)
    return x


def fade(x, a=0.01, b=0.05):
    x = x.copy(); n, m = min(len(x), int(a * SR)), min(len(x), int(b * SR))
    if n: x[:n] *= np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    if m: x[-m:] *= np.cos(np.linspace(0, np.pi / 2, m)) ** 2
    return x


def level(x, peak=1.0): return x * peak / (abs(x).max() + 1e-9)


def warm(x, drive):
    """Soft distortion: adds overtones, so that deep sounds are also heard on small speakers."""
    return np.tanh(level(x) * drive) / np.tanh(drive)


def mix(*parts):
    """parts: (sound, loudness, starts at second)"""
    out = np.zeros(max(len(x) + int(at * SR) for x, _, at in parts))
    for x, loud, at in parts: out[int(at * SR):int(at * SR) + len(x)] += x * loud
    return out


def shape(x, points):
    """points: (second, loudness)"""
    return x * np.interp(np.arange(len(x)) / SR, [p[0] for p in points], [p[1] for p in points])


def thump(f0, f1, seconds, quick=5.0):
    t = np.arange(int(seconds * SR)) / SR; f = f1 + (f0 - f1) * np.exp(-t * 14)
    return fade(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * quick), 0.002, 0.05)


def noise(seconds, lo, hi): return level(band(rng.standard_normal(int(seconds * SR)), lo, hi, 2))


def envelope(x, hz=12): return np.maximum(0, band(abs(x), None, hz, 2))


def whoosh(seconds, lo, hi, top=0.55):
    """Air pushed aside: noise that rises and falls in pitch and loudness."""
    n = int(seconds * SR); t = np.linspace(0, 1, n); bell = np.exp(-((t - top) / 0.20) ** 2)
    low, high = noise(seconds, lo * 0.5, lo), noise(seconds, lo, hi)
    return level(fade(low * bell * 0.8 + high * bell ** 2, 0.02, 0.05))


def loop(x, seam=1.0):
    """Blends the end into the start, so that it can play without end."""
    n = int(seam * SR); t = np.linspace(0, np.pi / 2, n); out = x[:-n].copy()
    out[:n] = x[:n] * np.sin(t) + x[-n:] * np.cos(t)
    return out


def tiled(f, seconds, seam=0.6, speed=1.0):
    """A long piece out of a short recording, with soft joints at changing places."""
    x = slow(load(f), speed); n = int(seam * SR); out = np.zeros(int((seconds + seam) * SR) + len(x)); at = 0
    while at < (seconds + seam) * SR:
        a = int(rng.uniform(0, 0.25) * len(x)); p = fade(x[a:], seam, seam); out[at:at + len(p)] += p; at += max(SR // 2, len(p) - n)
    return out[n:n + int(seconds * SR)]


# --- Suchomimus: a crocodile-like voice, as research suggests: bellows, rumbles and hisses. No lion, no movie roar. ---
BELLOWS = [(0.86, 2.55), (4.55, 6.35), (8.72, 10.55), (12.90, 14.70), (17.42, 19.20)]


def onset(x):
    """Seconds until the animal really begins."""
    e = envelope(x, 30); return max(0.0, np.argmax(e > 0.25 * e.max()) / SR - 0.02)


def bright(x, share):
    """Overtones above 350 Hz made from the sound itself: rough edges that small speakers can play."""
    y = band(level(x), 90, None); y = band(np.tanh(6 * y + 2.5 * y ** 2) - np.tanh(2.5 * y ** 2), 350, 3200, 2)
    return mix((level(x), 1.0, 0), (level(y), share, 0))


def bellow(i, k, cut=None, drive=1.8, breath=0.16):
    a, b = BELLOWS[i]; a += onset(load(B2, a, b)); x = fade(load(B2, a, b if cut is None else a + cut), 0.02, 0.10); low = slow(x, k)
    # A second throat a little deeper, and the air that rushes out with it.
    deep = np.resize(slow(x, k * 0.5), len(low)); deep = band(deep[:len(low)], 30, 220); e = envelope(low); e = e / (e.max() + 1e-9)
    air = np.resize(slow(load(HISS, 4.8, 6.4), 0.7), len(low)) * e
    return fade(mix((bright(warm(low, drive), 0.45), 1.0, 0), (level(deep) * e, 0.55, 0), (level(air), breath, 0)), 0.01, 0.20)


def roar(i, k): return mix((bellow(i, k, None, 2.4, 0.22), 1.0, 0), (thump(58, 38, 2.0, 1.4), 0.30, 0.05))


def hiss(a, b, k=0.8): return fade(level(band(slow(load(HISS, a, b), k), 250, 9000)), 0.06, 0.25)


def snap(i, k):
    crack = level(slow(load(WOOD + 'wood_slam_0%d.ogg' % i), k))
    return mix((crack, 0.8, 0), (level(slow(load(S2 + 'wood_hit_01.ogg'), 0.55)), 0.8, 0), (thump(150, 60, 0.35, 11), 0.7, 0))


def step(i):
    stones = level(band(slow(load(S2 + 'stones_0%d.ogg' % i), 0.5), None, 5000))
    earth = level(band(slow(load(WOOD + 'wood_slam_04.ogg'), 0.42 + 0.03 * i), 70, 1400))
    return mix((warm(thump(96 - 6 * i, 44, 0.60, 7), 2.5), 0.75, 0), (earth, 0.75, 0), (level(band(slow(load(S2 + 'hit_02.ogg'), 0.42), None, 1500)), 0.45, 0), (stones, 0.20, 0.03))


def splash(i, j): return mix((level(slow(load(WET + 'splash_%02d.ogg' % i), 0.55)), 0.7, 0), (level(slow(load(WET + 'splash_04.ogg'), 0.6)), 0.6, 0.0), (level(slow(load(WET + 'splash_%02d.ogg' % j), 0.7)), 0.35, 0.18))


def stomp():
    thunder = fade(load(S2 + 'thunder_01.ogg', 0.72, 4.4), 0.004, 0.8)
    rocks = mix(*[(level(slow(load(S2 + 'stones_0%d.ogg' % (1 + n % 3)), 0.45 + 0.08 * (n % 4))), 0.5 * 0.8 ** n, 0.12 + 0.13 * n) for n in range(8)])
    return mix((warm(thunder, 1.8), 0.9, 0), (thump(95, 32, 1.3, 3.2), 1.0, 0), (level(slow(load(S2 + 'hit_01.ogg'), 0.45)), 0.7, 0), (rocks, 0.22, 0))


def fall(): return mix((step(1), 0.9, 0), (stomp(), 0.8, 0.42), (level(slow(load(S2 + 'hit_02.ogg'), 0.4)), 0.5, 0.95))


def scrape():
    drag = shape(noise(0.5, 300, 2600), [(0, 0), (0.10, 1), (0.32, 0.5), (0.5, 0)])
    return mix((drag, 0.35, 0), (level(slow(load(S2 + 'stones_02.ogg'), 0.5)), 0.20, 0.08), (step(2), 0.35, 0))


def charge():
    return mix((bellow(0, 0.66, 0.9, 2.6, 0.30), 1.0, 0), (bellow(3, 0.62, 0.8, 2.6, 0.30), 0.8, 1.05))


def breath_out(i):
    a = [5.0, 9.2][i - 1]; x = slow(load(HISS, a, a + 0.75), 0.62); n = len(x) / SR
    return shape(level(band(x, 120, 3800)), [(0, 0), (n * 0.25, 1), (n * 0.6, 0.5), (n, 0)])


def death():
    x = bellow(4, 0.50, None, 2.0, 0.20); n = np.arange(len(x)) / len(x)
    bent = np.interp(np.cumsum(1.0 - 0.42 * n ** 1.3), np.arange(len(x)), x)
    last = breath_out(2)
    return mix((fade(bent, 0.01, 0.6), 1.0, 0), (last, 0.35, len(bent) / SR * 0.72))


# --- The fight and the center of the Earth ---

def hit(i):
    return mix((level(load(S2 + 'hit_0%d.ogg' % (1 + i % 2))), 0.8, 0), (level(slow(load(WET + 'slime_0%d.ogg' % (i + 2)), 0.8)), 0.45, 0.01), (thump(190, 85, 0.18, 18), 0.6, 0))


def ouch(i): return mix((level(slow(load(S2 + 'hit_0%d.ogg' % i), 0.75)), 0.9, 0), (thump(130, 62, 0.30, 12), 0.8, 0))


def gate():
    t = np.arange(int(2.4 * SR)) / SR; rise = np.exp(-((t - 0.9) / 0.55) ** 2)
    tones = sum(np.sin(2 * np.pi * np.cumsum(f * (1 + 0.35 * np.clip(t / 1.2, 0, 1))) / SR) / (k + 1) for k, f in enumerate((110, 164.8, 220, 329.6)))
    return fade(mix((level(tones) * rise, 0.5, 0), (whoosh(1.9, 220, 2600, 0.5), 0.6, 0)), 0.05, 0.6)


def hum():
    """Whole numbers of waves in exactly 8 seconds, so the loop has no joint at all."""
    t = np.arange(8 * SR) / SR; x = 0
    for f, loud, beat in ((55, 1.0, 1), (82.5, 0.6, 2), (110, 0.5, 3), (165, 0.25, 1), (220, 0.10, 2)): x = x + loud * np.sin(2 * np.pi * f * t) * (0.75 + 0.25 * np.sin(2 * np.pi * beat / 8 * t + f))
    return level(x)


def heart():
    """The burning ball above the island: a slow deep beat in a roar of fire."""
    n = 16.0; fire = loop(noise(n + 2, 45, 320), 2.0); t = np.arange(len(fire)) / SR
    fire *= 0.7 + 0.3 * np.sin(2 * np.pi * 3 / n * t)
    beats = np.zeros(len(fire))
    for i in range(4):
        for late, loud in ((0.5, 1.0), (1.05, 0.6)):
            x = thump(62, 36, 1.3, 3.0) * loud; a = int((i * 4 + late) * SR); beats[a:a + len(x)] += x
    return fire * 0.30 + level(beats) * 0.8


def hollow():
    """Water on the shore, a far rumble and now and then a drop."""
    n = 24.0; water = tiled(LOOPS[:0] + S2 + 'loop_water_03.ogg', n + 2, 0.8, 0.7); rumble = noise(n + 2, 40, 130); air = tiled(LOOPS + 'ambient_03.ogg', n + 2, 0.8, 0.6)
    x = loop(level(band(water, 80, 5000)) * 0.45 + rumble * 0.16 + level(air) * 0.35, 2.0)
    for i in range(7):
        d = level(load(WET + 'bubble_0%d.ogg' % (1 + i % 3))) * rng.uniform(0.05, 0.16); a = int(rng.uniform(0.5, n - 2) * SR); x[a:a + len(d)] += d
    return x


# name: (folder, maker, loudest peak)
ALL = {
    'suchomimus_roar_1': (WORLD, lambda: roar(0, 0.50), .95), 'suchomimus_roar_2': (WORLD, lambda: roar(2, 0.47), .95), 'suchomimus_roar_3': (WORLD, lambda: roar(3, 0.53), .95),
    'suchomimus_hiss_1': (WORLD, lambda: hiss(4.8, 5.7), .8), 'suchomimus_hiss_2': (WORLD, lambda: hiss(9.2, 10.1), .8),
    'suchomimus_growl_1': (WORLD, lambda: bellow(1, 0.56, 0.55), .9), 'suchomimus_growl_2': (WORLD, lambda: bellow(4, 0.52, 0.52), .9),
    'suchomimus_rumble_1': (WORLD, lambda: fade(slow(level(band(load(B1, 1.6, 2.3), 90, 1500)), 0.70), 0.08, 0.3), .9), 'suchomimus_rumble_2': (WORLD, lambda: fade(slow(level(band(load(B1, 15.2, 15.9), 90, 1500)), 0.66), 0.08, 0.3), .9),
    'suchomimus_rise': (WORLD, lambda: shape(slow(fade(load(B1, 7.9, 9.3), 0.1, 0.15), 0.95), [(0, .15), (1.1, 1), (1.5, .6)]), .9),
    'suchomimus_charge': (WORLD, charge, .95), 'suchomimus_scrape': (WORLD, scrape, .8),
    'suchomimus_snap_1': (WORLD, lambda: snap(1, 0.75), .95), 'suchomimus_snap_2': (WORLD, lambda: snap(3, 0.7), .95),
    'suchomimus_step_1': (WORLD, lambda: step(1), .9), 'suchomimus_step_2': (WORLD, lambda: step(2), .9), 'suchomimus_step_3': (WORLD, lambda: step(3), .9),
    'suchomimus_splash_1': (WORLD, lambda: splash(11, 7), .85), 'suchomimus_splash_2': (WORLD, lambda: splash(2, 5), .85), 'suchomimus_splash_3': (WORLD, lambda: splash(3, 8), .85),
    'suchomimus_stomp': (WORLD, stomp, .98), 'suchomimus_fall': (WORLD, fall, .95), 'suchomimus_death': (WORLD, death, .95),
    'suchomimus_breath_1': (WORLD, lambda: breath_out(1), .8), 'suchomimus_breath_2': (WORLD, lambda: breath_out(2), .8),
    'suchomimus_hurt_1': (WORLD, lambda: bellow(0, 0.80, 0.34), .9), 'suchomimus_hurt_2': (WORLD, lambda: bellow(3, 0.74, 0.36), .9), 'suchomimus_hurt_3': (WORLD, lambda: bellow(2, 0.86, 0.32), .9),
    'swipe_1': (SHARED, lambda: whoosh(0.50, 260, 2600), .9), 'swipe_2': (SHARED, lambda: whoosh(0.56, 220, 2200), .9), 'sweep': (SHARED, lambda: whoosh(0.85, 110, 1100), .95),
    'swing_1': (SHARED, lambda: whoosh(0.30, 500, 4200), .8), 'swing_2': (SHARED, lambda: whoosh(0.34, 430, 3800), .8),
    'hit_1': (SHARED, lambda: hit(1), .9), 'hit_2': (SHARED, lambda: hit(2), .9), 'hit_3': (SHARED, lambda: hit(3), .9), 'ouch_1': (SHARED, lambda: ouch(1), .9), 'ouch_2': (SHARED, lambda: ouch(2), .9),
    'gate': (SHARED, gate, .85), 'gate_hum_loop': (SHARED, hum, .7), 'lair_heart_loop': (SHARED, heart, .8), 'lair_water_loop': (SHARED, hollow, .7),
}


def save(name):
    folder, make, peak = ALL[name]; x = make(); is_loop = name.endswith('_loop')
    if not is_loop: x = fade(band(x, 28), 0.002, 0.03)
    x = level(x, peak); os.makedirs(ROOT + folder, exist_ok=True)
    out = ROOT + folder + name + '.ogg'
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'f32le', '-ar', str(SR), '-ac', '1', '-i', '-', '-map_metadata', '-1', '-fflags', '+bitexact', '-c:a', 'libvorbis', '-q:a', '4', out], input=x.astype(np.float32).tobytes(), check=True)
    P = abs(np.fft.rfft(x)) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR); tot = P.sum()
    share = lambda a, b: 100 * P[(f >= a) & (f < b)].sum() / tot
    joint = ' joint %.3f' % abs(x[0] - x[-1]) if is_loop else ''
    print('%-24s %5.2f s  rms %.3f  strongest %4.0f Hz  <100:%3.0f%% 100-400:%3.0f%% 400-2k:%3.0f%% >2k:%3.0f%%  %3d KB%s' % (name, len(x) / SR, np.sqrt((x ** 2).mean()), f[P.argmax()], share(20, 100), share(100, 400), share(400, 2000), share(2000, 20000), os.path.getsize(out) // 1024, joint))


if __name__ == '__main__':
    for n in sys.argv[1:] or ALL: save(n)
