"""Sauroposeidon: gives the model from the picture its real size and a believable width, puts all four legs in the same standing pose, lengthens neck and tail a little,
adds scales and real eyes, and fits the joints. Everything is measured on the raw body at RAW_WIDE metres, as wide as it is in the picture with the neck raised.    usage: sauroposeidon.py"""
import numpy as np
from PIL import Image
from scipy import sparse
from meshes import Mesh, load, face_front, stand, solid
import assemble as A
import raptor_parts as R
import raptor_eyes as E
import tenontosaurus as T

RAW_WIDE = 23.0
SLIM = .78                              # the picture shows no width, and the raw trunk would weigh far more than what studies say
LONGER = .08                            # the picture is 26.5 m along the body; neck and tail get this much longer, for 28 m
DENSITY = 800                           # kg per m3: sauropods were full of air sacs (Wedel 2005)
EYE_PLACE, EYE_R = (12.74, -10.75), .058
SIDE = lambda x, y, z: {'0': (-x, y, z), '1': (x, y, z)}
# The joints as the legs stand in the picture, and where they go
LEGS = {'arm0': (-1.05, 4.60, -2.55), 'fore0': (-1.33, 2.65, -2.22), 'hand0': (-1.31, .75, -2.15), 'arm1': (1.05, 4.60, -2.55), 'fore1': (1.33, 2.65, -2.30), 'hand1': (1.26, .75, -3.00),
    'thigh0': (-1.00, 4.30, 1.45), 'shin0': (-1.34, 2.30, 1.95), 'foot0': (-1.31, .72, 2.84), 'thigh1': (1.00, 4.30, 1.40), 'shin1': (1.43, 2.30, 1.02), 'foot1': (1.49, .72, 1.08)}
STAND = {n + i: p for n, q in {'arm': (1.05, 4.60, -2.55), 'fore': (1.33, 2.65, -2.30), 'hand': (1.29, .75, -2.58), 'thigh': (1.00, 4.30, 1.42), 'shin': (1.38, 2.30, 1.36), 'foot': (1.40, .72, 1.66)}.items() for i, p in SIDE(*q).items()}
BONES = {'body': (0, 4.50, 1.20), 'chest': (0, 4.85, -1.00), 'neck0': (0, 5.95, -3.40), 'neck1': (0, 7.05, -4.75), 'neck2': (0, 8.30, -5.98), 'neck3': (0, 9.55, -6.87), 'neck4': (0, 10.80, -7.68), 'neck5': (0, 11.88, -8.58), 'neck6': (0, 12.38, -9.32), 'head': (0, 12.66, -10.12),
    'tail0': (0, 4.10, 3.00), 'tail1': (0, 4.02, 4.30), 'tail2': (0, 3.74, 5.55), 'tail3': (0, 3.46, 6.75), 'tail4': (0, 3.20, 7.95), 'tail5': (0, 3.03, 9.05), 'tail6': (0, 2.80, 10.10), **LEGS}
PARENT = {'body': None, 'chest': 'body', 'neck0': 'chest', **{'neck%d' % i: 'neck%d' % (i - 1) for i in range(1, 7)}, 'head': 'neck6', 'tail0': 'body', **{'tail%d' % i: 'tail%d' % (i - 1) for i in range(1, 7)},
    **{a + i: b + (i if b not in ('body', 'chest') else '') for i in '01' for a, b in (('arm', 'chest'), ('fore', 'arm'), ('hand', 'fore'), ('thigh', 'body'), ('shin', 'thigh'), ('foot', 'shin'))}}
CHILD = {'arm': 'fore', 'fore': 'hand', 'thigh': 'shin', 'shin': 'foot'}
TIP = np.array([0, 2.38, 11.40])


def cores():
    g = lambda n: np.array(BONES[n], float)
    c = {'body': [((0, 4.3, -.1), (0, 4.3, 2.4), .9)], 'chest': [((0, 4.9, -2.7), (0, 4.7, -1.1), .9)], 'head': [((0, 12.72, -10.4), (0, 12.5, -11.2), .2)]}
    for i in range(7):
        c['neck%d' % i] = [(g('neck%d' % i), g('neck%d' % (i + 1)) if i < 6 else g('head'), (.62, .52, .44, .38, .34, .30, .28)[i])]; c['tail%d' % i] = [(g('tail%d' % i), g('tail%d' % (i + 1)) if i < 6 else TIP, (.55, .42, .36, .28, .20, .14, .09)[i])]
    for i in '01':
        for n, to, r in (('arm', 'fore', .38), ('fore', 'hand', .30), ('thigh', 'shin', .42), ('shin', 'foot', .30)): c[n + i] = [(g(n + i), g(to + i), r)]
        for n in ('hand', 'foot'): c[n + i] = [(g(n + i) + [0, -.15, 0], g(n + i) + [0, -.5, -.1], .35)]
    return c


def even_out(P, W, names):
    """All four legs go from the walking pose of the picture to one standing pose. A bone that is a little longer than its twin gets the same length."""
    old = {n: np.array(BONES[n], float) for n in names}; new, out = {}, np.zeros_like(P)
    for b, n in enumerate(names):
        new[n] = np.array(STAND.get(n, BONES[n]), float); M = np.eye(3)
        if n[:-1] in CHILD:
            to = CHILD[n[:-1]] + n[-1]; a, want = old[to] - old[n], np.array(STAND[to]) - STAND[n]; u = a / np.linalg.norm(a); M = R.turn_between(a, want) @ (np.eye(3) + (np.linalg.norm(want) / np.linalg.norm(a) - 1) * np.outer(u, u))
        out += W[:, b:b + 1] * ((P - old[n]) @ M.T + new[n])
    return out, new


def proportions(P):
    """A narrower trunk, and a slightly longer neck and tail."""
    P = np.array(P, float); z = P[:, 2]; head = A.ramp(z, -9.4, -10.2) * A.ramp(P[:, 1], 9, 11)
    k = SLIM + (.90 - SLIM) * np.maximum(A.ramp(z, -3.6, -6.5), A.ramp(z, 4.0, 8.0)); k = k + (1 - k) * head; P[:, 0] *= k
    far = np.maximum(z - 3.0, 0); P[:, 2] += LONGER * far * A.ramp(far, 0, 1.5)
    way = np.array([0, .76, -.65]); s = np.maximum((P - [0, 6.2, -3.7]) @ way, 0); s = s * A.ramp(s, 0, 1.5) * A.ramp(z, -2.5, -3.5); return P + LONGER * s[:, None] * way


def finer(m, where, times):
    """Cuts every triangle of the head in four, so that the eyes have skin to sit in."""
    for _ in range(times):
        k = where(m.P[m.F].mean(1)); P, N, UV, F, new = [m.P], [m.N], [m.UV], [m.F[~k]], {}; f = m.F[k]; e = np.sort(np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]), 1); u, back = np.unique(e, axis=0, return_inverse=True); back = back.ravel() + len(m.P); n = len(f); ab, bc, ca = back[:n], back[n:2 * n], back[2 * n:]
        for l, v in ((P, m.P), (N, m.N), (UV, m.UV)): l.append((v[u[:, 0]] + v[u[:, 1]]) / 2)
        F += [np.c_[f[:, 0], ab, ca], np.c_[f[:, 1], bc, ab], np.c_[f[:, 2], ca, bc], np.c_[ab, bc, ca]]
        # Triangles next to the finer ones are cut in two, or gaps would show.
        P, N, UV, F = (np.concatenate(x) for x in (P, N, UV, F)); mid = {tuple(a): i + len(m.P) for i, a in enumerate(u)}; out = []
        for t in F:
            hit = [(i, mid.get((min(t[i], t[(i + 1) % 3]), max(t[i], t[(i + 1) % 3])))) for i in range(3)]; hit = [h for h in hit if h[1] is not None]
            if not hit: out.append(tuple(t)); continue
            poly = []
            for i in range(3):
                poly.append(t[i]); poly += [h[1] for h in hit if h[0] == i]
            start = next(i for i, v in enumerate(poly) if v >= len(m.P)); poly = poly[start:] + poly[:start]; out += [(poly[0], poly[i], poly[i + 1]) for i in range(1, len(poly) - 1)]
        m = Mesh(P, N, UV, np.array(out), m.images)
    return m


def softer(P, F, W, times):
    """Spreads the weights over the skin around each point, more often where "times" is higher."""
    _, first, same = np.unique(np.round(P / 1e-5).astype(np.int64), axis=0, return_index=True, return_inverse=True); same = same.ravel(); n = len(first); f = same[F]; e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); N = sparse.csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)); N.data[:] = 1; N = sparse.diags(1 / np.maximum(np.asarray(N.sum(1)).ravel(), 1)) @ N; W = W[first]; times = times[first]
    for i in range(int(times.max())): k = (times > i)[:, None] * .5; W = W * (1 - k) + (N @ W) * k
    return W[same]


def eyes(m, patch, half):
    """raptor_eyes.py is made for a small eye, so the animal shrinks for a moment."""
    k = .034 / EYE_R; E.R, E.PLACE, E.TILT, E.PUPIL, E.INNER, E.OUTER = .034, tuple(np.array(EYE_PLACE) * k), 2, (.46, .44), (150, 96, 44.), (84, 48, 24.)
    m.P = m.P * k; q, uv, f = E.build(m, patch, half); m.P = m.P / k; return q / k, uv, f


def rings(P, F, middle, start, step, count):
    """The outline of the trunk for a saddle: see world/saddle.gd. The legs are left out."""
    t = P[F]; out = []
    for i in range(count):
        z = start + step * i; row = []
        for d in range(0, 181, 15):
            far = 0
            for s in (-1, 1):
                way = np.array([s * np.sin(np.radians(d)), np.cos(np.radians(d)), 0]); o = np.array([0, middle, z]); a, b, c = t[:, 0], t[:, 1], t[:, 2]; e1, e2 = b - a, c - a; h = np.cross(way, e2); det = (e1 * h).sum(1); det = np.where(np.abs(det) < 1e-12, 1e-12, det); u = ((o - a) * h).sum(1) / det; q = np.cross(o - a, e1); v = (q @ way) / det; l = (e2 * q).sum(1) / det; ok = (u >= 0) & (v >= 0) & (u + v <= 1) & (l > .3)
                if ok.any(): far = max(far, l[ok].min())
            row.append(round(float(far), 3))
        out.append(row)
    return out


def build(seed='s11'):
    print('sauroposeidon'); m, _ = load(A.RAW + 'sauroposeidon/' + seed + '.glb'); face_front(m); stand(m, long=RAW_WIDE); m.P[:, 2] -= (m.P[:, 2].max() + m.P[:, 2].min()) / 2; neck = m.P[np.abs(m.P[:, 2] + 6) < 1, 0]; m.P[:, 0] -= (neck.max() + neck.min()) / 2; m.N = A.smooth_normals(m.P, m.F)
    T.scales(m, lambda p: .075 + .035 * A.ramp(p[:, 1], 3.0, .8) - .035 * A.ramp(p[:, 1], 10.5, 12.0), .10, 5)
    m = finer(m, lambda c: (c[:, 2] < -10.2) & (c[:, 1] > 11.5), 1); print('  %d triangles with a finer head' % len(m.F)); S, bar = 2048, 32; names = list(BONES); n = len(m.P)
    whole = (m.P.copy(), m.F.copy()); tone = np.asarray(m.images['color']).astype(float); d = np.hypot(m.P[:, 1] - EYE_PLACE[0], m.P[:, 2] - EYE_PLACE[1]); k = (d > .08) & (d < .25); lid = np.median(tone[(m.UV[k, 1] * S).astype(int).clip(0, S - 1), (m.UV[k, 0] * S).astype(int).clip(0, S - 1)], 0) * .8
    colors = {'lid': ('%02x%02x%02x' % tuple(int(v) for v in lid), .75), 'rim': ('14100f', .4), 'eye': ('000000', .05)}; patch = {c: ((i + .5) / 4, 1 - bar / S / 2) for i, c in enumerate(colors)}; q, uv, f = eyes(m, patch, bar / S / 2)
    bones = [(a, -1 if PARENT[a] is None else names.index(PARENT[a]), BONES[a]) for a in names]; at = {a: i for i, a in enumerate(names)}; never = np.zeros((n, len(names)), bool)
    for a in LEGS: never[:, at[a]] = m.P[:, 0] * (-1 if a[-1] == '0' else 1) < .05
    W = A.weigh(m.P, m.F, bones, cores(), .09, .34, whole, never); y, z = m.P[:, 1], m.P[:, 2]
    for i, s in (('0', -1), ('1', 1)):
        for a in ('hand', 'foot'):
            t = A.ramp(y, 1.0, .5) * ((m.P[:, 0] * s > 0) & ((z > -.5) == (a == 'foot'))); W = W * (1 - t)[:, None]; W[:, at[a + i]] += t
    for a in LEGS: W[:, at[a]] *= A.ramp(m.P[:, 0] * (-1 if a[-1] == '0' else 1), 0, .6)  # the skin between two legs belongs to the trunk, or it tears when they part
    W = softer(m.P, m.F, W / W.sum(1, keepdims=True), 14 * (np.abs(m.P[:, 0]) < .9) * (y < 4.5) * (y > 1.2)); up = A.ramp(z, -9.95, -10.35) * (y > 11.5); W = W * (1 - up)[:, None]; W[:, at['head']] += up
    Q = np.zeros((len(q), len(names))); Q[:, at['head']] = 1; m.P = np.concatenate([m.P, q]); W = np.concatenate([W, Q]); W /= W.sum(1, keepdims=True); m.F = np.concatenate([m.F, f + n])
    P, new = even_out(m.P, W, names); P = proportions(P); J = proportions(np.array([new[a] for a in names])); floor = np.percentile(P[P[:, 1] < .5, 1], 1); P[:, 1] -= floor; J[:, 1] -= floor; middle = (J[at['hand0'], 2] + J[at['foot0'], 2]) / 2; P[:, 2] -= middle; J[:, 2] -= middle; m.P = P
    sheets = {}
    for key in ('color', 'orm', 'normal'):
        a = Image.new('RGB', (S, S), (128, 128, 255) if key == 'normal' else (255, 90, 0)); a.paste(m.images[key].convert('RGB').resize((S, S - bar), Image.LANCZOS), (0, 0))
        if key != 'normal': [a.paste('#' + c if key == 'color' else (255, int(r * 255), 0), (i * S // 4, S - bar, (i + 1) * S // 4, S)) for i, (c, r) in enumerate(colors.values())]
        if key == 'color': a.paste(E.iris(bar), (int(patch['eye'][0] * S) - bar // 2, S - bar))
        sheets[key] = a
    orm = np.asarray(sheets['orm']).copy(); orm[..., 2] //= 8; orm[:S - bar, :, 1] = np.clip(orm[:S - bar, :, 1], 165, 240); sheets['orm'] = Image.fromarray(orm); m.images = sheets; m.UV = np.concatenate([m.UV * [1, 1 - bar / S], uv]); m.N = None
    bones = [(a, p, tuple(j)) for (a, p, _), j in zip(bones, J)]; g, lo = solid(m.P, m.F, .06); v = g.sum() * .06 ** 3; line = lambda *ns: np.linalg.norm(np.diff(np.array([J[at[a]] for a in ns]), axis=0), axis=1).sum(); tip = m.P[m.P[:, 2].argmax()]; nose = m.P[m.P[:, 2].argmin()]
    tail = line(*['tail%d' % i for i in range(7)]) + np.linalg.norm(tip - J[at['tail6']]); neck = line(*['neck%d' % i for i in range(7)], 'head') + np.linalg.norm(nose - J[at['head']]); trunk = np.linalg.norm(J[at['neck0']] - J[at['tail0']])
    print('  along the body %.1f m (head and neck %.1f, trunk %.1f, tail %.1f); in a straight line %.1f m; highest point %.1f m' % (tail + neck + trunk, neck, trunk, tail, np.ptp(m.P[:, 2]), m.P[:, 1].max()))
    print('  volume %.1f m3, about %.0f t; back at the shoulders %.2f m, at the hips %.2f m, widest %.2f m' % (v, v * DENSITY / 1000, m.P[np.abs(m.P[:, 2] - J[at['arm0'], 2]) < .2, 1].max(), m.P[np.abs(m.P[:, 2] - J[at['thigh0'], 2]) < .2, 1].max(), np.ptp(m.P[:, 0])))
    for zz in np.arange(-13, 14, 1.0):
        sl = np.nonzero(g[:, :, int((zz - lo[2]) / .06)]) if 0 <= int((zz - lo[2]) / .06) < g.shape[2] else ([], [])
        if len(sl[0]): mid = np.abs(lo[0] + sl[0] * .06) < .25; yy = lo[1] + sl[1] * .06; print('    at %+.0f m: %.2f to %.2f m high in the middle, %.2f m wide' % (-zz, yy[mid].min() if mid.any() else 0, yy[mid].max() if mid.any() else 0, (np.ptp(sl[0]) + 1) * .06))
    for a in names: print('   ', a, J[at[a]].round(2).tolist(), end='')
    print('\n  saddle rings', rings(m.P, m.F, 5.0, -1.1, .36, 5)); A.save('sauroposeidon', m, bones, W)


if __name__ == '__main__': build()
