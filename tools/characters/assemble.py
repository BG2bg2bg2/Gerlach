"""Makes game models from the raw ones that from_picture.py made: attaches a detailed head, opens the raptor's mouth, fits the joints.
usage: assemble.py [man|woman|raptor]"""
import heapq, io, math, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage, sparse
from scipy.spatial import cKDTree
from scipy.sparse import csgraph
from meshes import Mesh, load, face_front, stand, solid
from glb import write_glb
from sculpt import _tangents
from free_arms import free_arms
HERE = os.path.dirname(os.path.abspath(__file__)); RAW = HERE + '/../../concept/models3d/'; OUT = HERE + '/../../art/models/'


# --- Joints ---

def both(name, x, y, z):
    return {name + '_l': (-x, y, z), name + '_r': (x, y, z)}


PEOPLE = {
    'man': dict(tall=1.82, bones={'hips': (0, .99, .012), 'spine': (0, 1.11, .004), 'chest': (0, 1.27, .012), 'neck': (0, 1.520, .040), 'head': (0, 1.592, .020),
        **both('arm', .205, 1.455, .042), **both('fore', .256, 1.170, .056), **both('hand', .288, .955, -.010), **both('thigh', .100, .930, .004), **both('shin', .155, .505, -.006), **both('foot', .196, .100, .046)},
        thick=1.0, collar=1.600, chin=(1.608, 1.634)),
    'woman': dict(tall=1.72, bones={'hips': (0, .93, .014), 'spine': (0, 1.05, -.006), 'chest': (0, 1.20, .010), 'neck': (0, 1.430, .036), 'head': (0, 1.498, .022),
        **both('arm', .168, 1.372, .044), **both('fore', .198, 1.110, .062), **both('hand', .243, .925, -.002), **both('thigh', .098, .880, .008), **both('shin', .135, .475, .016), **both('foot', .178, .100, .044)},
        thick=.86, collar=1.478, chin=(1.496, 1.520)),
}
PARENT = {'hips': None, 'spine': 'hips', 'chest': 'spine', 'neck': 'chest', 'head': 'neck', 'arm': 'chest', 'fore': 'arm', 'hand': 'fore', 'thigh': 'hips', 'shin': 'thigh', 'foot': 'shin'}


def people_bones(b):
    order = ['hips', 'spine', 'chest', 'neck', 'head'] + [p + s for s in ('_l', '_r') for p in ('arm', 'fore', 'hand', 'thigh', 'shin', 'foot')]; at = {n: i for i, n in enumerate(order)}; out = []
    for n in order:
        base, _, s = n.partition('_'); p = PARENT[base]; p = None if p is None else (p + '_' + s if p in ('arm', 'fore', 'thigh', 'shin') else p); out.append((n, -1 if p is None else at[p], tuple(b[n])))
    return out


def people_cores(b, t):
    """For each joint, the rods inside the body that belong to it: from, to, thickness."""
    g = lambda n: np.array(b[n], float); c = {'hips': [(g('hips') + [-.07, -.03, 0], g('hips') + [.07, -.03, 0], .085 * t)], 'spine': [(g('spine') + [-.05, .02, 0], g('spine') + [.05, .02, 0], .085 * t)],
        'chest': [(g('chest') + [-.07, 0, 0], g('chest') + [.07, 0, 0], .090 * t), (g('chest') + [-.09, .13, .01], g('chest') + [.09, .13, .01], .070 * t), (g('chest') + [0, .1, 0], g('neck') + [0, -.03, 0], .06 * t)], 'neck': [(g('neck'), g('head'), .045 * t)], 'head': [(g('head') + [0, .05, 0], g('head') + [0, .16, 0], .07)]}
    for s in ('_l', '_r'):
        k = -1 if s == '_l' else 1
        c['arm' + s] = [(g('arm' + s) + [k * .015, -.02, 0], g('fore' + s), .038 * t)]; c['fore' + s] = [(g('fore' + s), g('hand' + s), .034 * t)]; c['hand' + s] = [(g('hand' + s) + [0, -.02, -.01], g('hand' + s) + [0, -.13, -.05], .025)]
        c['thigh' + s] = [(g('thigh' + s) + [0, -.06, 0], g('shin' + s), .060 * t)]; c['shin' + s] = [(g('shin' + s), g('foot' + s), .048 * t)]; c['foot' + s] = [(g('foot' + s) + [0, -.05, .02], g('foot' + s) + [k * .01, -.06, -.16], .035)]
    return c


# --- How much each joint moves each point ---

def weigh(P, F, bones, cores, h, soft, whole=None, never=None):
    """Distances are measured through the inside of the body, so an arm never pulls at the hip next to it."""
    g, lo = solid(*(whole or (P, F)), h); ids = np.full(g.shape, -1); ids[g] = np.arange(g.sum()); cubes = np.argwhere(g); mid = lo + (cubes + .5) * h; n = len(cubes)
    A = []
    for d in [(a, b, c) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1) if (a, b, c) > (0, 0, 0)]:
        q = cubes + d; ok = (q < g.shape).all(1) & (q >= 0).all(1); i = np.nonzero(ok)[0]; j = ids[q[ok, 0], q[ok, 1], q[ok, 2]]; ok = j >= 0; A.append((i[ok], j[ok], np.full(ok.sum(), h * math.sqrt(sum(x * x for x in d)))))
    i, j, w = (np.concatenate(x) for x in zip(*A)); i, j, w = np.r_[i, np.arange(0)], j, w; near = cKDTree(mid).query(P)[1]; D = np.full((len(P), len(bones)), 9.0)
    for b, (name, _, _) in enumerate(bones):
        seed = np.zeros(n, bool)
        for a, c, r in cores[name]:
            a, c = np.asarray(a, float), np.asarray(c, float); t = np.clip(((mid - a) @ (c - a)) / max(((c - a) ** 2).sum(), 1e-9), 0, 1); seed |= np.linalg.norm(mid - a - t[:, None] * (c - a), axis=1) < max(r, h)
        s = np.nonzero(seed)[0]
        if len(s) == 0:
            print('  warning: nothing inside the body for', name); continue
        G = sparse.csr_matrix((np.r_[w, np.full(len(s), 1e-6)], (np.r_[i, np.full(len(s), n)], np.r_[j, s])), shape=(n + 1, n + 1)); D[:, b] = csgraph.dijkstra(G, directed=False, indices=n)[near]
    D = np.minimum(D, 9)
    if never is not None: D[never] = 99  # joints that may not move these points
    W = np.exp(-(D - D.min(1, keepdims=True)) / soft)
    # Points at the same place must move the same, also where the texture is cut.
    _, first, same = np.unique(np.round(P / 1e-5).astype(np.int64), axis=0, return_index=True, return_inverse=True); same = same.ravel(); m = len(first); f = same[F]; e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]])
    A = sparse.csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(m, m)); A.data[:] = 1; A = sparse.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A; W = W[first]
    for _ in range(5):
        W = .5 * W + .5 * (A @ W)
    return (W / W.sum(1, keepdims=True))[same]


def ramp(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)


def smooth_normals(P, F):
    _, same = np.unique(np.round(P / 1e-5).astype(np.int64), axis=0, return_inverse=True); same = same.ravel(); n = np.zeros((same.max() + 1, 3)); c = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
    for i in range(3):
        np.add.at(n, same[F[:, i]], c)
    n = n[same]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


# --- A detailed head on the body ---

def fit_head(head, body, top):
    """Moves and scales the head until it lies on the small head of the body."""
    target = body.P[body.P[:, 1] > top - .010]; tree = cKDTree(target); Q = head.P.copy(); th = target.max(0); tl = target.min(0)
    # First guess: the same width above the ears
    size = Q.max(0) - Q.min(0); hi = Q[:, 1].max(); best = None
    for part in np.linspace(.45, .95, 26):
        cut = Q[Q[:, 1] > hi - size[1] * part]; k = (th[0] - tl[0]) / np.ptp(cut[:, 0]); tall = size[1] * part * k
        if best is None or abs(tall - (th[1] - tl[1])) < best[0]: best = (abs(tall - (th[1] - tl[1])), k, part)
    k = best[1]; Q *= k; Q += [(th[0] + tl[0]) / 2 - (Q[:, 0].max() + Q[:, 0].min()) / 2, th[1] - Q[:, 1].max(), 0]; up = Q[:, 1] > top + .012; Q[:, 2] += (th[2] + tl[2]) / 2 - (Q[up, 2].max() + Q[up, 2].min()) / 2
    for step in range(60):
        up = np.nonzero(Q[:, 1] > top + .02)[0]; d, i = tree.query(Q[up]); ok = d < np.quantile(d, .8); a = Q[up][ok]; b = target[i[ok]]; ca, cb = a.mean(0), b.mean(0); A, B = a - ca, b - cb
        U, S, Vt = np.linalg.svd(A.T @ B); R = (U @ np.diag([1, 1, np.sign(np.linalg.det(U @ Vt))]) @ Vt).T; s = np.clip(S.sum() / (A ** 2).sum(), .985, 1.015)
        # Only nodding is allowed to turn; the face must stay straight.
        nod = math.atan2(R[2, 1] - R[1, 2], R[1, 1] + R[2, 2]) * .5; c, n = math.cos(nod), math.sin(nod); R = np.array([[1, 0, 0], [0, c, -n], [0, n, c]]); Q = (Q - ca) @ R.T * s + cb
    d = tree.query(Q[Q[:, 1] > top + .02])[0]; print('  head fits within %.1f mm (middle), its top at %.3f, was %.3f' % (np.median(d) * 1000, Q[:, 1].max(), body.P[:, 1].max())); head.P = Q; head.P[:, 0] -= 0; return head


def slice_flat(m, height, above):
    """Cuts a mesh straight through its triangles at this height and keeps one side."""
    P, N, UV, F, made = list(m.P), list(m.N), list(m.UV), [], {}; d = (m.P[:, 1] - height) * (1 if above else -1)
    def between(a, b):
        key = (min(a, b), max(a, b))
        if key not in made:
            t = d[a] / (d[a] - d[b]); made[key] = len(P)
            for l, v in ((P, m.P), (N, m.N), (UV, m.UV)): l.append(v[a] + (v[b] - v[a]) * t)
        return made[key]
    for f in m.F:
        ins = [d[k] >= 0 for k in f]
        if all(ins): F.append(tuple(f))
        elif any(ins):
            k = next(q for q in range(3) if ins[q] != ins[(q + 1) % 3] and ins[q] != ins[(q + 2) % 3]); a, b, c = f[k], f[(k + 1) % 3], f[(k + 2) % 3]
            if ins[k]: F.append((a, between(a, b), between(a, c)))
            else: F += [(between(a, b), b, c), (between(a, b), c, between(a, c))]
    out = Mesh(np.array(P), np.array(N), np.array(UV), np.array(F), m.images); return out.keep(np.ones(len(F), bool))


def join(body, head, top):
    """The body keeps everything up to just above the collar ring, the head everything above that. They overlap by a centimetre."""
    b = slice_flat(body, top + .013, False); h = slice_flat(head, top + .002, True); mid = np.median(h.P[h.P[:, 1] < top + .02][:, [0, 2]], 0)
    # The neck of the body goes 3 mm under the neck of the head, or the two would flicker through each other.
    way = b.P[:, [0, 2]] - mid; far = np.linalg.norm(way, axis=1); low = (far < .085) * ramp(b.P[:, 1], top - .012, top + .001); b.P[:, [0, 2]] -= way / np.maximum(far, 1e-6)[:, None] * (.0035 * low)[:, None]
    print('  body %d + head %d triangles' % (len(b.F), len(h.F)))
    S = 2048; sheets = {}
    for key in ('color', 'orm', 'normal'):
        a = Image.new('RGB', (S * 2, S)); a.paste(b.images[key].resize((S, S)), (0, 0)); a.paste(h.images[key].resize((S, S)), (S, 0)); sheets[key] = a
    uv = np.concatenate([b.UV * [.5, 1], h.UV * [.5, 1] + [.5, 0]]); return Mesh(np.concatenate([b.P, h.P]), None, uv, np.concatenate([b.F, h.F + len(b.P)]), sheets)


def match_skin(body, head, top):
    """Gives the head the same brightness and tint as the head it replaces."""
    def tone(m, low, high):
        c = m.P[:, 1]; near = (c > low) & (c < high) & (np.abs(m.P[:, 0]) < .038); ok = near & (m.P[:, 2] < np.quantile(m.P[near, 2], .35)); a = np.asarray(m.images['color']).astype(float); h, w = a.shape[:2]; px = a[(m.UV[ok, 1] * h).astype(int).clip(0, h - 1), (m.UV[ok, 0] * w).astype(int).clip(0, w - 1)]; return np.median(px, 0)
    want, have = tone(body, top + .015, top + .095) / 255, tone(head, top + .015, top + .095) / 255; want = want.clip(.05, .72); k = np.clip(want * (1 - have) / np.maximum(have * (1 - want), 1e-3), .6, 3.2)
    print('  skin', (want * 255).round(), have.round(2) * 255, 'lift', k.round(2)); head.lift = k; return head


def even_skin(m, top, chin):
    """Takes the picture's own shadows out of the skin: patches get the tone of the skin around them."""
    from sculpt import _raster
    im = np.asarray(m.images['color']).astype(float) / 255; S = im.shape[0]; who, bary = _raster(m.UV * S, m.F, S); y, x = np.nonzero(who >= 0); p = (m.P[m.F[who[y, x]]] * bary[y, x][..., None]).sum(1); c = im[y, x]; light = c.mean(1)
    # Skin gets the tone of the body's own skin, along a curve that can not overexpose. Hair and eyes only a little.
    tint = (c[:, 0] > c[:, 1] * 1.10) & (c[:, 1] > c[:, 2]) & (p[:, 1] > top - .02) & (p[:, 2] < .075); amount = ramp(light, .17, .30) * tint; k = 1 + (m.lift - 1) * (.12 + .88 * amount)[:, None]; c = k * c / (1 + (k - 1) * c); light = c.mean(1)
    warm = (c[:, 0] > c[:, 1] * 1.12) & (c[:, 1] > c[:, 2] * 1.02) & (p[:, 1] > top - .02) & (p[:, 2] < .075); skin = warm & (light > .34); red = c[:, 0] / np.maximum(c[:, 1], .01); lips = red > np.quantile(red[skin], .93); skin &= ~lips
    h = .004; lo = p.min(0) - .06; q = ((p - lo) / h).astype(int); size = q.max(0) + 16; tone = np.zeros(tuple(size) + (4,), np.float32)
    for k in range(3): np.add.at(tone[..., k], tuple(q[skin].T), c[skin, k])
    np.add.at(tone[..., 3], tuple(q[skin].T), 1.0); soft = lambda r: np.stack([ndimage.gaussian_filter(tone[..., k], r / h) for k in range(4)], -1); at = lambda g: (lambda v: v[:, :3] / np.maximum(v[:, 3:], 1e-6))(g[tuple(q.T)]); near, wide = at(soft(.007)), at(soft(.040))
    k = np.clip(wide / np.maximum(near, .02), .72, 1.6) ** .85; new = c.copy(); new[skin] *= k[skin]
    # The dark spot under the lip
    spot = warm & ~skin & ~lips & (np.abs(p[:, 0]) < .022) & (p[:, 1] > chin[0]) & (p[:, 1] < chin[1]) & (p[:, 2] < np.quantile(p[skin, 2], .25)) & (light > .08); new[spot] = new[spot] * .35 + wide[spot] * .65
    out = im.copy()
    # The neck just above the collar is in deep shadow in the portrait. Paint it like the skin above it.
    good = np.median(c[skin & (p[:, 1] < top + .10)], 0) if (skin & (p[:, 1] < top + .10)).any() else np.median(c[skin], 0); low = ramp(p[:, 1], top + .034, top + .014) * (np.linalg.norm(p[:, [0, 2]] - np.median(p[np.abs(p[:, 1] - top - .01) < .008][:, [0, 2]], 0), axis=1) < .075) * (c[:, 0] > c[:, 2] * 1.05); new = new * (1 - .8 * low[:, None]) + (good * .80) * (.8 * low[:, None])
    out[y, x] = np.clip(new, 0, 1); hole = ndimage.distance_transform_edt(who < 0, return_distances=False, return_indices=True); out = out[hole[0], hole[1]]; m.images['color'] = Image.fromarray((out * 255 + .5).astype(np.uint8)); print('  evened out %d%% of the head, spot %d points' % (100 * skin.mean(), spot.sum())); return m


# --- Saving ---

def save(name, m, bones, W, feathers=None, normals=None):
    f = lambda im, side=None: (lambda b: (im.resize(side, Image.LANCZOS) if side else im).save(b, 'PNG', optimize=True) or b.getvalue())(io.BytesIO())
    P = m.P; N = smooth_normals(P, m.F) if normals is None else normals; T = _tangents(P, N, m.UV, m.F); T[:, 3] *= -1  # the pictures from ComfyUI store their bumps the other way up
    order = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, order, 1); w[w < .015] = 0; w /= w.sum(1, keepdims=True); c = m.images['color'].size
    images = {'color': f(m.images['color']), 'orm': f(m.images['orm'], (c[0] // 2, c[1] // 2)), 'normal': f(m.images['normal'], c)}
    if m.images.get('glow') is not None: images['glow'] = f(m.images['glow'], (c[0] // 2, c[1] // 2))
    write_glb(OUT + name + '.glb', name, P, N, T, m.UV, m.F, order, w, bones, images, feathers); print('  saved %s: %d triangles, %.1f MB' % (name, len(m.F), os.path.getsize(OUT + name + '.glb') / 1e6))


def person(name):
    c = PEOPLE[name]; print(name); body, _ = load(RAW + name + '.glb'); stand(face_front(body), tall=c['tall']); shift = (body.P[:, 0].max() + body.P[:, 0].min()) / 2; body.P[:, 0] -= shift; top = c['collar']
    # The suits are lighter in the picture than the model makes them.
    a = np.asarray(body.images['color']).astype(float) / 255; body.images['color'] = Image.fromarray((1.45 * a / (1 + .45 * a) * 255).astype(np.uint8)); o = np.asarray(body.images['orm']).copy(); o[..., 2] = (o[..., 2] * .7).astype(np.uint8); body.images['orm'] = Image.fromarray(o)
    path = RAW + name + '_head.glb'
    if os.path.exists(path):
        head, _ = load(path); face_front(head); head = even_skin(match_skin(body, fit_head(head, body, top), top), top, c['chin']); m = join(body, head, top)
    else:
        m = body
    b = c['bones']; bones = people_bones(b); m, side = free_arms(m, b, c['thick'])
    # An arm that was cut free only follows arm joints, and the body next to it never does.
    never = np.zeros((len(m.P), len(bones)), bool)
    for i, (n, _, _) in enumerate(bones):
        limb = n[:-2] in ('arm', 'fore', 'hand'); own = {'_l': 1, '_r': 2}.get(n[-2:], 0) if limb else 0; never[:, i] = (side == 3) if limb else ((side == 1) | (side == 2)); never[:, i] |= limb & (side > 0) & (side != own)
    W = weigh(m.P, m.F, bones, people_cores(b, c['thick']), .008, .022, (body.P, body.F), never); at = {n: i for i, (n, _, _) in enumerate(bones)}; y = m.P[:, 1]
    up = ramp(y, b['head'][1] - .035, b['head'][1] + .005); W = W * (1 - up)[:, None]; W[:, at['head']] += up
    for s in '_l', '_r':
        k = -1 if s == '_l' else 1; mine = m.P[:, 0] * k > .15 * c['thick']; w = np.array(b['hand' + s]); low = ramp(y, w[1] + .015, w[1] - .015) * (np.linalg.norm(m.P[:, [0, 2]] - w[[0, 2]], axis=1) < .13) * mine * (W[:, at['fore' + s]] + W[:, at['hand' + s]] > .5); W = W * (1 - low)[:, None]; W[:, at['hand' + s]] += low
        a = np.array(b['foot' + s]); low = ramp(y, a[1] + .02, a[1] - .03) * (m.P[:, 0] * k > 0); W = W * (1 - low)[:, None]; W[:, at['foot' + s]] += low
    save(name, m, bones, W / W.sum(1, keepdims=True))


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for n in sys.argv[1:] or ['man', 'woman', 'raptor']:
        if n == 'raptor':
            import raptor_parts; raptor_parts.build()
        else:
            person(n)
