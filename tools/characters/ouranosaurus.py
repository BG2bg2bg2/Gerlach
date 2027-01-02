"""Ouranosaurus: narrows the trunk to a believable weight, thins the sail to a sheet, cuts the jaw free, adds real eyes and fine scales, gives all legs the same standing pose and fits the joints.
One body from one picture, no separate head. Everything is measured on the raw body at LONG metres.    usage: ouranosaurus.py"""
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
from meshes import Mesh, load, face_front, stand, solid
import assemble as A
import raptor_parts as R
import raptor_eyes as E
import tenontosaurus as T

LONG = 7.2
SLIM, SAIL = .70, .46                   # the picture shows no width: the raw trunk weighs half as much again as studies say, and the raw sail is 30 cm thick
# The back without the sail: how far back, height. Everything above it is sail.
BACK = np.array([(-1.85, 1.86), (-1.7, 1.84), (-1.5, 1.84), (-1.3, 1.90), (-1.1, 1.97), (-.9, 2.00), (-.5, 2.05), (.1, 2.02), (.3, 1.93), (.5, 1.86), (.7, 1.80), (.9, 1.74), (1.2, 1.70)])
# The mouth line, measured as the dark line on the cheek: how far back, height
MOUTH = np.array([(-3.60, 1.822), (-3.55, 1.826), (-3.47, 1.820), (-3.43, 1.840), (-3.39, 1.855), (-3.35, 1.862), (-3.31, 1.858), (-3.27, 1.865), (-3.23, 1.882), (-3.19, 1.899), (-3.15, 1.920)])
CORNER = -3.165
E.PLACE, E.R, E.TILT, E.PUPIL, E.INNER, E.OUTER = (2.045, -3.260), .027, 4, (.44, .46), (196, 138, 58.), (112, 62, 26.)
BONES = {'body': (0, 1.46, -.15), 'chest': (0, 1.36, -1.00), 'neck': (0, 1.38, -1.92), 'neck2': (0, 1.60, -2.40), 'head': (0, 1.94, -2.82), 'jaw': (0, 1.91, -3.05),
    'tail0': (0, 1.48, .45), 'tail1': (0, 1.42, 1.05), 'tail2': (0, 1.30, 1.70), 'tail3': (0, 1.22, 2.35), 'tail4': (0, 1.20, 2.95),
    'arm0': (-.34, 1.22, -1.66), 'fore0': (-.42, .66, -1.50), 'hand0': (-.40, .20, -1.84), 'thigh0': (-.26, 1.48, -.12), 'shin0': (-.41, .90, -.28), 'foot0': (-.43, .32, .04), 'toes0': (-.43, .08, -.06),
    'arm1': (.34, 1.22, -1.66), 'fore1': (.42, .66, -1.46), 'hand1': (.40, .20, -1.53), 'thigh1': (.26, 1.48, -.12), 'shin1': (.41, .90, -.42), 'foot1': (.41, .34, -.43), 'toes1': (.42, .08, -.53)}
PARENT = T.PARENT; TIP = np.array([0, 1.12, 3.56]); T.BONES = BONES


def cores():
    g = lambda n: np.array(BONES[n], float)
    c = {'body': [((0, 1.40, -.60), (0, 1.48, .25), .30)], 'chest': [((0, 1.30, -1.72), (0, 1.36, -1.00), .28)], 'neck': [(g('neck'), g('neck2'), .15)], 'neck2': [(g('neck2'), g('head'), .12)], 'head': [((0, 1.98, -2.88), (0, 1.94, -3.35), .07)], 'jaw': [((0, 1.82, -3.10), (0, 1.77, -3.40), .03)]}
    for i in range(5): c['tail%d' % i] = [(g('tail%d' % i), g('tail%d' % (i + 1)) if i < 4 else TIP, (.18, .13, .10, .06, .03)[i])]
    for i in '01':
        for n, to, r in (('arm', 'fore', .09), ('fore', 'hand', .065), ('thigh', 'shin', .14), ('shin', 'foot', .08), ('foot', 'toes', .065)): c[n + i] = [(g(n + i), g(to + i), r)]
        c['hand' + i] = [(g('hand' + i) + [0, -.05, 0], g('hand' + i) + [0, -.14, -.03], .05)]; c['toes' + i] = [(g('toes' + i) + [0, -.01, .02], g('toes' + i) + [0, -.03, -.10], .06)]
    return c


def sail_share(P):
    """0 in the body, 1 in the sail."""
    return A.ramp(P[:, 1] - np.interp(P[:, 2], BACK[:, 0], BACK[:, 1]), -.08, .10) * A.ramp(P[:, 2], -1.90, -1.70) * A.ramp(P[:, 2], 1.25, .85)


def narrow(P):
    """Narrows the trunk and the legs under it, less towards the head and the end of the tail. The sail keeps its height and becomes a sheet."""
    z = P[:, 2]; k = 1 - (1 - SLIM) * A.ramp(z, -2.70, -1.95) * (1 - .6 * A.ramp(z, .4, 1.8)); s = sail_share(P); return P * np.c_[k * (1 - s) + SAIL * s, np.ones(len(P)), np.ones(len(P))]


def real_lids(m, P, UV, F, flat, S, bar):
    """The lids get the skin that really is around each eye, as in tenontosaurus.py, but for one square texture sheet."""
    P, UV, F = list(P), list(UV), [tuple(f) for f in F]; who, y, x, p = T.pixels(m); im = ndimage.gaussian_filter(np.asarray(m.images['color']).astype(float), (1, 1, 0)); rings = []; lid = [i for i, f in enumerate(F) if all(np.allclose(UV[k], flat) for k in f)]; half = S // 10 - 8
    for e, s in enumerate((-1, 1)):
        x0 = int(flat[0] * S) - S // 10 + 4 + e * (S // 10); t, r = np.meshgrid((np.arange(half) + .5) / half * 2.4 * np.pi, np.linspace(.95, 1.9, bar)); far = np.maximum(r, 1.6) * E.R; k = (p[:, 0] * s > .02) & (np.hypot(p[:, 1] - E.PLACE[0], p[:, 2] - E.PLACE[1]) < E.R * 3.5)
        d, j = cKDTree(p[k][:, 1:]).query(np.stack([E.PLACE[0] + np.sin(t) * far, E.PLACE[1] - np.cos(t) * far], -1).reshape(-1, 2), k=5); c = im[y[k][j], x[k][j]].mean(1).reshape(bar, half, 3) * (.50 + .50 * A.ramp(r, 1.0, 1.5))[..., None]; rings.append((Image.fromarray(c.clip(0, 255).astype(np.uint8)), (x0, S - bar)))
        for i in lid:
            f = F[i]; q = np.array([P[v] for v in f])
            if q[:, 0].mean() * s < 0: continue
            a = np.arctan2(q[:, 1] - E.PLACE[0], -(q[:, 2] - E.PLACE[1])) % (2 * np.pi); a = np.where(a < a.max() - np.pi, a + 2 * np.pi, a); g = np.hypot(q[:, 1] - E.PLACE[0], q[:, 2] - E.PLACE[1]) / E.R; n = len(P)
            for v, b, o in zip(q, a, g): P.append(v); UV.append(np.array([(x0 + np.clip(b / (2.4 * np.pi), .01, .99) * half) / S, 1 - bar / S + np.clip((o - .95) / .95, .04, .96) * bar / S]))
            F[i] = (n, n + 1, n + 2)
    return np.array(P), np.array(UV), np.array(F), rings


def sizes(P):
    """Length, height, trunk width without the legs, and how thick the sail is at a few heights."""
    k = (np.abs(P[:, 2] + .8) < .3) & (P[:, 1] > 1.2) & (P[:, 1] < 1.6); out = 'long %.2f m, top of the sail %.2f m, trunk %.2f m wide, sail' % (np.ptp(P[:, 2]), P[:, 1].max(), np.ptp(P[k, 0]))
    for y in (2.1, 2.3, 2.5, 2.7):
        q = P[(np.abs(P[:, 1] - y) < .05) & (np.abs(P[:, 2] + .2) < .4)]; out += ' %.0f' % (np.ptp(q[:, 0]) * 100)
    return out + ' cm thick at 2.1, 2.3, 2.5, 2.7 m'


def build():
    print('ouranosaurus'); m, _ = load(A.RAW + 'ouranosaurus/body7.glb'); face_front(m); stand(m, long=LONG); m.P[:, 2] -= (m.P[:, 2].max() + m.P[:, 2].min()) / 2; c = m.P[m.P[:, 1] > 2.3, 0]; m.P[:, 0] -= (c.max() + c.min()) / 2; whole = (m.P.copy(), m.F.copy())
    T.scales(m, lambda p: .019 + .010 * A.ramp(p[:, 1], .5, .2) - .006 * A.ramp(p[:, 2], -2.6, -3.0), .09, 2)
    # Where the sail can glow when it warms or cools: brighter towards its upper edge, following its own pattern. The rig gives it a color; without that it is off.
    who, gy, gx, gp = T.pixels(m); skin = np.asarray(m.images['color']).astype(float).mean(2); glow = np.zeros(skin.shape); up = gp[:, 1] - np.interp(gp[:, 2], BACK[:, 0], BACK[:, 1]); glow[gy, gx] = sail_share(gp) * (.35 + .65 * A.ramp(up, .0, .7)) * np.clip(skin[gy, gx] / max(np.median(skin[gy, gx][up > .2]), 1), .5, 1.5) / 1.5; m.images['glow'] = Image.fromarray((T.spread(glow, who) * 255).clip(0, 255).astype(np.uint8)).convert('RGB')
    # The jaw: the head is bent until its mouth line is flat and level, cut there, and bent back.
    fit = np.polyfit(MOUTH[:, 0] + 3.4, MOUTH[:, 1], 3); R.LIP, R.CORNER = 1.85, CORNER; bend = lambda P, s: P + np.c_[np.zeros(len(P)), s * (np.polyval(fit, np.clip(P[:, 2], -3.60, CORNER + .05) + 3.4) - R.LIP), np.zeros(len(P))]
    S, bar = 2048, 64; names = list(BONES); colors = {'gum': ('3a1a1c', .45), 'tongue': ('8a4a4c', .4), 'lid': ('4a4d44', .55), 'rim': ('14100f', .35), 'eye': ('000000', .05)}; patch = {n: ((i + .5) / 5, 1 - bar / S / 2) for i, n in enumerate(colors)}
    m.P = bend(m.P, -1); m, jaw, edge = R.cut_mouth(m); q, uv, f, low = R.mouth_inside(edge, patch, teeth=False); m.P = bend(m.P, 1); q = bend(q, 1)
    q2, uv2, f2 = E.build(m, patch, bar / S / 2); q2, uv2, f2, rings = real_lids(m, q2, uv2, f2, patch['lid'], S, bar); f = np.concatenate([f, f2 + len(q)]); q = np.concatenate([q, q2]); uv = np.concatenate([uv, uv2]); low = np.r_[low, np.zeros(len(q2), bool)]; print('  mouth cut through %d triangles; body %d + mouth and eyes %d triangles' % (len(edge), len(m.F), len(f)))
    sheets = {}
    for key in ('color', 'orm', 'normal', 'glow'):
        a = Image.new('RGB', (S, S), {'normal': (128, 128, 255), 'glow': (0, 0, 0)}.get(key, (255, 90, 0))); a.paste(m.images[key].convert('RGB').resize((S, S - bar), Image.LANCZOS), (0, 0))
        if key in ('color', 'orm'): [a.paste('#' + c if key == 'color' else (255, int(r * 255), 0), (i * S // 5, S - bar, (i + 1) * S // 5, S)) for i, (c, r) in enumerate(colors.values())]
        if key == 'color': [a.paste(r, p) for r, p in rings]; a.paste(E.iris(bar), (int(patch['eye'][0] * S) - bar // 2, S - bar))
        sheets[key] = a
    orm = np.asarray(sheets['orm']).copy(); orm[..., 2] //= 8; orm[:S - bar, :, 1] = np.clip(orm[:S - bar, :, 1], 150, 235); sheets['orm'] = Image.fromarray(orm)
    n = len(m.P); m = Mesh(np.concatenate([m.P, q]), None, np.concatenate([m.UV * [1, 1 - bar / S], uv]), np.concatenate([m.F, f + n]), sheets); P = m.P[:n]; z, y = P[:, 2], P[:, 1]
    bones = [(a, -1 if PARENT[a] is None else names.index(PARENT[a]), BONES[a]) for a in names]; at = {a: i for i, a in enumerate(names)}; never = np.zeros((n, len(names)), bool); sail = sail_share(P)
    for a in names:
        if a[:-1] in ('arm', 'fore', 'hand', 'thigh', 'shin', 'foot', 'toes'): never[:, at[a]] = (P[:, 0] * (-1 if a[-1] == '0' else 1) < .02) | (sail > .5)
    W = A.weigh(P, m.F[(m.F < n).all(1)], bones, cores(), .028, .080, whole, never)
    # The middle of the belly belongs to the body and not to one of the legs, or the skin between them is pulled apart in a walk.
    for a in names:
        if a[:-1] in ('arm', 'fore', 'thigh', 'shin'): off = W[:, at[a]] * (1 - A.ramp(P[:, 0] * (-1 if a[-1] == '0' else 1), .03, .24)) * A.ramp(y, .50, .60); W[:, at[a]] -= off; W[:, at['chest' if a[0] in 'af' else 'body']] += off
    # The sail is one sheet over three joints. Its share of each only depends on how far back a point is, so nothing tears or folds.
    a, b = A.ramp(z, -1.45, -.55), A.ramp(z, .05, .95); Z = np.zeros_like(W); Z[:, at['chest']] = 1 - a; Z[:, at['body']] = a * (1 - b); Z[:, at['tail0']] = b; W = W * (1 - sail)[:, None] + Z * sail[:, None]
    up = A.ramp(z, -2.74, -2.94) * A.ramp(y, 1.55, 1.68); W = W * (1 - up)[:, None]; W[:, at['head']] += up; chin = np.where(jaw, A.ramp(z, CORNER + .05, CORNER - .05), 0); W = W * (1 - chin)[:, None]; W[:, at['jaw']] += chin
    for i, k in (('0', -1), ('1', 1)):
        for a, high, low_y in (('toes', .18, .07), ('hand', .24, .12)):
            mine = (P[:, 0] * k > 0) & (y < .35) & ((z > -1.1) if a == 'toes' else (z < -1.1)); t = A.ramp(y, high, low_y) * mine; W = W * (1 - t)[:, None]; W[:, at[a + i]] += t
    Q = np.zeros((len(q), len(names))); Q[low, at['jaw']] = 1; Q[~low, at['head']] = 1; W = np.concatenate([W, Q]); W /= W.sum(1, keepdims=True)
    thin = narrow(m.P); J = narrow(np.array([BONES[a] for a in names], float)); m.P = thin; T.BONES = dict(zip(names, J)); m.P, new = T.even_out(m.P, W, names); floor = np.percentile(m.P[:, 1], .05); m.P = m.P - [0, floor, 0]; J = np.array([new[a] for a in names]) - [0, floor, 0]; bones = [(a, p, tuple(j)) for (a, p, _), j in zip(bones, J)]
    g, lo = solid(m.P, m.F, .02); print('  volume %.2f m3, about %.0f kg; hip joint at %.2f m; %s' % (g.sum() * 8e-6, g.sum() * 8e-6 * 950, J[at['thigh0'], 1], sizes(m.P)))
    for a in ('arm0', 'fore0', 'hand0', 'thigh0', 'shin0', 'foot0', 'toes0', 'toes1', 'head'): print('   ', a, J[at[a]].round(2).tolist())
    A.save('ouranosaurus', m, bones, W)
    # The glow is off in the file itself, so that only the rig can switch it on.
    b = open(A.OUT + 'ouranosaurus.glb', 'rb').read(); i = b.index(b'"emissiveFactor"'); e = b.index(b']', i); open(A.OUT + 'ouranosaurus.glb', 'wb').write(b[:i] + b[i:e].replace(b'1', b'0') + b[e:])


if __name__ == '__main__': build()
