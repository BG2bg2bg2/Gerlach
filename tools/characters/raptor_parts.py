"""The raptor from the picture: cuts the jaw free, adds a mouth with teeth, evens out the legs, straightens the tail and fits the joints."""
import math
import numpy as np
from PIL import Image
from meshes import Mesh, load, face_front, stand
import assemble as A
import raptor_eyes, feathers

LIFT = 1.9                              # how much lighter the skin gets
LIP, CORNER = 1.470, -1.200             # height of the mouth line, and where the mouth ends
BONES = {'body': (0, 1.02, .05), 'neck': (0, 1.09, -.64), 'neck2': (0, 1.25, -.89), 'head': (0, 1.46, -1.06), 'jaw': (0, 1.462, -1.165),
    'tail0': (-.010, 1.02, .44), 'tail1': (-.070, 1.00, .80), 'tail2': (-.155, 1.01, 1.10), 'tail3': (-.245, 1.000, 1.38),
    'arm0': (-.170, .960, -.610), 'fore0': (-.270, .810, -.620), 'hand0': (-.280, .710, -.760), 'thigh0': (-.180, 1.00, -.020), 'shin0': (-.300, .580, -.255), 'foot0': (-.255, .350, .030), 'toes0': (-.310, .070, -.030),
    'arm1': (.170, .960, -.610), 'fore1': (.270, .810, -.620), 'hand1': (.280, .710, -.760), 'thigh1': (.180, 1.00, -.020), 'shin1': (.300, .600, -.320), 'foot1': (.270, .345, -.085), 'toes1': (.325, .070, -.195)}
PARENT = {'body': None, 'neck': 'body', 'neck2': 'neck', 'head': 'neck2', 'jaw': 'head', 'tail0': 'body', 'tail1': 'tail0', 'tail2': 'tail1', 'tail3': 'tail2',
    **{'%s%d' % (a, i): ('%s%d' % (b, i) if b != 'body' else b) for i in (0, 1) for a, b in (('arm', 'body'), ('fore', 'arm'), ('hand', 'fore'), ('thigh', 'body'), ('shin', 'thigh'), ('foot', 'shin'), ('toes', 'foot'))}}
TIP = np.array([-.41, .92, 1.69])


def cores():
    g = lambda n: np.array(BONES[n], float); c = {'body': [((0, 1.05, -.45), (0, 1.01, .34), .14)], 'neck': [(g('neck') + [0, .02, 0], g('neck2'), .09)], 'neck2': [(g('neck2'), g('head'), .08)], 'head': [((0, 1.55, -1.08), (0, 1.55, -1.55), .06)], 'jaw': [((0, 1.41, -1.20), (0, 1.42, -1.50), .04)]}
    for i in range(4):
        c['tail%d' % i] = [(g('tail%d' % i), g('tail%d' % (i + 1)) if i < 3 else TIP, (.08, .06, .04, .025)[i])]
    for i, s in ((0, -1), (1, 1)):
        n = str(i); c['arm' + n] = [(g('arm' + n), g('fore' + n), .040)]; c['fore' + n] = [(g('fore' + n), g('hand' + n), .032)]; c['hand' + n] = [(g('hand' + n), g('hand' + n) + [0, -.09, -.05], .03)]
        c['thigh' + n] = [(g('thigh' + n) + [s * .03, -.05, 0], g('shin' + n), .085)]; c['shin' + n] = [(g('shin' + n), g('foot' + n), .050)]; c['foot' + n] = [(g('foot' + n), g('toes' + n), .040)]; c['toes' + n] = [(g('toes' + n) + [0, -.02, 0], g('toes' + n) + [0, -.03, -.12], .04)]
    return c


def cut_mouth(m):
    """Splits every triangle that crosses the mouth line, and returns the mesh plus which points belong to the jaw."""
    P, UV, F = list(map(tuple, m.P)), list(map(tuple, m.UV)), []; y = m.P[:, 1] - LIP; front = m.P[m.F][:, :, 2].max(1) < CORNER; lower = set(); edge = []; new = {}
    def between(a, b, under):
        key = (min(a, b), max(a, b), under)
        if key not in new:
            t = y[a] / (y[a] - y[b]); p = m.P[a] + (m.P[b] - m.P[a]) * t; p[1] = LIP - (.0015 if under else 0); new[key] = len(P); P.append(tuple(p)); UV.append(tuple(m.UV[a] + (m.UV[b] - m.UV[a]) * t))
            if under: lower.add(new[key])
        return new[key]
    for f, ahead in zip(m.F, front):
        up = [y[i] >= 0 for i in f]
        if not ahead or all(up) or not any(up):
            F.append(tuple(f)); continue
        k = next(i for i in range(3) if up[i] != up[(i + 1) % 3] and up[i] != up[(i + 2) % 3]); a, b, c = f[k], f[(k + 1) % 3], f[(k + 2) % 3]; alone = up[k]
        ab, ac = between(a, b, not alone), between(a, c, not alone); F.append((a, ab, ac)); ab2, ac2 = between(a, b, alone), between(a, c, alone); F += [(ab2, b, c), (ab2, c, ac2)]
        edge.append((np.array(P[new[(min(a, b), max(a, b), False)]]), np.array(P[new[(min(a, c), max(a, c), False)]])))
    P, UV, F = np.array(P), np.array(UV), np.array(F); jaw = np.zeros(len(P), bool); jaw[list(lower)] = True; n = len(m.P); jaw[:n] = (y < 0) & (m.P[:, 2] < CORNER + .06); return Mesh(P, None, UV, F, m.images), jaw, edge


def mouth_inside(edge, patch, teeth=True):
    """The roof and the floor of the mouth and the teeth. Returns points, texture places, triangles and which belong to the jaw."""
    P, UV, F, jaw = [], [], [], []
    def tri(a, b, c, out, color, low):
        if np.dot(np.cross(b - a, c - a), out) < 0: b, c = c, b
        for p in (a, b, c): P.append(p); UV.append(patch[color]); jaw.append(low)
        F.append((len(P) - 3, len(P) - 2, len(P) - 1))
    front = min(min(p[2], q[2]) for p, q in edge); deep = lambda z: math.sin(math.pi * np.clip((z - front) / (CORNER - front), .02, .98)) ** .5
    for p, q in edge:
        for low in (False, True):
            s = -1 if low else 1; a, b = p.copy(), q.copy(); a[1] = b[1] = LIP - (.0015 if low else 0); ma, mb = (np.array([v[0] * .55, LIP + s * (.034 if not low else .012) * deep(v[2]), v[2]]) for v in (a, b)); ca, cb = (np.array([0, LIP + s * (.040 if not low else .004) * deep(v[2]), v[2]]) for v in (a, b)); out = np.array([0, -s, 0.])
            tri(a, b, mb, out, 'gum', low); tri(a, mb, ma, out, 'gum', low); tri(ma, mb, cb, out, 'tongue' if low else 'gum', low); tri(ma, cb, ca, out, 'tongue' if low else 'gum', low)
    line = np.array([v for e in edge for v in e])
    for s in (-1, 1) if teeth else ():
        side = line[line[:, 0] * s > .004]; side = side[np.argsort(side[:, 2])]
        for low, count, long, wide in ((False, 13, .040, .0085), (True, 12, .030, .0070)):
            for i in range(count):
                z = front + .022 + (CORNER - .05 - front) * ((i + (.5 if low else 0)) / count); x = np.median(np.abs(side[np.argsort(np.abs(side[:, 2] - z))[:5], 0])) - .015; tall = long * (1 - .35 * abs(i / count - .3)) * (1 if i % 2 else .8); d = -1 if not low else 1
                if x < .006: continue
                mid = np.array([s * x, LIP - d * .012, z]); tip = mid + [0, d * (tall + .012), .007]; ring = [mid + np.array([math.cos(t) * wide * .8, 0, math.sin(t) * wide]) for t in np.linspace(0, 2 * math.pi, 7)[:-1]]
                for k in range(6):
                    a, b = ring[k], ring[(k + 1) % 6]; tri(a, b, tip, (a + b) / 2 - mid, 'tooth', low)
    return np.array(P), np.array(UV), np.array(F), np.array(jaw)


def turn_between(a, b):
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b); v = np.cross(a, b); c = a @ b; K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]]); return np.eye(3) + K + K @ K / (1 + c)


def even_out(P, W, names):
    """Puts both legs in the same standing pose and the tail straight behind the body."""
    old = {n: np.array(BONES[n], float) for n in names}; want = {}
    for i in (0, 1):
        s = np.array([-1 if i == 0 else 1, 1, 1]); mid = lambda n: (old[n + '0'] * [-1, 1, 1] + old[n + '1']) / 2; t, k, f, g = (mid(n) for n in ('thigh', 'shin', 'foot', 'toes')); k[0], f[0], g[0] = .265, .245, .270
        for n, v in (('thigh', k - t), ('shin', f - k), ('foot', g - f)): want['%s%d' % (n, i)] = v * s
    for i in range(4): want['tail%d' % i] = np.array([0, (.03, .03, .02, .01)[i], 1.0])
    child = {'thigh': 'shin', 'shin': 'foot', 'foot': 'toes'}; R, new = {}, {}
    for n in names:
        p = PARENT[n]; new[n] = old[n] if p is None else new[p] + (want[p] if p in want and p[:-1] in child else R[p] @ (old[n] - old[p])); R[n] = np.eye(3)
        if n in want:
            end = TIP if n == 'tail3' else old['tail%d' % (int(n[4]) + 1)] if n.startswith('tail') else old[child[n[:-1]] + n[-1]]; R[n] = turn_between(end - old[n], want[n])
    out = np.zeros_like(P)
    for b, n in enumerate(names): out += W[:, b:b + 1] * ((P - old[n]) @ R[n].T + new[n])
    return out, new


def build():
    print('raptor'); m, _ = load(A.RAW + 'raptor.glb'); stand(face_front(m), long=3.38); m.P[:, 0] += .01; 
    # The model has two blunt horns instead of a crest. They go down to the skull, and feathers.py grows a real crest there.
    skull = np.interp(m.P[:, 2], [-1.45, -1.30, -1.15, -1.02, -.90, -.80], [1.765, 1.765, 1.735, 1.665, 1.585, 1.500]); high = (m.P[:, 1] > skull) & (m.P[:, 2] > -1.45) & (m.P[:, 2] < -.80); m.P[high, 1] = skull[high] + (m.P[high, 1] - skull[high]) * .06; print('  horns: %d points moved' % high.sum())
    whole = (m.P.copy(), m.F.copy()); names = list(BONES)
    # A strip at the bottom of the texture for the mouth and the teeth
    S, bar = 2048, 160; colors = {'gum': ('2c1112', .5), 'tongue': ('6e3136', .4), 'tooth': ('e6dcc0', .30), 'lid': ('2f7a74', .45), 'rim': ('120c0d', .40), 'eye': ('000000', .06)}; sheets = {}; patch = {n: ((i + .5) / 6, 1 - bar / S / 2) for i, n in enumerate(colors)}
    colors['lid'] = ('4b423c', .5)
    for key in ('color', 'orm', 'normal'):
        a = Image.new('RGB', (S, S), (128, 128, 255) if key == 'normal' else (255, 90, 0)); a.paste(m.images[key].resize((S, S - bar), Image.LANCZOS), (0, 0))
        if key != 'normal':
            for i, (h, r) in enumerate(colors.values()): a.paste('#' + h if key == 'color' else (255, int(r * 255), 0), (i * S // 6, S - bar, (i + 1) * S // 6 + 1, S))
            if key == 'color': a.paste(raptor_eyes.iris(bar), (int(patch['eye'][0] * S) - bar // 2, S - bar))
        sheets[key] = a
    plain = sheets['color']
    # Skin is not metal, and it should shine like in the picture: lighter and more colorful, along a curve that keeps the highlights.
    top = np.asarray(sheets['color'])[:S - bar].astype(float) / 255; gray = top.mean(2, keepdims=True); top = np.clip(gray + (top - gray) * 1.28, 0, 1); top = LIFT * top / (1 + (LIFT - 1) * top); g = top.mean(2, keepdims=True); top = np.clip(g ** 1.12 * np.array([.95, .90, .86]) * .80 * (1 - .12) + top * .12, 0, 1) if feathers.os.environ.get('COAT', 'natural') == 'natural' else top; full = np.asarray(sheets['color']).copy(); full[:S - bar] = (top * 255).astype(np.uint8); sheets['color'] = Image.fromarray(full)
    orm = np.asarray(sheets['orm']).copy(); orm[:S - bar, :, 2] = orm[:S - bar, :, 2] // 5; orm[:S - bar, :, 1] = np.clip(orm[:S - bar, :, 1], 95, 215); sheets['orm'] = Image.fromarray(orm)
    m.UV = m.UV * [1, 1 - bar / S]; c = np.asarray(plain).astype(float) / 255; r, g, b = c[..., 0], c[..., 1], c[..., 2]; lit = np.clip((np.minimum(g, b) - r - .16) / .14, 0, 1) * np.clip((np.minimum(g, b) - .42) / .15, 0, 1); lit[S - bar:] = 0; lit *= feathers.os.environ.get('COAT', 'natural') != 'natural'
    sheets['glow'] = Image.fromarray((np.clip(c * lit[..., None] * 1.1, 0, 1) * 255).astype(np.uint8)); sheets['glow'].paste(Image.eval(raptor_eyes.iris(bar), lambda v: int(v * .30)), (int(patch['eye'][0] * S) - bar // 2, S - bar)); print('  glowing: %.2f%% of the skin' % (lit.mean() * 100))
    m, jaw, edge = cut_mouth(m); print('  mouth cut through %d triangles' % len(edge)); q, uv, f, low = mouth_inside(edge, patch)
    q2, uv2, f2 = raptor_eyes.build(m, patch, bar / S / 2); f = np.concatenate([f, f2 + len(q)]); q = np.concatenate([q, q2]); uv = np.concatenate([uv, uv2]); low = np.concatenate([low, np.zeros(len(q2), bool)])
    bones = [(n, -1 if PARENT[n] is None else names.index(PARENT[n]), BONES[n]) for n in names]; W = A.weigh(m.P, m.F, bones, cores(), .012, .045, whole); at = {n: i for i, n in enumerate(names)}; z, y = m.P[:, 2], m.P[:, 1]
    head = A.ramp(z, -1.02, -1.14) * (y > 1.15); W = W * (1 - head)[:, None]; W[:, at['head']] += head
    crest = (y > 1.64) & (z < -.85); W[crest] = 0; W[crest, at['head']] = 1
    chin = np.where(jaw, A.ramp(z, CORNER + .05, CORNER - .04), 0); W = W * (1 - chin)[:, None]; W[:, at['jaw']] += chin
    for i, s in ((0, -1), (1, 1)):
        side = m.P[:, 0] * s > 0; toes = A.ramp(y, .15, .07) * side * (y < .3); W = W * (1 - toes)[:, None]; W[:, at['toes%d' % i]] += toes
        for n in ('thigh', 'shin', 'foot', 'toes', 'arm', 'fore', 'hand'): W[m.P[:, 0] * s < -.02, at['%s%d' % (n, i)]] = 0
    W2 = np.zeros((len(q), len(names))); W2[low, at['jaw']] = 1; W2[~low, at['head']] = 1; n = len(m.P); m = Mesh(np.concatenate([m.P, q]), None, np.concatenate([m.UV, uv]), np.concatenate([m.F, f + n]), sheets); W = np.concatenate([W, W2]); W /= W.sum(1, keepdims=True)
    m.P, new = even_out(m.P, W, names); floor = np.percentile(m.P[:, 1], .05); m.P[:, 1] -= floor; bones = [(a, p, tuple(new[a] - [0, floor, 0])) for a, p, _ in bones]
    print('  toes at', [np.round(new['toes%d' % i] - [0, floor, 0], 3).tolist() for i in (0, 1)]); A.save('raptor', m, bones, W, feathers.grow(m, W, names, {a: np.array(p) for a, _, p in bones}, np.arange(len(m.P)) < n))
