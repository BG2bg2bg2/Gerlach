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


# --- Outdoors: steps, water, work, wind and sea ---
SAND, GRASS = 'oga_water-splash-and-sand-footsteps/sand_footsteps_0.mp3', 'oga_sound-effects-pack/Footsteps/'
SAND_AT = [0.20, 2.04, 2.66, 5.10, 6.26, 6.84]
WAVES = ['oga_beach-ocean-waves/wave_0%d_cc0-18363__jasinski__alkaibeach.flac' % i for i in (1, 2, 3, 4)]


def quiet_end(x, seconds): return fade(x[:int(seconds * SR)], 0.004, 0.10)


def step_sand(i):
    a = SAND_AT[i - 1]; return mix((level(band(quiet_end(load(SAND, a - 0.03, a + 0.36), 0.36), 110, 7000)), 1.0, 0), (thump(95, 60, 0.12, 24), 0.20, 0.01))


def step_grass(i):
    """The recording is mostly a deep thud; the rustle of the blades is brought up."""
    x = load(GRASS + 'grassy-footstep%d.wav' % (2 + i % 3)); x = slow(x, 1.0 + 0.07 * (i // 3))
    leaves = load('oga_different-steps-on-wood-stone-leaves-gravel-and-mud/leaves0%d.ogg' % (1 + i % 2))
    return mix((level(band(x, 300, 8000)), 0.55, 0), (level(band(leaves, 250, 7000)), 0.50, 0.05), (level(band(x, 50, 240)), 0.40, 0))


def step_stone(i): return level(band(load(GRASS + 'step%d.wav' % i), 110, 6000))


def step_water(i): return mix((level(band(load(WET + 'splash_%02d.ogg' % (1, 5, 7, 8)[i - 1]), 150, 8000)), 0.8, 0), (level(load(S2 + 'footstep_wet_0%d.ogg' % (1 + i % 3))), 0.5, 0))


def chop(i):
    return mix((level(load(WOOD + 'wood_hit_0%d.ogg' % (1 + i))), 0.7, 0), (level(slow(load('oga_50-rpg-sound-effects/OGG/chop.ogg'), 0.78 + 0.05 * i)), 0.6, 0), (thump(170, 80, 0.16, 20), 0.5, 0))


def mine(i):
    ring = quiet_end(level(load(WOOD + 'metal_hit_0%d.ogg' % i)), 0.22)
    return mix((level(slow(load(S2 + 'stones_0%d.ogg' % i), 0.85)), 0.8, 0.01), (ring, 0.28, 0), (thump(210, 110, 0.10, 30), 0.6, 0))


def tree_falls():
    """Cracks, then rushes down and hits the ground after 1.25 seconds, when the tree on the screen does."""
    crack = mix(*[(level(slow(load(WOOD + 'wood_cracking_0%d.ogg' % (1 + n)), 0.65)), 0.5, 0.22 * n) for n in range(4)])
    rush = shape(noise(1.5, 500, 5000), [(0, 0), (1.2, 1), (1.35, 0)])
    down = mix((level(slow(load(WOOD + 'wood_slam_02.ogg'), 0.45)), 0.8, 0), (thump(85, 38, 0.8, 5), 1.0, 0), (level(slow(load(WOOD + 'wood_breaking_01.ogg'), 0.6)), 0.5, 0.02))
    return mix((level(slow(load(WOOD + 'wood_breaking_02.ogg'), 0.7)), 0.7, 0), (crack, 0.6, 0.05), (rush, 0.22, 0), (down, 1.0, 1.22))


def rock_breaks(): return mix(*[(level(slow(load(S2 + 'stones_0%d.ogg' % (1 + n % 3)), 0.5 + 0.07 * n)), 0.8 * 0.8 ** n, 0.09 * n) for n in range(6)], (thump(120, 50, 0.5, 8), 0.8, 0))


def dig_earth(i): return mix((level(band(slow(load(SAND, SAND_AT[i] - 0.03, SAND_AT[i] + 0.38), 0.62), 80, 4500)), 0.9, 0), (thump(100, 52, 0.25, 12), 0.5, 0))


def plunge(): return mix((level(load('oga_water-splash-and-sand-footsteps/splash2_0.wav')), 0.9, 0), (thump(110, 50, 0.3, 10), 0.4, 0))


def land(i): return mix((thump(105, 48, 0.28, 13), 0.8, 0), (level(band(slow(load(SAND, SAND_AT[i] - 0.03, SAND_AT[i] + 0.33), 0.8), 100, 5000)), 0.6, 0))


def wind():
    """Two layers that swell at different times. Whole swells per loop, so it has no joint to hear."""
    n = 30.0; t = np.arange(int(n * SR)) / SR; out = np.zeros(len(t))
    for lo, hi, loud, a, b in ((90, 420, 1.0, 2, 5), (380, 1300, 0.38, 3, 7), (1200, 4200, 0.10, 4, 9)):
        x = loop(noise(n + 3, lo, hi), 3.0)[:len(t)]
        out += x * loud * (0.62 + 0.25 * np.sin(2 * np.pi * a * t / n + a) + 0.13 * np.sin(2 * np.pi * b * t / n))
    return out


def sea():
    """Real waves, slowed a little so that they sound larger, one after the other over a soft far surf."""
    n = 36.0; over = 3.0; out = np.zeros(int((n + over) * SR)); at = 0.0; k = 0
    while at < n + over - 0.5:
        w = slow(load(WAVES[(0, 3, 1, 0, 2, 3)[k % 6]]), rng.uniform(0.50, 0.66)); w = fade(level(band(w, 70, 9000)), 0.5, 1.2) * rng.uniform(0.6, 1.0)
        i = int(at * SR); m = min(len(w), len(out) - i); out[i:i + m] += w[:m]; at += len(w) / SR * rng.uniform(0.50, 0.72); k += 1
    far = noise(n + over, 90, 900) * 0.10
    return loop(out + far, over)


# --- Deinonychus: about 70 kg, so the same crocodile-like voice as the boss, much smaller and higher. Mostly hisses and closed-mouth booms. ---

def small_bellow(i, k, cut, drive=1.5): return fade(bright(warm(slow(fade(load(B2, BELLOWS[i][0] + 0.1, BELLOWS[i][0] + 0.1 + cut), 0.03, 0.10), k), drive), 0.50), 0.02, 0.10)


def boom(i):
    """Two soft pulses with the mouth shut, like an ostrich or an alligator."""
    x = band(small_bellow(i, 1.15, 0.55, 1.2), 60, 700); return mix((level(x), 1.0, 0), (level(x), 0.75, 0.62))


def alarm(i): return mix((hiss(*((4.8, 5.8), (9.2, 10.2))[i - 1], 1.25), 0.8, 0), (small_bellow(i, 1.55, 0.6), 0.55, 0.05))


def jaws(i): return mix((level(slow(load(WOOD + 'wood_slam_0%d.ogg' % (1, 3)[i - 1]), 1.35)), 0.7, 0.02), (hiss(4.9 + i * 0.2, 5.2 + i * 0.2, 1.4), 0.5, 0), (thump(210, 110, 0.10, 26), 0.4, 0.02))


def last_call():
    x = small_bellow(4, 1.25, 1.2); n = np.arange(len(x)) / len(x); x = np.interp(np.cumsum(1.0 - 0.4 * n), np.arange(len(x)), x)
    return mix((fade(x, 0.01, 0.4), 1.0, 0), (level(breath_out(1)), 0.35, len(x) / SR * 0.7))


def claw_step(i): return mix((level(band(slow(load(SAND, SAND_AT[i] - 0.03, SAND_AT[i] + 0.30), 0.9), 120, 5000)), 0.7, 0), (thump(100, 55, 0.16, 18), 0.6, 0))


# --- Borealopelta: a heavy plant-eater that keeps its mouth shut: deep soft booms, grunts and long hisses. No roar. ---

def shut(x, hi=420): return level(band(x, 45, hi, 2))


def low_boom(i):
    """Two long booms with the mouth closed, the second one softer and a little lower."""
    return mix((shut(bellow(i, 0.64, 0.75, 1.5, 0.05)), 1.0, 0), (shut(bellow(i, 0.60, 0.65, 1.5, 0.05), 360), 0.7, 1.35 + 0.1 * i))


def warn(i):
    """Air pushed out hard through the nose, over a short grunt."""
    a = (4.8, 9.2)[i - 1]; return mix((hiss(a, a + 1.0, 0.72), 0.75, 0.05), (shut(bellow(i, 0.85, 0.34, 1.8, 0.10), 700), 0.9, 0))


def grunt(i): return shut(bellow((0, 3, 2)[i - 1], 0.98 - 0.07 * i, 0.30, 2.0, 0.12), 900)


def last_groan():
    x = shut(bellow(4, 0.66, 1.3, 1.6, 0.10), 600); n = np.arange(len(x)) / len(x); x = np.interp(np.cumsum(1.0 - 0.38 * n), np.arange(len(x)), x)
    return mix((fade(x, 0.01, 0.5), 1.0, 0), (level(breath_out(2)), 0.30, len(x) / SR * 0.7))


def pad_step(i): return mix((warm(thump(88 - 3 * i, 46, 0.34, 10), 1.8), 0.8, 0), (level(band(slow(load(SAND, SAND_AT[i] - 0.03, SAND_AT[i] + 0.34), 0.62), 90, 3200)), 0.55, 0.01))


# --- Sauroposeidon: dozens of tonnes. Very deep booms with the mouth shut, felt more than heard, and heavy air. No roar. ---

def deep_boom(i, k, cut=None):
    """An alligator bellow about two octaves down and dull, as through a closed mouth and a neck of 11 metres. Soft overtones keep it alive on small speakers."""
    a, b = BELLOWS[i]; a += onset(load(B2, a, b)); x = slow(fade(load(B2, a, b if cut is None else a + cut), 0.06, 0.12), k); n = len(x) / SR
    x = level(band(x, 26, 420, 2)); body = band(warm(x, 2.2), 40, 620, 2); t = np.arange(len(x)) / SR
    tone = sum(loud * np.sin(2 * np.pi * np.cumsum(f * (1 + 0.10 * np.sin(np.pi * np.clip(t / n, 0, 1)))) / SR) for f, loud in ((41, 1.0), (82, 0.55), (123, 0.22)))
    return shape(mix((level(body), 1.0, 0), (level(tone * (0.25 + envelope(x, 5) / envelope(x, 5).max())), 0.55, 0)), [(0, 0), (n * 0.16, 1), (n * 0.6, 0.85), (n, 0)])


def sauro_call(i): return mix((deep_boom((0, 2, 3)[i - 1], (0.40, 0.36, 0.43)[i - 1]), 1.0, 0), (level(breath_out(1 + i % 2)), 0.05, 0.3))


def sauro_alert(i):
    """Two short hard booms and a long breath through the nose."""
    x = deep_boom((1, 4)[i - 1], 0.50, 0.55); return mix((x, 1.0, 0), (x, 0.8, 1.0), (level(slow(hiss(9.2, 10.0, 0.6), 0.8)), 0.13, 1.7))


def sauro_hurt(i): return mix((deep_boom((0, 3)[i - 1], 0.58 + 0.06 * i, 0.5), 1.0, 0), (level(breath_out(i)), 0.14, 0.15))


def sauro_death():
    """A last boom that sinks, air, and then the body comes down when the one on the screen does."""
    x = deep_boom(4, 0.36); n = np.arange(len(x)) / len(x); x = np.interp(np.cumsum(1.0 - 0.45 * n ** 1.2), np.arange(len(x)), x)
    return mix((fade(x, 0.02, 0.8), 1.0, 0), (level(breath_out(2)), 0.16, 1.6), (level(stomp()), 0.75, 3.1))


def sauro_step(i):
    earth = level(band(slow(load(WOOD + 'wood_slam_04.ogg'), 0.30 + 0.02 * i), 50, 700)); grit = level(band(slow(load(S2 + 'stones_0%d.ogg' % (1 + i % 3)), 0.42), None, 2600))
    return mix((warm(thump(78 - 4 * i, 38, 0.85, 5.0), 4.0), 0.75, 0), (earth, 0.95, 0), (level(band(slow(load(S2 + 'hit_02.ogg'), 0.34), 60, 1200)), 0.55, 0), (grit, 0.24, 0.05), (thump(58, 30, 0.6, 6), 0.30, 0.10))


# --- Ouranosaurus: about two tonnes, a plant-eater. Booms with the mouth shut, honks through the long nose and hisses. Never a roar. ---

def deep_boom(i):
    """Two or three slow pulses behind closed lips, as ostriches and alligators make them."""
    x = level(band(small_bellow(i, 0.78 - 0.04 * i, 0.60, 1.2), 45, 480)); n = len(x) / SR
    return mix((x, 0.8, 0), (x, 1.0, n * 0.86), *([(slow(x, 0.93), 0.7, n * 1.75)] if i == 2 else []))


def honk(i, k, cut):
    """A short call through a long nose: the middle tones ring, the rough top is taken off."""
    x = small_bellow(i, k, cut, 1.7); return mix((level(band(x, 90, 900)), 0.7, 0), (level(band(x, 260, 620, 2)), 0.55, 0))


def honk_alarm(i): return mix((honk(i, 1.02, 0.34), 1.0, 0), (honk(i, 1.10, 0.42), 0.9, 0.42), (hiss(*((4.8, 5.8), (9.2, 10.2))[i - 1], 0.85), 0.45, 0.70))


def honk_last():
    x = honk(4, 0.72, 1.3); n = np.arange(len(x)) / len(x); x = np.interp(np.cumsum(1.0 - 0.38 * n), np.arange(len(x)), x)
    return mix((fade(x, 0.01, 0.5), 1.0, 0), (level(breath_out(1)), 0.40, len(x) / SR * 0.7), (thump(80, 40, 0.8, 5), 0.5, len(x) / SR * 0.95))


def heavy_step(i): return mix((warm(thump(88 - 4 * i, 46, 0.40, 9), 2.0), 0.8, 0), (level(band(slow(load(SAND, SAND_AT[i] - 0.03, SAND_AT[i] + 0.34), 0.62), 90, 3500)), 0.45, 0))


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
for _name, _make, _count, _folder, _peak in (('step_sand', step_sand, 6, SHARED, .8), ('step_grass', step_grass, 6, SHARED, .8), ('step_stone', step_stone, 4, SHARED, .8), ('step_water', step_water, 4, SHARED, .8),
        ('chop', chop, 4, SHARED, .9), ('mine', mine, 3, SHARED, .9), ('dig', dig_earth, 4, SHARED, .85), ('land', land, 2, SHARED, .9),
        ('raptor_call', boom, 3, WORLD, .9), ('raptor_alert', alarm, 2, WORLD, .9), ('raptor_bite', jaws, 2, WORLD, .9), ('raptor_step', claw_step, 4, WORLD, .8),
        ('borealopelta_call', low_boom, 3, WORLD, .9), ('borealopelta_alert', warn, 2, WORLD, .9), ('borealopelta_hurt', grunt, 3, WORLD, .9), ('borealopelta_step', pad_step, 4, WORLD, .85)):
    for _i in range(1, _count + 1): ALL['%s_%d' % (_name, _i)] = (_folder, lambda f=_make, i=_i: f(i), _peak)
ALL.update({'tree_falls': (SHARED, tree_falls, .95), 'rock_breaks': (SHARED, rock_breaks, .95), 'plunge': (SHARED, plunge, .9), 'wind_loop': (SHARED, wind, .7), 'sea_loop': (SHARED, sea, .8),
    'raptor_hurt_1': (WORLD, lambda: small_bellow(0, 1.75, 0.45), .9), 'raptor_hurt_2': (WORLD, lambda: small_bellow(3, 1.6, 0.42), .9), 'raptor_death': (WORLD, last_call, .9), 'borealopelta_death': (WORLD, last_groan, .9)})
for _name, _make, _count, _folder, _peak in (('sauroposeidon_call', sauro_call, 3, WORLD, .95), ('sauroposeidon_alert', sauro_alert, 2, WORLD, .95), ('sauroposeidon_hurt', sauro_hurt, 2, WORLD, .9), ('sauroposeidon_step', sauro_step, 3, WORLD, .9),):
    for _i in range(1, _count + 1): ALL['%s_%d' % (_name, _i)] = (_folder, lambda f=_make, i=_i: f(i), _peak)
ALL.update({'sauroposeidon_death': (WORLD, sauro_death, .95)})
for _name, _make, _count, _folder, _peak in (('ouranosaurus_call', deep_boom, 3, WORLD, .9), ('ouranosaurus_alert', honk_alarm, 2, WORLD, .9), ('ouranosaurus_step', heavy_step, 4, WORLD, .85),):
    for _i in range(1, _count + 1): ALL['%s_%d' % (_name, _i)] = (_folder, lambda f=_make, i=_i: f(i), _peak)
ALL.update({'ouranosaurus_death': (WORLD, honk_last, .9)})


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
