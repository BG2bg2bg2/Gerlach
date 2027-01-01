"""Suchomimus from the picture: opens the long jaws, adds teeth and eyes, puts both legs in the same pose, and fits the joints.
usage: suchomimus_parts.py [ember|deep|crimson|river] [OUT.glb]      writes worlds/early_cretaceous/art/models/suchomimus.glb
All places are metres on the raw model, 10.3 m long, looking towards -z with its feet on y = 0. The joints match engine/godot/world/suchomimus_rig.gd."""
import math, os, sys
import numpy as np
from PIL import Image
from meshes import Mesh, load, face_front, stand
from preview import straighten, lighten
import assemble as A
import raptor_parts as RP
import raptor_eyes

LONG = 10.3                                             # the raw model
REAL = 10.8                                             # the finished animal: known lengths are 9.5 to 11 m
LIP, CORNER, SLOPE = 3.575, -3.68, .109                 # height of the mouth line at its corner, where the mouth ends, and how it rises towards the tip
EYE, EYE_SIZE = (4.14, -3.18), 1.7                      # height and place of the eye; size compared with the raptor's
TAIL_LONGER = 1.42                                      # the picture has too little tail to balance the long front
BONES = {'body': (0, 2.68, 1.05), 'chest': (0, 2.70, -.10), 'neck': (0, 3.00, -1.15), 'neck2': (0, 3.55, -1.85), 'head': (0, 3.84, -2.62), 'jaw': (0, 3.62, -3.20),
    'tail0': (-.02, 2.76, 2.00), 'tail1': (-.07, 2.77, 2.90), 'tail2': (-.30, 2.79, 3.70), 'tail3': (-.74, 2.74, 4.42),
    'arm0': (-.52, 2.36, -.66), 'fore0': (-.62, 1.98, -.56), 'hand0': (-.55, 1.70, -.72), 'thigh0': (-.50, 2.55, 1.15), 'shin0': (-.80, 1.72, .98), 'foot0': (-.72, .78, 1.97), 'toes0': (-.90, .17, 1.84),
    'arm1': (.52, 2.36, -.66), 'fore1': (.62, 1.98, -.56), 'hand1': (.55, 1.70, -.72), 'thigh1': (.50, 2.55, .95), 'shin1': (.76, 1.76, .78), 'foot1': (.64, .78, 1.32), 'toes1': (.85, .17, 1.14)}
TIP = np.array([-1.40, 2.42, 5.15])
PARENT = {'body': None, 'chest': 'body', 'neck': 'chest', 'neck2': 'neck', 'head': 'neck2', 'jaw': 'head', 'tail0': 'body', 'tail1': 'tail0', 'tail2': 'tail1', 'tail3': 'tail2',
    **{'%s%d' % (a, i): ('%s%d' % (b, i) if b not in ('body', 'chest') else b) for i in (0, 1) for a, b in (('arm', 'chest'), ('fore', 'arm'), ('hand', 'fore'), ('thigh', 'body'), ('shin', 'thigh'), ('foot', 'shin'), ('toes', 'foot'))}}


def cores():
    g = lambda n: np.array(BONES[n], float)
    c = {'body': [((0, 2.70, .55), (0, 2.72, 1.70), .40)], 'chest': [((0, 2.72, -.75), (0, 2.66, .25), .42)], 'neck': [(g('neck') + [0, .05, -.05], g('neck2'), .24)], 'neck2': [(g('neck2'), g('head'), .24)],
         'head': [((0, 3.95, -2.75), (0, 3.84, -4.95), .10)], 'jaw': [((0, 3.44, -3.45), (0, 3.64, -4.95), .05)]}
    for i in range(4): c['tail%d' % i] = [(g('tail%d' % i), g('tail%d' % (i + 1)) if i < 3 else TIP, (.24, .20, .15, .09)[i])]
    for i, s in ((0, -1), (1, 1)):
        n = str(i)
        c['arm' + n] = [(g('arm' + n), g('fore' + n), .11)]; c['fore' + n] = [(g('fore' + n), g('hand' + n), .09)]; c['hand' + n] = [(g('hand' + n), g('hand' + n) + [0, -.20, -.10], .08)]
        c['thigh' + n] = [(g('thigh' + n) + [s * .10, -.12, 0], g('shin' + n), .24)]; c['shin' + n] = [(g('shin' + n), g('foot' + n), .15)]; c['foot' + n] = [(g('foot' + n), g('toes' + n), .12)]; c['toes' + n] = [(g('toes' + n) + [0, -.06, 0], g('toes' + n) + [0, -.09, -.34], .11)]
    return c


def level(P, back=1):
    """The mouth line rises towards the tip. For cutting, the head is sheared until the line is level, and sheared back after."""
    Q = P.copy(); Q[:, 1] -= back * SLOPE * np.maximum(CORNER - P[:, 2], 0); return Q


def slim(P):
    """The snout of the picture is too deep. Spinosaurids had low, narrow and very long jaws. Call it while the mouth line is level."""
    Q = P.copy(); z = P[:, 2]; t = A.ramp(z, -3.25, -4.15) * (P[:, 1] > 2.9); up = P[:, 1] > LIP
    low = np.where(up, 1 - .36 * t, 1 - .30 * t); Q[:, 1] = LIP + (P[:, 1] - LIP) * low; Q[:, 0] *= 1 - .10 * t
    Q[:, 2] = np.where(z < CORNER, CORNER + (z - CORNER) * 1.16, z); return Q


def mouth_inside(edge, patch):
    """Roof and floor of the mouth, and rows of cone-shaped teeth, as spinosaurids had for holding fish."""
    P, UV, F, jaw = [], [], [], []
    def tri(a, b, c, out, color, low):
        if np.dot(np.cross(b - a, c - a), out) < 0: b, c = c, b
        for p in (a, b, c): P.append(p); UV.append(patch[color]); jaw.append(low)
        F.append((len(P) - 3, len(P) - 2, len(P) - 1))
    front = min(min(p[2], q[2]) for p, q in edge); deep = lambda z: math.sin(math.pi * np.clip((z - front) / (CORNER - front), .02, .98)) ** .5
    for p, q in edge:
        for low in (False, True):
            s = -1 if low else 1; a, b = p.copy(), q.copy(); a[1] = b[1] = LIP - (.0015 if low else 0); out = np.array([0, -s, 0.])
            ma, mb = (np.array([v[0] * .6, LIP + s * (.10 if not low else .045) * deep(v[2]), v[2]]) for v in (a, b)); ca, cb = (np.array([0, LIP + s * (.12 if not low else .02) * deep(v[2]), v[2]]) for v in (a, b))
            tri(a, b, mb, out, 'gum', low); tri(a, mb, ma, out, 'gum', low); tri(ma, mb, cb, out, 'tongue' if low else 'gum', low); tri(ma, cb, ca, out, 'tongue' if low else 'gum', low)
    line = np.array([v for e in edge for v in e]); made = 0
    for s in (-1, 1):
        side = line[line[:, 0] * s > .015]; side = side[np.argsort(side[:, 2])]
        for low, count, long, wide in ((False, 17, .085, .019), (True, 19, .070, .016)):
            for i in range(count):
                z = front + .05 + (CORNER - .16 - front) * ((i + (.5 if low else 0) + .22 * math.sin(i * 2.3 + s)) / count); x = np.median(np.abs(side[np.argsort(np.abs(side[:, 2] - z))[:5], 0])) - .035; t = i / count
                # Longest near the tip, where the jaws grip, and behind it in the middle.
                tall = long * (1.2 - .6 * t + .2 * math.sin(t * 9.0)) * (1, .62, .9, .48, .78)[i % 5]; d = -1 if not low else 1
                if x < .02: continue
                mid = np.array([s * x, LIP - d * .03, z]); tip = mid + [0, d * (tall + .03), .018]; ring = [mid + np.array([math.cos(a) * wide * .85, 0, math.sin(a) * wide]) for a in np.linspace(0, 2 * math.pi, 7)[:-1]]; made += 1
                for k in range(6):
                    a, b = ring[k], ring[(k + 1) % 6]; tri(a, b, tip, (a + b) / 2 - mid, 'tooth', low)
    print('  %d teeth' % made); return np.array(P), np.array(UV), np.array(F), np.array(jaw)


def thumb_claws(patch):
    """The claw this animal is known for: a hook of about 30 cm on each thumb. In the picture it is too small."""
    P, UV, F, own = [], [], [], []
    for i, s in ((0, -1), (1, 1)):
        base = np.array(BONES['hand%d' % i], float) + [-s * .07, -.10, -.06]; rings = []; N, K = 9, 8
        for n in range(N + 1):
            t = n / N; a = -.25 + 1.75 * t; at = base + np.array([-s * .05 * t, -.24 * (math.sin(a) + math.sin(.25)) * .95, -.24 * (math.cos(-.25) - math.cos(a)) * 1.25 - .05 * t]); wide = .060 * (1 - t) ** .75 + .003; ring = []
            for k in range(K):
                g = 2 * math.pi * k / K; way = np.array([0, -math.cos(a), -math.sin(a) * 1.25]); way /= np.linalg.norm(way); u = np.array([1., 0, 0]); v = np.cross(way, u)
                P.append(at + u * math.cos(g) * wide * .62 + v * math.sin(g) * wide); UV.append(patch['claw']); own.append(i); ring.append(len(P) - 1)
            rings.append(ring)
        mid = [np.mean([P[j] for j in ring], 0) for ring in rings]
        for n in range(N):
            for k in range(K):
                l = (k + 1) % K
                for f in ((rings[n][k], rings[n + 1][k], rings[n + 1][l]), (rings[n][k], rings[n + 1][l], rings[n][l])):
                    c = np.cross(P[f[1]] - P[f[0]], P[f[2]] - P[f[0]]); F.append(f if c @ (P[f[0]] - mid[n]) >= 0 else (f[0], f[2], f[1]))
    return np.array(P), np.array(UV), np.array(F), np.array(own)


def even_out(P, W, names):
    """Both legs in the same standing pose, below the hips, and a straight tail that is long enough."""
    old = {n: np.array(BONES[n], float) for n in names}; want, longer = {}, {}
    for i in (0, 1):
        s = np.array([-1 if i == 0 else 1, 1, 1]); mid = lambda n: (old[n + '0'] * [-1, 1, 1] + old[n + '1']) / 2; t, k, f, g = (mid(n) for n in ('thigh', 'shin', 'foot', 'toes')); k[0], f[0], g[0] = .70, .66, .72
        for n, v in (('thigh', k - t), ('shin', f - k), ('foot', g - f)): want['%s%d' % (n, i)] = v * s
        want['thigh%d' % i] = want['thigh%d' % i]
    for i in range(4): want['tail%d' % i] = np.array([0, (.02, .015, .0, -.02)[i], 1.0])
    child = {'thigh': 'shin', 'shin': 'foot', 'foot': 'toes'}; R, new = {}, {}
    hip = (old['thigh0'] * [-1, 1, 1] + old['thigh1']) / 2
    for n in names:
        p = PARENT[n]
        if p is None: new[n] = old[n]
        elif n[:-1] == 'thigh': new[n] = hip * [-1 if n[-1] == '0' else 1, 1, 1]
        else: new[n] = new[p] + (want[p] if p in want and p[:-1] in child else R[p] @ (old[n] - old[p]))
        R[n] = np.eye(3)
        # Strong arms, a little longer and clearly thicker than in the picture.
        if n[:-1] in ('arm', 'fore', 'hand'):
            j = n[-1]; way = old['fore' + j] - old['arm' + j] if n[:-1] == 'arm' else old['hand' + j] - old['fore' + j] if n[:-1] == 'fore' else np.array([0, -.9, -.45]); u = way / np.linalg.norm(way); R[n] = 1.62 * np.eye(3) + (1.42 - 1.62) * np.outer(u, u)
        if n in want:
            end = TIP if n == 'tail3' else old['tail%d' % (int(n[4]) + 1)] if n.startswith('tail') else old[child[n[:-1]] + n[-1]]; way = end - old[n]; R[n] = RP.turn_between(way, want[n])
            if n.startswith('tail'):
                u = way / np.linalg.norm(way); k = 1 + (TAIL_LONGER - 1) * (.6, 1., 1.2, 1.2)[int(n[4])]; R[n] = R[n] @ (np.eye(3) + (k - 1) * np.outer(u, u))
    out = np.zeros_like(P)
    for b, n in enumerate(names): out += W[:, b:b + 1] * ((P - old[n]) @ R[n].T + new[n])
    return out, new


CRACKS = tuple(float(v) for v in os.environ.get('CRACKS', '.20,.75,.55,.014,.030,2.0').split(','))   # where they start and are strongest (0 belly, 1 back), how broken, thinnest, extra width, how many per metre
TINTS = {'ember': ((40, 36, 40), (176, 154, 144)), 'deep': ((8, 30, 72), (150, 188, 208)), 'crimson': ((24, 27, 34), (172, 166, 156))}


def dress(m, kind):
    """Colors after the chosen painting: new base colors over the scales of the model, and a pattern laid through the body in 3D. Returns what shines."""
    from sculpt import _raster, noise, cells, ramp
    im = np.asarray(m.images['color']).astype(float) / 255; S = im.shape[0]; shine = np.zeros((S, S, 3))
    if kind not in TINTS: return Image.fromarray((shine * 255).astype(np.uint8))
    who, bary = _raster(m.UV * S, m.F, S); y, x = np.nonzero(who >= 0); p = (m.P[m.F[who[y, x]]] * bary[y, x][..., None]).sum(1).astype(np.float32); c = im[y, x]
    g = c.mean(1); lo, hi = np.quantile(g, [.03, .97]); t = np.clip((g - lo) / (hi - lo), 0, 1)[:, None]; dark, light = (np.array(v) / 255. for v in TINTS[kind]); c = dark + (light - dark) * t ** 1.15; lit = np.zeros_like(c)
    px, py, pz = p.T
    # 0 on the belly, 1 on the back, following the line of the body
    belly = np.interp(pz, [-5.2, -3.3, -2.4, -1.5, -.6, .8, 2., 3.5, 5.2], [3.5, 3.2, 3.05, 2.65, 1.75, 1.75, 2.35, 2.55, 2.4]); back = np.interp(pz, [-5.2, -3.3, -2.4, -1.5, -.6, .8, 2., 3.5, 5.2], [4.1, 4.3, 4.35, 4.1, 3.7, 3.75, 3.3, 3.1, 2.6]); h = np.clip((py - belly) / (back - belly), 0, 1.1); body = ramp(py, 1.1, 1.9)
    soft, mid = noise(p, 1.3, 3, 41), noise(p, 5.5, 3, 42)
    if kind == 'ember':
        # Fissures: wide and white-hot along the spine and shoulders, thinner and darker down the flanks, hardly any on the face.
        lo_, hi_, gap, w0, w1, freq = CRACKS; q = p * np.array([1, 1, .72], np.float32) + .15 * np.stack([noise(p, 2.0, 3, 43 + i) for i in range(3)], 1); big, tone = cells(q, freq, 46); small, _ = cells(q, 6.0, 47)
        where = np.clip(ramp(h + .55 * soft, lo_, hi_) * body, 0, 1) * ramp(pz, -4.0, -2.7); broken = 1 - gap * (1 - ramp(mid + .5 * soft, -.22, .08)); wide = (w0 + w1 * where * broken) * (1 + .8 * mid)
        open_ = ramp(big, wide, wide * .35) * where * broken; thin = .8 * ramp(small, .034, .008) * ramp(where * broken + soft * .4, .45, .75); crack = np.maximum(open_, thin); core = ramp(big, wide * .55, wide * .1) * where * broken
        char = np.maximum(ramp(big, wide * 3.4, wide) * where * broken, ramp(small, .11, .03) * (thin > 0)); c = c * (1 - .78 * char[:, None]); warm = ramp(big, wide * 2.2, wide) * where * broken * (1 - crack)
        c = c * (1 - crack[:, None]) + (np.array([.92, .22, .03]) * (1 - core[:, None]) + np.array([1., .80, .38]) * core[:, None]) * crack[:, None]
        lit = (np.array([.95, .16, .01]) * (1 - core[:, None]) + np.array([1., .62, .20]) * core[:, None]) * crack[:, None] + np.array([.30, .035, .0]) * warm[:, None]
        m.cut = np.zeros((S, S)); m.cut[y, x] = crack
        throat = ramp(h, .30, .05) * ramp(pz, -1.2, -2.0) * (pz > -3.6) * .55; c = c * (1 - throat[:, None]) + np.array([.34, .05, .04]) * throat[:, None]
    elif kind == 'deep':
        c = c * (1 - .0 * h[:, None]); band = ramp(np.sin(pz * 7.5 + 2.4 * soft + h * 1.2), .55, .9) * ramp(h, .35, .6) * body; c = c * (1 - .7 * band[:, None]) + np.array([.10, .62, .60]) * .7 * band[:, None]
        spot = np.zeros(len(p))
        for row, size in ((.78, .060), (.52, .045)):
            k = np.round(pz / .24); high = belly + (back - belly) * (row + .05 * np.sin(k * 2.3)); spot = np.maximum(spot, ramp(np.hypot(py - high, pz - k * .24) / (size * (1 + .3 * np.sin(k * 1.7))), 1., .6))
        spot *= (pz > -2.9) * (np.abs(px) > .05); c = c * (1 - spot[:, None]) + np.array([.45, 1., .97]) * spot[:, None]; lit = np.array([.15, .85, .9]) * spot[:, None]
    else:
        bar = ramp(np.sin(pz * 6.2 + 1.6 * soft), .25, .6) * ramp(h + .2 * mid, .42, .66) * body * (pz > -2.9); face = ramp(pz, -2.9, -3.3) * ramp(h, .45, .7) * .8; red = np.maximum(bar, face); c = c * (1 - .9 * red[:, None]) + np.array([.62, .05, .05]) * (.7 + .6 * t) * .9 * red[:, None]
    from scipy import ndimage
    hole = ndimage.distance_transform_edt(who < 0, return_distances=False, return_indices=True)
    for target, v in ((im, c), (shine, lit)): target = target if target is shine else im.copy(); target[y, x] = v; (shine if v is lit else im)[:] = target[hole[0], hole[1]]
    m.images['color'] = Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)); return Image.fromarray((np.clip(shine, 0, 1) * 255).astype(np.uint8))


def build(raw, picture, out, kind=''):
    print('suchomimus'); m, _ = load(raw); straighten(face_front(m)); stand(m, long=LONG); print('  light %.2f, picture %.2f, lifted %.2f times' % lighten(m, picture))
    whole = (m.P.copy(), m.F.copy()); names = list(BONES)
    # A strip at the bottom of the texture for the mouth, the teeth and the eyes
    S, bar = 2048, 160; colors = {'gum': ('5a2428', .45), 'tongue': ('8a4043', .4), 'tooth': ('cdbd94', .34), 'lid': ('3a3a2e', .5), 'rim': ('120c0d', .40), 'eye': ('000000', .06), 'claw': ('8a7355', .30)}; sheets = {}; patch = {n: ((i + .5) / len(colors), 1 - bar / S / 2) for i, n in enumerate(colors)}
    shining = dress(m, kind); print('  design %s, glowing %.1f%% of the skin' % (kind or 'river', 100 * (np.asarray(shining).max(2) > 90).mean()))
    k = EYE_SIZE; raptor_eyes.PLACE = (EYE[0] / k, EYE[1] / k); m.P = m.P / k; colors['lid'] = (raptor_eyes.skin_tone(m, 1.0), .5); m.P = m.P * k
    if hasattr(m, 'cut'):
        from scipy import ndimage
        deep = ndimage.gaussian_filter(m.cut, 1.2); gy, gx = np.gradient(deep); b = np.asarray(m.images['normal'].resize(deep.shape[::-1])).astype(float); b[..., 0] += gx * 420; b[..., 1] -= gy * 420; m.images['normal'] = Image.fromarray(b.clip(0, 255).astype(np.uint8))
    for key in ('color', 'orm', 'normal', 'glow'):
        a = Image.new('RGB', (S, S), {'normal': (128, 128, 255), 'glow': (0, 0, 0)}.get(key, (255, 90, 0))); a.paste((shining if key == 'glow' else m.images[key]).resize((S, S - bar), Image.LANCZOS), (0, 0)); eye = (int(patch['eye'][0] * S) - bar // 2, S - bar)
        if key in ('color', 'orm'):
            for i, (h, r) in enumerate(colors.values()): a.paste('#' + h if key == 'color' else (255, int(r * 255), 0), (i * S // len(colors), S - bar, (i + 1) * S // len(colors) + 1, S))
        if key == 'color': a.paste(raptor_eyes.iris(bar), eye)
        if key == 'glow': a.paste(Image.eval(raptor_eyes.iris(bar), lambda v: int(v * .35)), eye)
        sheets[key] = a
    m.images = sheets; m.UV = m.UV * [1, 1 - bar / S]
    RP.LIP, RP.CORNER = LIP, CORNER; m.P = slim(level(m.P)); whole = (level(slim(level(whole[0])), -1), whole[1]); m, jaw, edge = RP.cut_mouth(m); print('  mouth cut through %d triangles' % len(edge))
    jaw &= m.P[:, 2] < CORNER + .5; q, uv, f, low = mouth_inside(edge, patch); m.P = level(m.P, -1); q = level(q, -1)
    m.P = m.P / k; q2, uv2, f2 = raptor_eyes.build(m, patch, bar / S / 2); m.P = m.P * k; q2 = q2 * k
    f = np.concatenate([f, f2 + len(q)]); q = np.concatenate([q, q2]); uv = np.concatenate([uv, uv2]); low = np.concatenate([low, np.zeros(len(q2), bool)])
    q3, uv3, f3, hand = thumb_claws(patch)
    bones = [(n, -1 if PARENT[n] is None else names.index(PARENT[n]), BONES[n]) for n in names]; W = A.weigh(m.P, m.F, bones, cores(), .035, .13, whole); at = {n: i for i, n in enumerate(names)}; x, y, z = m.P.T
    head = A.ramp(z, -2.55, -2.95) * (y > 2.9); W = W * (1 - head)[:, None]; W[:, at['head']] += head
    # The jaw takes everything below the mouth line, and fades out behind the corner.
    chin = np.where(jaw, 1.0, 0) * A.ramp(z, CORNER + .45, CORNER - .02); under = (~jaw) & (z > CORNER) & (z < CORNER + .5) & (y < LIP); chin = np.where(under, A.ramp(z, CORNER + .45, CORNER - .02) * A.ramp(y, LIP, LIP - .12), chin); W = W * (1 - chin)[:, None]; W[:, at['jaw']] += chin
    for i, s in ((0, -1), (1, 1)):
        side = x * s > 0; toes = A.ramp(y, .42, .20) * side * (y < 1.0); W = W * (1 - toes)[:, None]; W[:, at['toes%d' % i]] += toes
        for n in ('thigh', 'shin', 'foot', 'toes', 'arm', 'fore', 'hand'): W[x * s < -.05, at['%s%d' % (n, i)]] = 0
    W[W.sum(1) < 1e-6, at['body']] = 1
    W2 = np.zeros((len(q), len(names))); W2[low, at['jaw']] = 1; W2[~low, at['head']] = 1; W3 = np.zeros((len(q3), len(names))); W3[np.arange(len(q3)), [at['hand%d' % i] for i in hand]] = 1; n = len(m.P); m = Mesh(np.concatenate([m.P, q, q3]), None, np.concatenate([m.UV, uv, uv3]), np.concatenate([m.F, f + n, f3 + n + len(q)]), sheets); W = np.concatenate([W, W2, W3]); W /= W.sum(1, keepdims=True)
    m.P, new = even_out(m.P, W, names)
    # The feet are the origin, and the whole animal gets its real length.
    feet = (new['toes0'] + new['toes1']) / 2; move = np.array([0, np.percentile(m.P[:, 1], .05), feet[2] - .15]); size = REAL / np.ptp(m.P[:, 2]); m.P = (m.P - move) * size; new = {a: (p - move) * size for a, p in new.items()}
    print('  %.2f m long, %.2f m in front of the feet, %.2f m behind, hips %.2f m high, %.2f m tall' % (np.ptp(m.P[:, 2]), -m.P[:, 2].min(), m.P[:, 2].max(), new['thigh0'][1], m.P[:, 1].max()))
    for a in ('thigh1', 'shin1', 'foot1', 'toes1', 'chest', 'neck', 'head', 'jaw', 'tail0', 'tail3', 'hand1'): print('   ', a, new[a].round(2).tolist())
    A.OUT = os.path.dirname(os.path.abspath(out)) + '/'; os.makedirs(A.OUT, exist_ok=True); A.save(os.path.basename(out)[:-4], m, [(a, p, tuple(new[a])) for a, p, _ in bones], W)


if __name__ == '__main__':
    here = os.path.dirname(os.path.abspath(__file__)) + '/../../'; a = sys.argv[1:]
    build(here + 'concept/models3d/suchomimus/body10.glb', here + 'concept/characters/suchomimus/body_10.png', a[1] if len(a) > 1 else here + 'worlds/early_cretaceous/art/models/suchomimus.glb', a[0] if a else 'ember')
