"""Tenontosaurus: joins the detailed head to the body without a seam, slims the trunk, cuts the jaw free, adds fine scales, gives all legs the same standing pose and fits the joints.
Everything is measured on the raw body at 6.8 m; the finished animal is LONG metres.    usage: tenontosaurus.py"""
import os
import numpy as np
from PIL import Image
from scipy import ndimage
from scipy.spatial import cKDTree
from meshes import Mesh, load, face_front, stand, solid
from sculpt import _raster
import assemble as A
import raptor_parts as R
import raptor_eyes as E

RAW_LONG, LONG = 6.8, 6.5
SLIM = .80                              # the picture shows no width, and the raw trunk would weigh twice what studies say
HEAD_LONG = 1.224                       # length of the head piece, from its share of the picture
CUT, WAY = np.array([0, 1.34, -2.62]), np.array([0, .42, -.9075])  # where the head piece starts, and the direction of the neck
# The mouth in the portrait: share of the head piece from the nose, height in the head piece
MOUTH = np.array([(0, .688), (.053, .687), (.123, .692), (.157, .700), (.192, .705), (.227, .715), (.262, .719), (.30, .723), (.45, .730)])
CORNER_AT = .285
EYE_AT, EYE = (.263, .821), .031           # where the eye is in the head piece (share from the nose, height), and the radius of the ball
BONES = {'body': (0, 1.36, -.95), 'chest': (0, 1.24, -1.60), 'neck': (0, 1.22, -2.28), 'neck2': (0, 1.34, -2.58), 'head': (0, 1.53, -2.86), 'jaw': (0, 1.50, -2.98),
    'tail0': (0, 1.42, -.20), 'tail1': (0, 1.40, .50), 'tail2': (0, 1.35, 1.20), 'tail3': (0, 1.31, 1.90), 'tail4': (.01, 1.24, 2.60),
    'arm0': (-.27, 1.06, -2.14), 'fore0': (-.37, .62, -1.93), 'hand0': (-.235, .17, -2.11), 'thigh0': (-.24, 1.34, -.95), 'shin0': (-.38, .82, -.98), 'foot0': (-.315, .30, -.60), 'toes0': (-.35, .09, -.72),
    'arm1': (.27, 1.06, -2.12), 'fore1': (.37, .62, -1.93), 'hand1': (.26, .17, -2.05), 'thigh1': (.24, 1.34, -.95), 'shin1': (.385, .80, -1.14), 'foot1': (.35, .30, -.91), 'toes1': (.35, .09, -1.07)}
PARENT = {'body': None, 'chest': 'body', 'neck': 'chest', 'neck2': 'neck', 'head': 'neck2', 'jaw': 'head', 'tail0': 'body', **{'tail%d' % i: 'tail%d' % (i - 1) for i in range(1, 5)},
    **{a + str(i): b + (str(i) if b not in ('body', 'chest') else '') for i in (0, 1) for a, b in (('arm', 'chest'), ('fore', 'arm'), ('hand', 'fore'), ('thigh', 'body'), ('shin', 'thigh'), ('foot', 'shin'), ('toes', 'foot'))}}
TIP = np.array([.02, 1.09, 3.38])


def cores():
    g = lambda n: np.array(BONES[n], float)
    c = {'body': [((0, 1.34, -1.25), (0, 1.38, -.50), .28)], 'chest': [((0, 1.20, -2.02), (0, 1.24, -1.55), .25)], 'neck': [(g('neck'), g('neck2'), .13)], 'neck2': [(g('neck2'), g('head'), .11)], 'head': [((0, 1.58, -2.95), (0, 1.56, -3.25), .07)], 'jaw': [((0, 1.44, -3.02), (0, 1.46, -3.25), .03)]}
    for i in range(5): c['tail%d' % i] = [(g('tail%d' % i), g('tail%d' % (i + 1)) if i < 4 else TIP, (.20, .15, .11, .08, .03)[i])]
    for i in '01':
        for n, to, r in (('arm', 'fore', .085), ('fore', 'hand', .060), ('thigh', 'shin', .13), ('shin', 'foot', .075), ('foot', 'toes', .060)): c[n + i] = [(g(n + i), g(to + i), r)]
        c['hand' + i] = [(g('hand' + i) + [0, -.05, 0], g('hand' + i) + [0, -.12, -.10], .05)]; c['toes' + i] = [(g('toes' + i) + [0, -.02, .02], g('toes' + i) + [0, -.04, -.18], .06)]
    return c


def pixels(m):
    """Every used point of the color picture: where it is in the picture and on the animal."""
    S = m.images['color'].size[0]; who, bary = _raster(m.UV * S, m.F, S); y, x = np.nonzero(who >= 0); return who, y, x, (m.P[m.F[who[y, x]]] * bary[y, x][..., None]).sum(1)


def spread(im, who):
    """Fills the gaps between the patches, so that no dark seams show."""
    hole = ndimage.distance_transform_edt(who < 0, return_distances=False, return_indices=True); return im[hole[0], hole[1]]


def place_head(head, body):
    """The head piece shows the same animal at a known scale, so it only needs a small correction to lie on the body's own head."""
    P = head.P * HEAD_LONG / np.ptp(head.P[:, 2]); P[:, 2] += body.P[:, 2].min() - P[:, 2].min(); near = body.P[(body.P - CUT) @ WAY > 0]; P[:, 1] += near[:, 1].max() - P[(P - CUT) @ WAY > 0][:, 1].max(); tree = cKDTree(body.P)
    for _ in range(40):
        k = (P - CUT) @ WAY > .02; d, i = tree.query(P[k]); ok = d < np.quantile(d, .85); a, b = P[k][ok], body.P[i[ok]]; ca, cb = a.mean(0), b.mean(0); q, w = a - ca, b - cb
        nod = np.clip((q[:, 2] * w[:, 1] - q[:, 1] * w[:, 2]).sum() / (q[:, 1:] ** 2).sum(), -.02, .02); c, s = np.cos(nod), np.sin(nod); T = np.array([[1, 0, 0], [0, c, s], [0, -s, c]]); big = np.clip((q @ T.T * w).sum() / (q ** 2).sum(), .99, 1.01); P = (P - ca) @ T.T * big + cb
    d = tree.query(P[(P - CUT) @ WAY > .02])[0]; print('  head piece lies within %.0f mm (middle), %.0f mm (worst tenth), nose at %.2f, top at %.2f' % (np.median(d) * 1000, np.quantile(d, .9) * 1000, P[:, 2].min(), P[:, 1].max())); head.P = P


def plane(m, above, over):
    """Keeps one side of the cut, with a small overlap."""
    turned = Mesh(np.c_[m.P[:, 0], (m.P - CUT) @ WAY, m.P[:, 2]], m.N, m.UV, m.F, m.images); flat = np.c_[m.P, m.N]; turned.N = flat; out = A.slice_flat(turned, over, above); P, N = out.N[:, :3], out.N[:, 3:]; return Mesh(P, N, out.UV, out.F, m.images)


def melt(head, body):
    """The neck of the head piece takes the shape and the color of the body where the two meet."""
    s = (head.P - CUT) @ WAY; tree = cKDTree(body.P); d, i = tree.query(head.P, k=6); w = 1 / (d + 1e-4) ** 2; w /= w.sum(1, keepdims=True); on = (body.P[i] * w[..., None]).sum(1); n = (body.N[i] * w[..., None]).sum(1); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
    gap = ((on - head.P) * n).sum(1); k = A.ramp(s, .24, .02); head.P = head.P + n * (gap * k)[:, None]
    S = body.images['color'].size[0]; bim = np.asarray(body.images['color']).astype(float); bwho, by, bx, bp = pixels(body); near = (bp - CUT) @ WAY > -.30; btree = cKDTree(bp[near]); bc = ndimage.gaussian_filter(bim, (1, 1, 0))[by[near], bx[near]]
    who, y, x, p = pixels(head); im = np.asarray(head.images['color']).astype(float); c = im[y, x]; s = (p - CUT) @ WAY; use = s > -.05; d, j = btree.query(p[use], k=4); there = (bc[j] / (d[..., None] + 1e-3)).sum(1) / (1 / (d[..., None] + 1e-3)).sum(1)
    tone = np.clip(np.median(there, 0) / np.maximum(np.median(c[use], 0), 1), .6, 1.6); c = c * (1 + (tone - 1) * .8); k = A.ramp(s[use], .26, .04)[:, None]; c[use] = c[use] * (1 - k) + there * k; im[y, x] = np.clip(c, 0, 255); head.images['color'] = Image.fromarray(spread(im, who).astype(np.uint8)); print('  tone of the head', tone.round(2))


def scales(m, size, deep, seed):
    """Small pebbly scales: a dark line between them in the color, and bumps in the relief. size is a function of the place."""
    who, y, x, p = pixels(m); S = who.shape[0]; rng = np.random.default_rng(seed); step = size(p); H = np.zeros((S, S)); unit = p / step[:, None]; cell = np.floor(unit).astype(int); base = cell[:, None, :] + np.array([(a, b, c) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1)])[None]
    best = np.full((len(p), 2), 9.0)
    for part in range(0, 27):  # the two nearest scale centres
        q = base[:, part]; h = (q[:, 0] * 73856093 ^ q[:, 1] * 19349663 ^ q[:, 2] * 83492791) & 0xffffff; j = np.stack([((h * k) % 1009) / 1009 for k in (131, 241, 383)], 1); d = np.linalg.norm(unit - q - .15 - .7 * j, axis=1); less = d < best[:, 0]; best[:, 1] = np.where(less, best[:, 0], np.minimum(best[:, 1], d)); best[:, 0] = np.minimum(best[:, 0], d)
    edge = np.clip((best[:, 1] - best[:, 0]) / .45, 0, 1); dome = edge * (2 - edge); H[y, x] = dome
    im = np.asarray(m.images['color']).astype(float); im[y, x] *= (1 - deep * (1 - dome))[:, None] * 1.06; m.images['color'] = Image.fromarray(np.clip(spread(im, who), 0, 255).astype(np.uint8))
    H = spread(H, who); H = ndimage.gaussian_filter(H, .6); gy, gx = np.gradient(H); edge_of_patch = ndimage.binary_dilation(who < 0, iterations=2); gx[edge_of_patch] = gy[edge_of_patch] = 0
    nm = np.asarray(m.images['normal'].resize((S, S))).astype(float) / 127.5 - 1; nm[..., 0] -= gx * .6; nm[..., 1] -= gy * .6 * BUMP_Y; nm /= np.linalg.norm(nm, axis=2, keepdims=True); m.images['normal'] = Image.fromarray(((nm + 1) * 127.5).clip(0, 255).astype(np.uint8))


BUMP_Y = 1.0                            # the pictures from ComfyUI store their bumps the other way up, so do these


def even_out(P, W, names):
    """Both front legs and both hind legs get the same standing pose: the average of left and right."""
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


def slim(P):
    """Narrows the trunk, not the head, the neck or the end of the tail."""
    z = P[:, 2]; k = 1 - (1 - SLIM) * A.ramp(z, -2.75, -2.25) * (1 - .6 * A.ramp(z, .2, 1.6)); return P * np.c_[k, np.ones(len(P)), np.ones(len(P))]


def skin_lids(h, P, UV, F, flat, S, bar):
    """The lids get the skin that really is around each eye, darker towards the eyeball, instead of one flat color. Each eye has a small picture: around the eye from left to right, outwards from top to bottom."""
    P, UV, F = list(P), list(UV), [tuple(f) for f in F]; who, y, x, p = pixels(h); im = ndimage.gaussian_filter(np.asarray(h.images['color']).astype(float), (1, 1, 0)); wide = S // 5 // 2 - 8; rings = []; lid = [i for i, f in enumerate(F) if all(np.allclose(UV[k], flat) for k in f)]
    for e, s in enumerate((-1, 1)):
        x0 = int(flat[0] * S * 2) - S // 10 + 4 + e * (S // 10 * 1); half = S // 10 - 8; t, r = np.meshgrid((np.arange(half) + .5) / half * 2.4 * np.pi, np.linspace(.95, 1.9, bar)); far = np.maximum(r, 1.45) * E.R; k = (p[:, 0] * s > .02) & (np.hypot(p[:, 1] - E.PLACE[0], p[:, 2] - E.PLACE[1]) < E.R * 3); tree = cKDTree(p[k][:, 1:])
        d, j = tree.query(np.stack([E.PLACE[0] + np.sin(t) * far, E.PLACE[1] - np.cos(t) * far], -1).reshape(-1, 2), k=5); c = im[y[k][j], x[k][j]].mean(1).reshape(bar, half, 3) * (.50 + .50 * A.ramp(r, 1.0, 1.5))[..., None]; rings.append((Image.fromarray(c.clip(0, 255).astype(np.uint8)), (x0, S - bar)))
        for i in lid:
            f = F[i]; q = np.array([P[k2] for k2 in f])
            if q[:, 0].mean() * s < 0: continue
            a = np.arctan2(q[:, 1] - E.PLACE[0], -(q[:, 2] - E.PLACE[1])) % (2 * np.pi); a = np.where(a < a.max() - np.pi, a + 2 * np.pi, a); g = np.hypot(q[:, 1] - E.PLACE[0], q[:, 2] - E.PLACE[1]) / E.R; n = len(P)
            for v, b, o in zip(q, a, g): P.append(v); UV.append(np.array([(x0 + np.clip(b / (2.4 * np.pi), .01, .99) * half) / (S * 2), 1 - bar / S + np.clip((o - .95) / .95, .04, .96) * bar / S]))
            F[i] = (n, n + 1, n + 2)
    print('  lids: %d triangles with real skin' % len(lid)); return np.array(P), np.array(UV), np.array(F), rings


def check_join(b, h):
    """Compares colors across the join with colors equally far apart on untouched skin."""
    def jump(one, two, a, c):
        (_, y, x, p), (_, y2, x2, p2) = pixels(one), pixels(two); s, s2 = (p - CUT) @ WAY, (p2 - CUT) @ WAY; u, v = (s > a) & (s < a + .01), (s2 > c) & (s2 < c + .01); i1, i2 = (ndimage.gaussian_filter(np.asarray(o.images['color']).astype(float), (2, 2, 0)) for o in (one, two)); d, j = cKDTree(p2[v]).query(p[u][::7]); return np.abs(i1[y[u][::7], x[u][::7]] - i2[y2[v], x2[v]][j]).mean()
    print('  color jump across the join %.1f, ordinary skin %.1f and %.1f' % (jump(b, h, -.015, .005), jump(b, b, -.14, -.12), jump(h, h, .30, .32)))


def build():
    print('tenontosaurus'); body, _ = load(A.RAW + 'tenontosaurus.glb'); face_front(body); stand(body, long=RAW_LONG); mid = (body.P.max(0) + body.P.min(0)) / 2; body.P[:, 2] -= mid[2]; body.P[:, 0] -= np.median(body.P[np.abs(body.P[:, 2] + 1) < 1, 0]); whole = (body.P.copy(), body.F.copy())
    head, _ = load(A.RAW + 'tenontosaurus_head.glb'); face_front(head); head.P[:, 0] -= (head.P[:, 0].max() + head.P[:, 0].min()) / 2
    raw = head.P.copy(); span = np.ptp(raw[:, 2]); share = (raw[:, 2] - raw[:, 2].min()) / span; lip = np.interp(share, MOUTH[:, 0], MOUTH[:, 1]); above = (raw[:, 1] - raw[:, 1].min()) / span - lip
    place_head(head, body); k = np.hypot(share - EYE_AT[0], (raw[:, 1] - raw[:, 1].min()) / span - EYE_AT[1]) < .012; E.PLACE = tuple(np.median(head.P[k], 0)[[1, 2]]); E.R, E.TILT, E.PUPIL, E.INNER, E.OUTER = EYE, 4, (.44, .46), (190, 124, 52.), (104, 56, 24.); body.N = A.smooth_normals(body.P, body.F); melt(head, body)
    # The head has scales from its large picture. The body gets fine ones: 16 mm, larger on the shins.
    scales(body, lambda p: .016 + .006 * A.ramp(p[:, 1], .5, .2), .09, 2)
    b = plane(body, False, .012)
    # The jaw: the head is bent until its mouth line is flat and level, cut there, and bent back.
    k = (head.P - CUT) @ WAY > -.05; line = lambda z: np.polyval(fit, z); near = np.abs(above) < .012; near &= share < CORNER_AT + .08; fit = np.polyfit(head.P[near, 2], head.P[near, 1], 3); nose = head.P[:, 2].min(); R.LIP = 1.5; R.CORNER = nose + CORNER_AT * HEAD_LONG; h = plane(head, True, .0)
    bend = lambda P, s: P + np.c_[np.zeros(len(P)), s * (line(np.minimum(P[:, 2], R.CORNER + .1)) - R.LIP), np.zeros(len(P))]
    h.P = bend(h.P, -1); S, bar = 2048, 64; names = list(BONES); colors = {'gum': ('3a1a1c', .45), 'tongue': ('8a4a4c', .4), 'lid': ('4a4d44', .55), 'rim': ('14100f', .35), 'eye': ('000000', .05)}; patch = {n: ((i + .5) / 10, 1 - bar / S / 2) for i, n in enumerate(colors)}
    h, jaw, edge = R.cut_mouth(h); q, uv, f, low = R.mouth_inside(edge, patch, teeth=False); h.P = bend(h.P, 1); q = bend(q, 1); q2, uv2, f2 = E.build(h, {n: (x * 2, y) for n, (x, y) in patch.items()}, bar / S / 2); uv2 = uv2 * [.5, 1]; q2, uv2, f2, rings = skin_lids(h, q2, uv2, f2, patch['lid'], S, bar); f = np.concatenate([f, f2 + len(q)]); q = np.concatenate([q, q2]); uv = np.concatenate([uv, uv2]); low = np.r_[low, np.zeros(len(q2), bool)]; print('  mouth cut through %d triangles, %.2f m long' % (len(edge), R.CORNER - nose))
    # Under the head piece the neck of the body goes a few millimetres inwards, or the two would flicker through each other.
    s = (b.P - CUT) @ WAY; b.P = b.P - b.N * (.004 * A.ramp(s, -.03, .0))[:, None]; print('  body %d + head %d + mouth %d triangles' % (len(b.F), len(h.F), len(f)))
    sheets = {}
    for key in ('color', 'orm', 'normal'):
        a = Image.new('RGB', (S * 2, S), (128, 128, 255) if key == 'normal' else (255, 90, 0)); [a.paste(m.images[key].convert('RGB').resize((S, S - bar), Image.LANCZOS), (i * S, 0)) for i, m in enumerate((b, h))]
        if key != 'normal': [a.paste('#' + c if key == 'color' else (255, int(r * 255), 0), (i * S // 5, S - bar, (i + 1) * S // 5, S)) for i, (c, r) in enumerate(colors.values())]
        if key == 'color': [a.paste(r, p) for r, p in rings]
        if key == 'color': a.paste(E.iris(bar), (int(patch['eye'][0] * S * 2) - bar // 2, S - bar))
        sheets[key] = a
    orm = np.asarray(sheets['orm']).copy(); orm[..., 2] //= 8; orm[:S - bar, :, 1] = np.clip(orm[:S - bar, :, 1], 150, 235); sheets['orm'] = Image.fromarray(orm)
    v = 1 - bar / S; n, n2 = len(b.P), len(b.P) + len(h.P); m = Mesh(np.concatenate([b.P, h.P, q]), None, np.concatenate([b.UV * [.5, v], h.UV * [.5, v] + [.5, 0], uv]), np.concatenate([b.F, h.F + n, f + n2]), sheets)
    bones = [(a, -1 if PARENT[a] is None else names.index(PARENT[a]), BONES[a]) for a in names]; at = {a: i for i, a in enumerate(names)}; never = np.zeros((len(m.P), len(names)), bool)
    for a in names:
        if a[:-1] in ('arm', 'fore', 'hand', 'thigh', 'shin', 'foot', 'toes'): never[:, at[a]] = m.P[:, 0] * (-1 if a[-1] == '0' else 1) < .02
    W = A.weigh(m.P[:n2], m.F[(m.F < n2).all(1)], bones, cores(), .026, .060, whole, never[:n2]); z, y = m.P[:n2, 2], m.P[:n2, 1]; s = (m.P[:n2] - CUT) @ WAY
    up = A.ramp(s, .20, .36); W = W * (1 - up)[:, None]; W[:, at['head']] += up; J = np.zeros(n2, bool); J[n:] = jaw; chin = np.where(J, A.ramp(z, R.CORNER + .06, R.CORNER - .05), 0); W = W * (1 - chin)[:, None]; W[:, at['jaw']] += chin
    for i, k in (('0', -1), ('1', 1)):
        for a, high, low_y in (('toes', .17, .07), ('hand', .20, .10)):
            mine = (m.P[:n2, 0] * k > 0) & (y < .3) & ((z > -1.7) if a == 'toes' else (z < -1.7)); t = A.ramp(y, high, low_y) * mine; W = W * (1 - t)[:, None]; W[:, at[a + i]] += t
    Q = np.zeros((len(q), len(names))); Q[low, at['jaw']] = 1; Q[~low, at['head']] = 1; W = np.concatenate([W, Q]); W /= W.sum(1, keepdims=True)
    m.P, new = even_out(m.P, W, names); floor = np.percentile(m.P[:, 1], .05); m.P = slim(m.P - [0, floor, 0]) * LONG / RAW_LONG; J = slim(np.array([new[a] for a in names]) - [0, floor, 0]) * LONG / RAW_LONG; bones = [(a, p, tuple(j)) for (a, p, _), j in zip(bones, J)]
    g, lo = solid(m.P, m.F, .02); print('  volume %.2f m3, about %.0f kg; back %.2f m high, %.2f m wide; hips at %.2f m' % (g.sum() * 8e-6, g.sum() * 8e-6 * 950, m.P[:, 1].max(), np.ptp(m.P[:, 0]), J[at['thigh0'], 1]))
    for a in ('hand0', 'hand1', 'toes0', 'toes1', 'head'): print('   ', a, J[at[a]].round(2).tolist())
    # The light crosses the join smoothly: both sides use the average direction of the skin around them.
    N = A.smooth_normals(m.P, m.F); seam = np.nonzero(np.r_[np.abs((np.r_[b.P, h.P] - CUT) @ WAY) < .10, np.zeros(len(q), bool)])[0]; t = cKDTree(m.P[seam]); new_n = np.zeros((len(seam), 3)); near_cut = np.abs((np.r_[b.P, h.P][seam] - CUT) @ WAY)
    for i, js in enumerate(t.query_ball_point(m.P[seam], .035)):
        js = np.array(js); w = np.exp(-((m.P[seam[js]] - m.P[seam[i]]) ** 2).sum(1) / .0006) * (N[seam[js]] @ N[seam[i]] > .2); new_n[i] = (N[seam[js]] * w[:, None]).sum(0)
    new_n /= np.maximum(np.linalg.norm(new_n, axis=1, keepdims=True), 1e-9); k = A.ramp(near_cut, .10, .03)[:, None]; N[seam] = N[seam] * (1 - k) + new_n * k; N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
    check_join(b, h); A.save('tenontosaurus', m, bones, W, normals=N)


if __name__ == '__main__': build()
