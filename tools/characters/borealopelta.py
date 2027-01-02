"""Borealopelta: takes the raw model from the picture, brings the colors back to the picture, cuts the jaw free, adds eyes, fits the joints,
gives the legs of both sides the same pose, and takes off the weight that the picture model has too much.
Everything is measured on the raw body at 5.5 m, head towards -Z.    usage: borealopelta.py"""
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree
from meshes import Mesh, load, face_front, stand, solid
from preview_any import turn
import assemble as A
import raptor_parts as R
import raptor_eyes as E

SOURCE = 'borealopelta/raw_11.glb'
LONG = 5.5
SLIM, LOW, BELLY = .88, .94, .70        # width, height, and how much of the depth below the middle stays: the raw body would weigh 2.2 tonnes
FAT = .97                               # density of a living animal compared with water
# The mouth line as seen from the side: how far forward, and how high. The corner is the last one.
MOUTH = np.array([(-2.76, .748), (-2.68, .753), (-2.62, .761), (-2.58, .768), (-2.54, .776), (-2.50, .788), (-2.47, .799), (-2.43, .810), (-2.38, .818)])
CORNER = -2.42
EYE_AT, EYE = (.915, -2.495), .024      # height and place of the eye, radius of the ball
BONES = {'body': (0, 1.02, -.32), 'chest': (0, .98, -.95), 'neck': (0, .92, -1.62), 'neck2': (0, .90, -1.90), 'head': (0, .90, -2.16), 'jaw': (0, .835, -2.37),
    'tail0': (0, 1.02, .22), 'tail1': (0, .95, .72), 'tail2': (0, .88, 1.22), 'tail3': (0, .85, 1.72), 'tail4': (0, .85, 2.20),
    'arm0': (-.33, .92, -1.52), 'fore0': (-.34, .54, -1.40), 'hand0': (-.34, .15, -1.56), 'thigh0': (-.34, 1.04, -.24), 'shin0': (-.37, .60, -.30), 'foot0': (-.35, .21, -.02), 'toes0': (-.35, .08, -.14),
    'arm1': (.33, .92, -1.36), 'fore1': (.34, .54, -1.26), 'hand1': (.33, .15, -1.38), 'thigh1': (.36, 1.04, -.34), 'shin1': (.41, .60, -.40), 'foot1': (.37, .21, -.22), 'toes1': (.39, .08, -.34)}
MID, RINGS = .96, (-1.19, .14)           # height of the middle of the trunk, and where the saddle is measured: first place and step
LEGS = ('arm', 'fore', 'hand', 'thigh', 'shin', 'foot', 'toes')
PARENT = {'body': None, 'chest': 'body', 'neck': 'chest', 'neck2': 'neck', 'head': 'neck2', 'jaw': 'head', 'tail0': 'body', **{'tail%d' % i: 'tail%d' % (i - 1) for i in range(1, 5)},
    **{a + str(i): b + (str(i) if b not in ('body', 'chest') else '') for i in (0, 1) for a, b in (('arm', 'chest'), ('fore', 'arm'), ('hand', 'fore'), ('thigh', 'body'), ('shin', 'thigh'), ('foot', 'shin'), ('toes', 'foot'))}}
TIP = np.array([0, .855, 2.70])


def cores():
    """The rods inside the body that belong to each joint: from, to, thickness."""
    g = lambda n: np.array(BONES[n], float)
    c = {'body': [((0, 1.04, -.62), (0, 1.06, .05), .30), ((0, .80, -.66), (0, .86, -.10), .33)], 'chest': [((0, .98, -1.45), (0, 1.00, -.95), .28), ((0, .80, -1.35), (0, .80, -1.0), .30)], 'neck': [(g('neck'), g('neck2'), .15)], 'neck2': [(g('neck2'), g('head'), .13)],
        'head': [((0, .88, -2.24), (0, .86, -2.62), .07)], 'jaw': [((0, .73, -2.42), (0, .73, -2.60), .03)]}
    for i in range(5): c['tail%d' % i] = [(g('tail%d' % i), g('tail%d' % (i + 1)) if i < 4 else TIP, (.24, .18, .12, .08, .05)[i])]
    for i in '01':
        for n, to, r in (('arm', 'fore', .09), ('fore', 'hand', .08), ('thigh', 'shin', .12), ('shin', 'foot', .09), ('foot', 'toes', .07)): c[n + i] = [(g(n + i), g(to + i), r)]
        c['hand' + i] = [(g('hand' + i) + [0, -.05, 0], g('hand' + i) + [0, -.10, -.05], .07)]; c['toes' + i] = [(g('toes' + i) + [0, -.02, .02], g('toes' + i) + [0, -.03, -.10], .06)]
    return c


def colors(im):
    """The raw model makes the back nearly black and the belly greenish. This brings both back to the picture, along a curve, so nothing is clipped."""
    c = np.asarray(im).astype(float); light = c.mean(2, keepdims=True); new = 121 * (light / 126) ** .58; k = A.ramp(light, 30, 125)
    tint = np.array([78, 52, 43.]) / 57.7 * (1 - k) + np.array([148, 122, 92.]) / 120.7 * k; own = c / np.maximum(light, 4); return Image.fromarray(np.clip(new * (tint * .7 + own * .3), 0, 255).astype(np.uint8))


def real_skin(m, P0, uv, f, q, flat):
    """The lids get the picture of the skin right below them instead of one flat color."""
    mid = P0[m.F].mean(1); tree = cKDTree(mid); uv = list(uv); q = list(q); f = [tuple(t) for t in f]; n = 0
    for i, t in enumerate(f):
        if not all(np.allclose(uv[k], flat) for k in t): continue
        p = np.array([q[k] for k in t]); a, b, c = P0[m.F[tree.query(p.mean(0))[1]]]; T = m.UV[m.F[tree.query(p.mean(0))[1]]]; e = np.linalg.lstsq(np.c_[b - a, c - a], (p - a).T, rcond=None)[0].T.clip(-.15, 1.15); at = len(q)
        for v, (s, r) in zip(p, e): q.append(v); uv.append(T[0] + (T[1] - T[0]) * s + (T[2] - T[0]) * r)
        f[i] = (at, at + 1, at + 2); n += 1
    print('  lids: %d triangles with real skin' % n); return np.array(q), np.array(uv), np.array(f)


def even_out(P, W, names):
    """Left and right legs get the same standing pose: the average of both."""
    old = {n: np.array(BONES[n], float) for n in names}; want = {}; child = {'arm': 'fore', 'fore': 'hand', 'thigh': 'shin', 'shin': 'foot', 'foot': 'toes'}; mid = lambda n: (old[n + '0'] * [-1, 1, 1] + old[n + '1']) / 2
    for i in '01':
        for n, to in child.items(): want[n + i] = (mid(to) - mid(n)) * [-1 if i == '0' else 1, 1, 1]
    rot, new = {}, {}
    for n in names:
        p = PARENT[n]; start = mid(n[:-1]) * [-1 if n[-1] == '0' else 1, 1, 1] if n[:-1] in ('arm', 'thigh') else None
        new[n] = start if start is not None else old[n] if p is None else new[p] + (want[p] if p in want else old[n] - old[p]); rot[n] = R.turn_between(old[child[n[:-1]] + n[-1]] - old[n], want[n]) if n in want else np.eye(3)
    out = np.zeros_like(P)
    for b, n in enumerate(names): out += W[:, b:b + 1] * ((P - old[n]) @ rot[n].T + new[n])
    return out, new


def volume(P, F):
    a, b, c = (P[F[:, i]] for i in range(3)); return abs(np.einsum('ij,ij', a, np.cross(b, c))) / 6


def measure(P, F):
    """Numbers for creatures.json: the thickness along the body, and the outline of the trunk for the saddle (the farthest skin every 15 degrees)."""
    g, lo = solid(P, F, .02); c = lo + (np.argwhere(g) + .5) * .02
    for z in (-2.45, -1.95, -1.45, -.95, -.45, .05, .55, 1.1, 1.7, 2.3):
        q = c[(np.abs(c[:, 2] - z) < .05) & ((c[:, 1] > .5) | (np.abs(c[:, 0]) < .12))]; print('  forward %5.2f: from %.2f to %.2f m high, middle %.2f, half width %.2f, as a round piece %.2f' % (-z, q[:, 1].min(), q[:, 1].max(), q[:, 1].mean(), np.abs(q[:, 0]).max(), np.sqrt(len(q) * 8e-6 / .1 / np.pi)))
    rng = np.random.default_rng(1); a, b, c = (P[F[:, i]] for i in range(3)); size = np.linalg.norm(np.cross(b - a, c - a), axis=1); f = rng.choice(len(F), 900000, p=size / size.sum()); u, v = rng.random((2, 900000)); s = u + v > 1; u[s], v[s] = 1 - u[s], 1 - v[s]
    Q = a[f] + (b - a)[f] * u[:, None] + (c - a)[f] * v[:, None]; way = np.degrees(np.arctan2(np.abs(Q[:, 0]), Q[:, 1] - MID)); far = np.hypot(Q[:, 0], Q[:, 1] - MID)
    for k in range(6): z = RINGS[0] + k * RINGS[1]; print('      ' + str([round(float(np.quantile(far[(np.abs(way - t) < 7.5) & (np.abs(Q[:, 2] - z) < .07)], .99)), 3) for t in range(0, 181, 15)]) + ',')


def long_spines(P):
    """The spine at each shoulder is the longest piece of armour in the fossil, but the picture shows it from its end, so the raw model has only a stub there.
    This draws the stub out to about 60 cm, outwards and then curving backwards. Returns which points belong to it."""
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]; off = np.hypot((y - .845) / .15, (z + 1.25) / .20); t = np.clip((x - .53) / .26, 0, 1) * A.ramp(off, 1.15, .75); s = np.sign(P[:, 0])
    P[:] = P + np.c_[s * .20 * t, .05 * t ** 2, .44 * t ** 1.7]; print('  shoulder spines: %d points, tip %.2f m from the middle and %.2f m further back' % ((t > 0).sum(), np.abs(P[t > .8, 0]).max(), .44)); return t > 0


def build():
    print('borealopelta'); m, _ = load(A.RAW + SOURCE); turn(face_front(m)); stand(m, long=LONG); m.P[:, 0] -= np.median(m.P[np.abs(m.P[:, 2]) < 1, 0]); long_spines(m.P); whole = (m.P.copy(), m.F.copy()); raw = volume(m.P, m.F); names = list(BONES)
    # One picture for the whole animal, with a strip for the mouth and the eyes at the bottom.
    S, bar = 2048, 64; flats = {'gum': ('3a1a1c', .45), 'tongue': ('8a4a4c', .4), 'lid': ('4a3a30', .6), 'rim': ('14100f', .35), 'eye': ('000000', .05)}; patch = {n: ((i + .5) / 5, 1 - bar / S / 2) for i, n in enumerate(flats)}; sheets = {}
    E.PLACE, E.R, E.TILT, E.PUPIL, E.INNER, E.OUTER = EYE_AT, EYE, 2, (.46, .42), (150, 92, 40.), (78, 42, 20.)
    for key in ('color', 'orm', 'normal'):
        a = Image.new('RGB', (S, S), (128, 128, 255) if key == 'normal' else (255, 90, 0)); im = m.images[key].convert('RGB').resize((S, S - bar), Image.LANCZOS); a.paste(colors(im) if key == 'color' else im, (0, 0))
        if key != 'normal': [a.paste('#' + c if key == 'color' else (255, int(r * 255), 0), (i * S // 5, S - bar, (i + 1) * S // 5 + 1, S)) for i, (c, r) in enumerate(flats.values())]
        if key == 'color': a.paste(E.iris(bar), (int(patch['eye'][0] * S) - bar // 2, S - bar))
        sheets[key] = a
    orm = np.asarray(sheets['orm']).copy(); orm[..., 2] //= 8; orm[:S - bar, :, 1] = np.clip(orm[:S - bar, :, 1].astype(int) + 25, 140, 235); sheets['orm'] = Image.fromarray(orm); m.UV = m.UV * [1, 1 - bar / S]; m.images = sheets
    # The jaw: the head is bent until the mouth line is level, cut there, and bent back.
    R.LIP, R.CORNER = .78, CORNER; line = lambda z: np.interp(z, MOUTH[:, 0], MOUTH[:, 1]); near = lambda P: A.ramp(P[:, 2], -2.20, -2.34); bend = lambda P, s: P + np.c_[np.zeros(len(P)), s * (line(P[:, 2]) - R.LIP) * near(P), np.zeros(len(P))]
    m.P = bend(m.P, -1); m, jaw, edge = R.cut_mouth(m); q, uv, f, low = R.mouth_inside(edge, patch, teeth=False); m.P = bend(m.P, 1); q = bend(q, 1); print('  mouth cut through %d triangles, %.2f m long' % (len(edge), CORNER - m.P[:, 2].min()))
    before = m.P.copy(); q2, uv2, f2 = E.build(m, patch, bar / S / 2); q2, uv2, f2 = real_skin(m, before, uv2, f2, q2, patch['lid']); f = np.concatenate([f, f2 + len(q)]); q = np.concatenate([q, q2]); uv = np.concatenate([uv, uv2]); low = np.r_[low, np.zeros(len(q2), bool)]
    bones = [(a, -1 if PARENT[a] is None else names.index(PARENT[a]), BONES[a]) for a in names]; at = {a: i for i, a in enumerate(names)}; never = np.zeros((len(m.P), len(names)), bool)
    for a in names:
        if a[:-1] in LEGS: never[:, at[a]] = (m.P[:, 0] * (-1 if a[-1] == '0' else 1) < .04) | (m.P[:, 1] > 1.25) | ((np.abs(m.P[:, 0]) > .58) & (m.P[:, 1] > .68) & (m.P[:, 2] < -.6))  # the shoulder spines stay with the chest
    W = A.weigh(m.P, m.F, bones, cores(), .024, .060, whole, never); x, y, z = m.P.T
    up = A.ramp(z, -2.06, -2.20); W = W * (1 - up)[:, None]; W[:, at['head']] += up; chin = np.where(jaw, A.ramp(z, CORNER + .05, CORNER - .05), 0); W = W * (1 - chin)[:, None]; W[:, at['jaw']] += chin
    for i, k in (('0', -1), ('1', 1)):
        for a, high, low_y in (('toes', .15, .07), ('hand', .20, .11)):
            mine = (x * k > 0) & (y < .3) & ((z > -.9) if a == 'toes' else (z < -.9)); t = A.ramp(y, high, low_y) * mine; W = W * (1 - t)[:, None]; W[:, at[a + i]] += t
    n = len(m.P); Q = np.zeros((len(q), len(names))); Q[low, at['jaw']] = 1; Q[~low, at['head']] = 1; W = np.concatenate([W, Q]); W /= W.sum(1, keepdims=True); body = len(m.F); m = Mesh(np.concatenate([m.P, q]), None, np.concatenate([m.UV, uv]), np.concatenate([m.F, f + n]), sheets)
    m.P, new = even_out(m.P, W, names); floor = np.percentile(m.P[:, 1], .05); m.P[:, 1] -= floor; J = np.array([new[a] for a in names]) - [0, floor, 0]
    # Lighter: a little narrower and lower, and less belly. The legs keep their length below the belly.
    trunk = W[:, [at['body'], at['chest']]].sum(1) + .5 * W[:, [at['neck'], at['tail0']]].sum(1); under = np.maximum(.95 - m.P[:, 1], 0); m.P[:, 1] += under * (1 - BELLY) * trunk
    m.P *= [SLIM, LOW, 1]; J *= [SLIM, LOW, 1]; bones = [(a, p, tuple(j)) for (a, p, _), j in zip(bones, J)]
    now = volume(m.P, m.F[:body]); P = m.P; mid = np.abs(P[:, 2] + .6) < .5; print('  volume %.2f m3 (raw %.2f), about %.0f kg; %.2f long, back %.2f m high, %.2f m wide, belly at %.2f m; hip joint at %.2f m, shoulder joint at %.2f m' % (now, raw, now * 1000 * FAT, np.ptp(P[:, 2]), P[:, 1].max(), np.ptp(P[:, 0]), P[mid & (np.abs(P[:, 0]) < .1), 1].min(), J[at['thigh0'], 1], J[at['arm0'], 1]))
    for a in ('hand0', 'hand1', 'toes0', 'toes1', 'head'): print('   ', a, J[at[a]].round(2).tolist())
    A.save('borealopelta', m, bones, W); measure(m.P, m.F[:body])


if __name__ == '__main__': build()
