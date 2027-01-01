"""Open eyes for the raptor. The model from the picture has only dark slits, so each eye gets a ball, an iris and lids."""
import math
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

PLACE = (1.666, -1.366)                 # height, and how far forward
R = .034                                # radius of the eyeball
TILT = -13                              # how much the brow slopes towards the snout: negative looks fierce, 0 is calm
PUPIL, INNER, OUTER = (.20, .46), (255, 205, 70.), (224, 132, 22.)  # width and height of the pupil, and the colors around it


def iris(size):
    """Bright orange with darker streaks, a black pupil taller than wide, a dark edge and a small highlight."""
    S = size * 4; y, x = np.mgrid[0:S, 0:S]; u, v = (x + .5) / S * 2 - 1, (y + .5) / S * 2 - 1; r = np.hypot(u, v); t = np.arctan2(v, u); rng = np.random.default_rng(4)
    streak = sum(np.sin(t * k + p) * a for k, p, a in zip((23, 37, 61, 90), rng.uniform(0, 6, 4), (.35, .3, .25, .2)))
    inner, outer = np.array(INNER), np.array(OUTER); mix = np.clip((r - .25) / .55, 0, 1)[..., None]; c = inner * (1 - mix) + outer * mix; c = c * (1 + .13 * streak * np.clip(r * 1.6, 0, 1))[..., None]
    edge = np.clip((r - .74) / .14, 0, 1)[..., None]; c = c * (1 - edge) + np.array([24, 12, 10.]) * edge
    hole = np.clip((np.hypot(u / PUPIL[0], v / PUPIL[1]) - 1) / .10, 0, 1)[..., None]; c = c * hole + np.array([6, 4, 5.]) * (1 - hole)
    shine = np.clip((.17 - np.hypot(u + .30, v + .30)) / .04, 0, 1)[..., None]; c = c * (1 - shine) + 255 * shine
    return Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).resize((size, size), Image.LANCZOS)


def skin_tone(m, lift):
    """The color of the skin around the eyes, for the lids."""
    d = np.hypot(m.P[:, 1] - PLACE[0], m.P[:, 2] - PLACE[1]); k = (d > R * 1.5) & (d < R * 2.4) & (np.abs(m.P[:, 0]) > .05); a = np.asarray(m.images['color']).astype(float) / 255; S = a.shape[0]; c = np.median(a[(m.UV[k, 1] * S).astype(int).clip(0, S - 1), (m.UV[k, 0] * S).astype(int).clip(0, S - 1)], 0); c = lift * c / (1 + (lift - 1) * c) * .85; return '%02x%02x%02x' % tuple(int(v * 255) for v in c)


def build(m, patch, half):
    """Pushes the skin behind the eyeballs and returns the points, texture places and triangles of both eyes."""
    P, UV, F = [], [], []; skin = m.P.copy()
    def put(p, uv):
        P.append(p); UV.append(uv); return len(P) - 1
    for s in (-1, 1):
        near = np.nonzero((np.hypot(skin[:, 1] - PLACE[0], skin[:, 2] - PLACE[1]) < .030) & (skin[:, 0] * s > .03))[0]; base = np.array([np.median(skin[near, 0]), *PLACE])
        big = np.nonzero((np.hypot(skin[:, 1] - PLACE[0], skin[:, 2] - PLACE[1]) < .075) & (skin[:, 0] * s > .03))[0]; q = skin[big] - skin[big].mean(0); n = np.linalg.svd(q, full_matrices=False)[2][2]; n *= np.sign(n[0] * s); n = n * .6 + np.array([s, .10, -.22]) * .4; n /= np.linalg.norm(n)
        ahead = np.array([0, 0, -1.]) - n * -n[2]; ahead /= np.linalg.norm(ahead); up = np.cross(ahead, n) * (1 if np.cross(ahead, n)[1] > 0 else -1)
        a, b, h = ((skin[big] - base) @ v for v in (ahead, up, n)); center = base - n * .004
        height = lambda x, y: (lambda w: (w * h).sum() / w.sum())(1 / ((a - x) ** 2 + (b - y) ** 2 + 1e-6) ** 1.5)
        # The skin goes back behind the ball.
        far = np.hypot(a, b); inside = far < R * 1.35; m.P[big[inside]] -= n * np.maximum(h[inside] + .016, 0)[:, None]
        # The ball: only the half that can be seen
        rings, slices = 6, 18; last = None; middle = put(center + n * R, (patch['eye'][0], patch['eye'][1]))
        for i in range(1, rings + 1):
            t = i / rings * 1.45; ring = []
            for k in range(slices):
                g = 2 * math.pi * k / slices; x, y = math.sin(t) * math.cos(g), math.sin(t) * math.sin(g); ring.append(put(center + (ahead * x + up * y + n * math.cos(t)) * R, (patch['eye'][0] - x * half * .98, patch['eye'][1] - y * half * .98)))
            for k in range(slices):
                l = (k + 1) % slices
                F += [(middle, ring[k], ring[l])] if last is None else [(last[k], ring[k], ring[l]), (last[k], ring[l], last[l])]
            last = ring
        # The lids: from the ball, over a soft fold, down into the skin. The brow slopes towards the snout, which looks fierce.
        tilt = math.radians(TILT); N = 26; loops = []
        for wide, over, under, kind in ((.95, .66, .70, 'rim'), (1.03, .77, .80, 'rim'), (1.03, .77, .80, 'lid'), (1.30, 1.12, 1.04, 'lid'), (1.85, 1.60, 1.45, 'lid')):
            loop = []
            for k in range(N):
                g = 2 * math.pi * k / N; x, y = wide * math.cos(g), (over if math.sin(g) > 0 else under) * math.sin(g); x, y = (x * math.cos(tilt) - y * math.sin(tilt)) * R, (x * math.sin(tilt) + y * math.cos(tilt)) * R; ball = -.004 + math.sqrt(max((R * 1.05) ** 2 - x * x - y * y, 0))
                z = ball if wide < 1.0 else (max(ball + .003, height(x, y) + .005) if wide < 1.2 else (height(x, y) + (.016 if y > 0 else .009) if wide < 1.6 else height(x, y) - .006)); loop.append(put(base + ahead * x + up * y + n * z, patch[kind]))
            loops.append(loop)
        for i, j in ((0, 1), (2, 3), (3, 4)):
            for k in range(N):
                l = (k + 1) % N; F += [(loops[i][k], loops[j][k], loops[j][l]), (loops[i][k], loops[j][l], loops[i][l])]
        # Every triangle looks outwards.
        P2 = np.array(P)
        for i, f in enumerate(F):
            c = np.cross(P2[f[1]] - P2[f[0]], P2[f[2]] - P2[f[0]])
            if (P2[f[0]][0] * s > 0) and c @ n < 0: F[i] = (f[0], f[2], f[1])
        print('  %s eye at %s, looking %s' % ('left' if s < 0 else 'right', base.round(3), n.round(2)))
    return np.array(P), np.array(UV), np.array(F)
