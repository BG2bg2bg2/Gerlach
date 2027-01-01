"""Real 3D feathers for a dinosaur: layers on the body, wings on the arms, rows along the tail with a fan, and a mane.
Every feather is a bent card with a see-through picture (art/feathers/sheet.png, made by make_feathers.py). The colors come from COLORS."""
import io, math, os
import numpy as np
from PIL import Image
from scipy.spatial import cKDTree

KINDS = 4                               # pictures side by side: two body feathers, a slim one for neck and mane, a wing feather
BODY, BODY2, NECK, FLIGHT = range(4)
# Back, sides, belly, neck, bars across the body, wings, tips of the long feathers, mane
COLORS = {
    'natural': dict(back='3d3530', side='685c51', belly='998b7c', neck='594e45', bar='251f1d', wing='4c433d', tip='dbd0c0', mane='211c1a', pale='a99b8b'),
    'teal': dict(back='1f6165', side='279084', belly='bfa47c', neck='247a78', bar='b85a2a', wing='174c54', tip='e6652f', mane='e6652f', pale='4fb0a4'),
}


def linear(c):
    return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)


def palette():
    return {n: linear(np.array([int(h[k:k + 2], 16) / 255 for k in (0, 2, 4)])) for n, h in COLORS[os.environ.get('COAT', 'natural')].items()}


def picture():
    im = Image.open(os.path.dirname(os.path.abspath(__file__)) + '/../../art/feathers/sheet.png').convert('RGBA'); a = np.asarray(im).astype(float) / 255; h, w = a.shape[0], a.shape[1] // KINDS; v, u = np.mgrid[0:h, 0:w]; v = v / h; u = np.abs(u / w * 2 - 1)
    band = np.clip(np.sin((v - u * .07) * 2 * math.pi * 5.5) * 3 + .4, 0, 1); a[:, FLIGHT * w:(FLIGHT + 1) * w, :3] *= (1 - .55 * band * (v > .22) * (v < .95))[..., None]
    for k in (BODY, BODY2):
        rim = np.clip((v + u * .22 - .80) / .12, 0, 1); a[:, k * w:(k + 1) * w, :3] = np.clip(a[:, k * w:(k + 1) * w, :3] * (.72 + .52 * rim)[..., None], 0, 1)
    b = io.BytesIO(); Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8), 'RGBA').save(b, 'PNG', optimize=True); return b.getvalue()


class Coat:
    def __init__(self, P, N, W, tint):
        self.P, self.N, self.W, self.tint = P, N, W, tint; self.tree = cKDTree(P); self.points, self.normals, self.uvs, self.colors, self.faces, self.weights = [], [], [], [], [], []

    def over(self, q, high):
        """Lifts a point until it is this high above the skin."""
        d, i = self.tree.query(q, k=4); w = 1 / (d + 1e-4); w /= w.sum(); n = (self.N[i] * w[:, None]).sum(0); n /= np.linalg.norm(n); s = (self.P[i] * w[:, None]).sum(0); return q + n * (high - (q - s) @ n), n

    def add(self, root, way, normal, long, wide, kind, base, tip, weights, rows=3, lie=True, lift=.02, droop=0., dark=.25):
        """One feather. lie: it follows the skin. Otherwise it sticks out and bends down by droop."""
        way = way / np.linalg.norm(way); across = np.cross(way, normal); across /= np.linalg.norm(across); first = len(self.points)
        for r in range(rows):
            t = r / (rows - 1); mid = root + way * long * t
            if lie: mid, n = self.over(mid, .003 + lift * t ** .8)
            else: mid = mid - np.array([0, 1, 0]) * droop * long * t * t; n = normal
            soft = normal * .45 + n * .45 + way * (.34 * t - .10); soft /= np.linalg.norm(soft); shade = base * (dark + (1.15 - dark) * t) * (1 - t ** 1.6) + tip * t ** 1.6
            cols = (-1, 1) if lie else (-1, 0, 1); n_ = len(cols)
            for s in cols:
                self.points.append(mid + across * s * wide / 2 - (n * wide * (.10 if lie else .16) * abs(s))); self.normals.append(soft + across * s * (.16 if lie else .45)); self.uvs.append(((kind + .5 + s * .485) / KINDS, .01 + .98 * t)); self.colors.append((*np.clip(shade, 0, 1), 1)); self.weights.append(weights)
        for r in range(rows - 1):
            for k in range(n_ - 1):
                a = first + r * n_ + k; self.faces += [(a, a + 1, a + n_ + 1), (a, a + n_ + 1, a + n_)]


def scatter(P, F, wish, gap, rng):
    """Places on the skin, at least gap apart, where wish is true for the triangle."""
    t = P[F]; area = np.linalg.norm(np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]), axis=1) / 2 * wish; pick = rng.choice(len(F), 60000, p=area / area.sum()); a, b = np.sqrt(rng.random(60000)), rng.random(60000); bary = np.stack([1 - a, a * (1 - b), a * b], 1); spots = (t[pick] * bary[..., None]).sum(1); space = gap[pick]
    cell = gap[wish > 0].min(); grid, keep = {}, []
    for i, (q, g) in enumerate(zip(spots, space)):
        c = tuple((q / cell).astype(int)); reach = int(math.ceil(g / cell)); free = True
        for x in range(-reach, reach + 1):
            for y in range(-reach, reach + 1):
                for z in range(-reach, reach + 1):
                    for j in grid.get((c[0] + x, c[1] + y, c[2] + z), ()):
                        if ((spots[j] - q) ** 2).sum() < g * g: free = False; break
                    if not free: break
                if not free: break
            if not free: break
        if free: grid.setdefault(c, []).append(i); keep.append(i)
    keep = np.array(keep); return spots[keep], pick[keep], bary[keep]


def bed(m, F, wish, c):
    """Prepares the skin below the coat: smooth, a little thinner, and in the color of the feathers, so nothing hard or bright pokes through."""
    from sculpt import _raster
    from assemble import ramp, smooth_normals
    from scipy import sparse
    _, first, same = np.unique(np.round(m.P / 1e-5).astype(np.int64), axis=0, return_index=True, return_inverse=True); same = same.ravel(); n = len(first); f = same[F]; e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]]); L = sparse.csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)); L.data[:] = 1; count = np.asarray(L.sum(1)).ravel(); L = sparse.diags(1 / np.maximum(count, 1)) @ L
    a, k = np.zeros(n), np.zeros(n); np.add.at(a, f.ravel(), np.repeat(wish.astype(float), 3)); np.add.at(k, f.ravel(), 1); a = np.where(a >= k, 1.0, 0) * (count > 0)
    for _ in range(3): a = np.minimum(a, .3 * a + .7 * (L @ a))
    Q = m.P[first].copy()
    for _ in range(30): Q += (a * .6)[:, None] * (L @ Q - Q)
    P = m.P.copy(); P[:] = Q[same]; N = smooth_normals(P, m.F); P -= N * (.008 * a[same])[:, None]; m.P = P
    # The color below: like the coat, only darker
    im = np.asarray(m.images['color']).astype(float) / 255; T = im.shape[0]; ok = np.zeros(len(m.F), bool); who, bary = _raster(m.UV * T, m.F, T); y, x = np.nonzero(who >= 0); g = m.F[who[y, x]]; b = bary[y, x][..., None]; amount = (a[same][g][..., None] * b).sum(1)[:, 0]; up = (N[g] * b).sum(1)[:, 1]; back, low = ramp(up, .15, .75)[:, None], ramp(up, -.15, -.65)[:, None]; tone = (c['side'] * (1 - back) + c['back'] * back) * (1 - low) + c['belly'] * low; tone = np.where(tone < .0031, tone * 12.92, 1.055 * np.maximum(tone, 1e-6) ** (1 / 2.4) - .055) * .72
    im[y, x] = im[y, x] * (1 - amount[:, None]) + tone * amount[:, None]; m.images['color'] = Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)); nm = np.asarray(m.images['normal']).astype(float); nm[y, x] = nm[y, x] * (1 - amount[:, None]) + np.array([128, 128, 255.]) * amount[:, None]; m.images['normal'] = Image.fromarray(nm.astype(np.uint8))
    if m.images.get('glow') is not None: gl = np.asarray(m.images['glow']).astype(float); gl[y, x] *= (1 - amount)[:, None]; m.images['glow'] = Image.fromarray(gl.astype(np.uint8))


def grow(m, W, names, joints, skin):
    from assemble import smooth_normals, ramp
    c = palette(); rng = np.random.default_rng(3); at = {n: i for i, n in enumerate(names)}; one = lambda b: np.eye(len(names))[at[b]]
    F = m.F[skin[m.F].all(1)]; mid = m.P[F].mean(1); most = W[F].sum(1).argmax(1); part = np.array([names[i].rstrip('0123456789') if names[i] != 'neck2' else 'neck' for i in most]); y, z = mid[:, 1], mid[:, 2]
    light = lambda v, k=1.: np.clip(v * k, 0, 1); pale = lambda v, a: v * (1 - a) + a
    # --- The coat: big soft layers, small at the head and large at the back. The face, hands, shins and feet stay bare. ---
    nape = (part == 'head') & (z > -1.16) & (y < 1.70); wish = np.isin(part, ('body', 'neck', 'tail', 'thigh', 'arm')) | nape; wish &= ~((part == 'thigh') & (y < .57)); wish &= ~((part == 'arm') & (y < .80))
    bed(m, F, wish, c); N = smooth_normals(m.P, m.F); coat = Coat(m.P[skin], N[skin], W[skin], None); S = m.P[skin]
    long = np.select([part == 'head', part == 'neck', part == 'body', part == 'tail', part == 'thigh', part == 'arm'], [.100, .165, .235, .175, .215, .135], .1); long = long * np.where(part == 'neck', .75 + .30 * ramp(z, -1.05, -.65), 1) * np.where(part == 'tail', 1.15 - .45 * ramp(z, .5, 1.6), 1) * np.where(part == 'thigh', 1 - .30 * ramp(y, .85, .60), 1); gap = long * .205
    spots, tri, bary = scatter(m.P, F, wish.astype(float), gap, rng); f = F[tri]; mix = lambda v: (v[f] * bary[..., None]).sum(1); n = mix(N); n /= np.linalg.norm(n, axis=1, keepdims=True); w = mix(W); neck_way = joints['neck'] - joints['head']; neck_way /= np.linalg.norm(neck_way)
    for i, p in enumerate(spots):
        k = part[tri[i]]; side = abs(n[i][0]); s = np.sign(p[0]) or 1; up = n[i][1]
        way = {'head': neck_way + [0, -.1, .2], 'neck': neck_way + [0, -.30 * side, .20], 'body': np.array([0, -.08 - .50 * side, 1.]), 'tail': np.array([s * .22, -.05, 1.]), 'thigh': np.array([0, -1., .70]), 'arm': np.array([s * .1, -.8, .7])}[k]
        way = way - n[i] * (way @ n[i])
        if np.linalg.norm(way) < .15: continue
        way /= np.linalg.norm(way); ruffled = rng.random() < (.30 if k in ('neck', 'head') else .14); turn = rng.normal(0, .34 if ruffled else .16); way = way * math.cos(turn) + np.cross(n[i], way) * math.sin(turn); L = long[tri[i]] * rng.uniform(.88, 1.15)
        # Dark back, bright sides, light belly, with bands of the accent color over back and sides
        b, l = ramp(up, .15, .75), ramp(up, -.15, -.65); tone = c['neck' if k in ('head', 'neck') else 'side'] * (1 - b) + c['back'] * b
        # Soft broad bars of the accent color run down from the back
        bar = math.sin(p[2] * 13 + (p[1] - 1) * 5) * .5 + .5; bar = ramp(bar, .55, .95) * ramp(up, -.35, .10) * (k in ('body', 'thigh', 'tail')) * .62; tone = tone * (1 - bar) + c['bar'] * bar
        tone = (tone * (1 - l) + c['belly'] * l) * rng.uniform(.72, 1.30); tip = tone * .35 + c['pale'] * rng.uniform(.45, .95) * (1 + .4 * l)
        coat.add(p, way, n[i], L, L * rng.uniform(.27, .34), NECK if k in ('head',) or (k == 'neck' and rng.random() < .75) or ruffled else int(rng.integers(0, 2)), tone, tip, w[i], 3, True, .004 + (rng.uniform(.28, .48) if ruffled else rng.uniform(.08, .23)) * L, 0., .30)
    small = len(coat.points) // 6; feathers = 0
    # --- Wings: twelve long feathers on each arm, swept back like a folded wing, with a shorter layer over their roots ---
    for i, s in ((0, -1), (1, 1)):
        arm, fore, hand = (joints[b + str(i)] for b in ('arm', 'fore', 'hand')); count = 20
        for layer in (0, 1, 2):
            for j in range(count):
                t = j / (count - 1); on = 'hand' if j < 7 else 'fore' if j < 16 else 'arm'; r = hand + np.array([0, -.105, -.015]) * (1 - j / 7) if j < 7 else hand + (fore - hand) * (j - 7) / 8 if j < 16 else fore + (arm - fore) * (j - 15) / 4 * .55
                a = math.radians(62 - 56 * t); L = (.44 + .16 * math.sin(math.pi * min(1, .10 + t * .85))) * (1, .58, .30)[layer]; way = np.array([s * (.40 - .08 * t), -math.sin(a), math.cos(a)]); flat = np.array([s * 1., .30, .10]); flat -= way * (flat @ way) / (way @ way); flat /= np.linalg.norm(flat); bone = one(on + str(i)); r = r + [s * .015, 0, .010] + flat * (.0022 * j + .012 * layer)
                if layer == 0: coat.add(r, way, flat, L * rng.uniform(.96, 1.04), L * .175, FLIGHT, c['wing'] * rng.uniform(.85, 1.25), c['tip'] * rng.uniform(.75, 1.05), bone, 6, False, 0, .20, .50)
                else: coat.add(r, way, flat, L * rng.uniform(.95, 1.05), L * (.30 if layer == 1 else .42), FLIGHT if layer == 1 else BODY, c['side'] * rng.uniform(.75, 1.05), c['pale'] * rng.uniform(.9, 1.2), bone, 4, False, 0, .06, .35)
                feathers += 1
    # --- Tail: a row along each side that grows longer towards the end, a shorter layer over it, and an open fan ---
    end = S[S[:, 2] > .5]; end = end[end[:, 2].argmax()]; line = np.array([joints['tail0'], joints['tail1'], joints['tail2'], joints['tail3'], end]); far = np.r_[0, np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]; far /= far[-1]
    def tail(u):
        k = min(3, int(np.searchsorted(far, u, 'right')) - 1); q = line[k] + (line[k + 1] - line[k]) * (u - far[k]) / (far[k + 1] - far[k]); near = np.abs(S[:, 2] - q[2]) < .03; near &= (S[:, 1] > .8) & (np.abs(S[:, 0] - q[0]) < .3); return q, 'tail%d' % k, np.quantile(np.abs(S[near, 0] - q[0]), .9) if near.any() else .02
    for layer in (0, 1):
        for s in (-1, 1):
            for j in range(24):
                u = .06 + .90 * j / 23; q, bone, wide = tail(u); L = (.32 + .12 * u) * (1 if layer == 0 else .55); way = np.array([s * (.66 - .30 * u), -.20 + .12 * u, .80]); flat = np.array([s * (.85 - .45 * u), .75, 0]); flat -= way * (flat @ way) / (way @ way); flat /= np.linalg.norm(flat); r = q + [s * wide * .80, .004 + .012 * layer, 0] + flat * .0015 * j
                if layer == 0: coat.add(r, way, flat, L * rng.uniform(.95, 1.05), L * .20, FLIGHT, c['wing'] * rng.uniform(.85, 1.25), c['tip'] * rng.uniform(.75, 1.05), one(bone), 5, False, 0, .16, .50)
                else: coat.add(r, way, flat, L * rng.uniform(.95, 1.05), L * .36, BODY2, c['side'] * rng.uniform(.75, 1.05), c['pale'] * rng.uniform(.9, 1.2), one(bone), 3, False, 0, .06, .35)
                feathers += 1
    for j in range(11):
        t = j / 10 * 2 - 1; q, bone, _ = tail(.965); L = (.56 - .10 * abs(t)) * (1 if j % 2 == 0 else .90); a = math.radians(40 * t); way = np.array([math.sin(a), .02, math.cos(a)]); coat.add(q + [0, .006 + .003 * (5 - abs(j - 5)), 0], way, np.array([0, 1., 0]), L, L * .19, FLIGHT, c['wing'] * (1.3 if j % 2 else .95), c['tip'] * (1.05 if j % 2 else .80), one(bone), 5, False, 0, .10, .45); feathers += 1
    # --- Mane: slim feathers from the brow over the back of the head and down the neck, raised and swept back ---
    for j in range(17):
        t = j / 16; zz = -1.32 + .66 * t; here = (np.abs(S[:, 2] - zz) < .025) & (S[:, 1] > 1.2)
        if not here.any(): continue
        x0 = np.median(S[here, 0]); high = .95 - .85 * t ** .7; back = neck_way * ramp(zz, -1.20, -1.05) + np.array([0, .10, 1.]) * (1 - ramp(zz, -1.20, -1.05)); L = .20 + .13 * math.sin(math.pi * min(1, .25 + t * .75))
        for off in (-.075, -.035, 0, .035, .075):
            near = here & (np.abs(S[:, 0] - x0 - off) < .022)
            if not near.any(): continue
            r = np.array([x0 + off, S[near, 1].max() - .008, zz]); side = np.sign(off); way = back / np.linalg.norm(back) + [off * 3.2, high * (1 - abs(off) * 4), 0] + rng.normal(0, .03, 3); flat = np.array([1., 0, 0]) if off == 0 else np.array([side * .85, .55, 0]); flat = flat - way * (flat @ way) / (way @ way); flat /= np.linalg.norm(flat); d, q = coat.tree.query(r, k=6)
            coat.add(r, way, flat, L * rng.uniform(.88, 1.12) * (1 - abs(off) * 3), .062, NECK, c['mane'] * rng.uniform(.8, 1.2), c['mane'] * 1.2 + c['pale'] * rng.uniform(.05, .35), coat.W[q].mean(0), 5, False, 0, .14, .55); feathers += 1
    P, Fc = np.array(coat.points), np.array(coat.faces); Nc = np.array(coat.normals); Nc /= np.linalg.norm(Nc, axis=1, keepdims=True); We = np.array(coat.weights); order = np.argsort(-We, 1)[:, :4]
    print('  feathers: %d small, %d long, %d triangles' % (small, feathers, len(Fc))); return dict(points=P, normals=Nc, uvs=np.array(coat.uvs), colors=np.array(coat.colors), faces=Fc, joints=order, weights=np.take_along_axis(We, order, 1), image=picture())
