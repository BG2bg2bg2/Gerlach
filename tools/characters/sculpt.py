"""Sculpting in code. A model is a list of simple shapes that melt together, in layers (skin, cloth, metal...).
From that it makes one closed mesh with few triangles, joints, and painted textures.

Every model faces -Z, its right side is +X, and its feet stand on y = 0. Units are metres."""
import io, math, os, sys, time
import numpy as np
import numba as nb
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

F = np.float32


def v3(*a):
    return np.array(a, dtype=np.float64)


def unit(a):
    a = np.asarray(a, float)
    return a / max(np.linalg.norm(a), 1e-12)


# --- The shapes ---

class Shapes:
    """Shapes are added in order. In each layer, `cut` removes from what is there already."""
    def __init__(self, layers, bones):
        self.layers = {n: i for i, n in enumerate(layers)}
        self.bones = {b[0]: i for i, b in enumerate(bones)}
        self.rows = []

    def _row(self, kind, layer, bone, k, cut):
        r = np.zeros(24)
        r[0] = kind; r[1] = -1 if cut else 1; r[2] = max(k, 1e-5); r[3] = self.layers[layer]
        r[4] = -1 if bone is None else self.bones[bone]
        self.rows.append(r)
        return r

    def ball(self, layer, bone, at, size, k=0.03, turn=None, cut=False):
        """An ellipsoid. turn is a 3x3 matrix whose columns are its own x, y and z directions."""
        r = self._row(0, layer, bone, k, cut)
        r[5:8] = at; r[8:11] = size if np.ndim(size) else (size,) * 3
        r[13:22] = (np.eye(3) if turn is None else np.asarray(turn)).T.ravel()

    def rod(self, layer, bone, a, b, ra, rb=None, k=0.03, flat=None, by=1.0, cut=False):
        """A rounded rod from a to b. flat is a direction in which it is `by` times thinner."""
        r = self._row(1, layer, bone, k, cut)
        r[5:8] = a; r[8:11] = b; r[11] = ra; r[12] = ra if rb is None else rb
        r[13:16] = unit(flat) if flat is not None else (1, 0, 0); r[16] = by

    def box(self, layer, bone, at, half, edge=0.004, k=0.004, turn=None, cut=False):
        r = self._row(2, layer, bone, k, cut)
        r[5:8] = at; r[8:11] = half; r[11] = edge
        r[13:22] = (np.eye(3) if turn is None else np.asarray(turn)).T.ravel()

    def path(self, layer, bone, points, radii, k=0.01, **more):
        for i in range(len(points) - 1):
            self.rod(layer, bone, points[i], points[i + 1], radii[i], radii[i + 1], k, **more)

    def ring(self, layer, bone, at, rx, rz, thick, k=0.004, tilt=0.0, count=20):
        at = np.asarray(at, float)
        p = [at + (rx * math.sin(a), -math.cos(a) * rz * math.sin(tilt), -math.cos(a) * rz * math.cos(tilt)) for a in np.linspace(0, 2 * math.pi, count + 1)]
        self.path(layer, bone, p, [thick] * (count + 1), k)

    def table(self):
        return np.array(self.rows, dtype=F)


def frame(down, side):
    """A 3x3 turn with y against `down` and x close to `side`."""
    y = -unit(down); x = unit(np.asarray(side, float) - y * np.dot(side, y))
    return np.stack([x, y, np.cross(x, y)], 1)


@nb.njit(fastmath=True, inline='always')
def _one(r, x, y, z):
    if r[0] == 1:
        px = x - r[5]; py = y - r[6]; pz = z - r[7]
        bx = r[8] - r[5]; by = r[9] - r[6]; bz = r[10] - r[7]
        s = r[16] - 1.0
        if s != 0.0:
            c = (px * r[13] + py * r[14] + pz * r[15]) * s
            px += c * r[13]; py += c * r[14]; pz += c * r[15]
            c = (bx * r[13] + by * r[14] + bz * r[15]) * s
            bx += c * r[13]; by += c * r[14]; bz += c * r[15]
        t = (px * bx + py * by + pz * bz) / max(bx * bx + by * by + bz * bz, 1e-12)
        t = min(max(t, 0.0), 1.0)
        qx = px - t * bx; qy = py - t * by; qz = pz - t * bz
        n = math.sqrt(qx * qx + qy * qy + qz * qz) + 1e-9
        d = n - (r[11] + (r[12] - r[11]) * t)
        if s != 0.0:
            c = (qx * r[13] + qy * r[14] + qz * r[15]) / n
            d /= math.sqrt(1.0 + c * c * (r[16] * r[16] - 1.0))
        return d
    px = x - r[5]; py = y - r[6]; pz = z - r[7]
    ax = px * r[13] + py * r[14] + pz * r[15]
    ay = px * r[16] + py * r[17] + pz * r[18]
    az = px * r[19] + py * r[20] + pz * r[21]
    if r[0] == 0:
        k0 = math.sqrt((ax / r[8]) ** 2 + (ay / r[9]) ** 2 + (az / r[10]) ** 2)
        k1 = math.sqrt((ax / r[8] ** 2) ** 2 + (ay / r[9] ** 2) ** 2 + (az / r[10] ** 2) ** 2)
        if k1 < 1e-9:
            return -min(r[8], r[9], r[10])
        return k0 * (k0 - 1.0) / k1
    qx = abs(ax) - r[8] + r[11]; qy = abs(ay) - r[9] + r[11]; qz = abs(az) - r[10] + r[11]
    return math.sqrt(max(qx, 0.0) ** 2 + max(qy, 0.0) ** 2 + max(qz, 0.0) ** 2) + min(max(qx, qy, qz), 0.0) - r[11]


@nb.njit(parallel=True, fastmath=True)
def _field(P, R, layers):
    out = np.full((P.shape[0], layers), 9.0, dtype=np.float32)
    for i in nb.prange(P.shape[0]):
        for j in range(R.shape[0]):
            r = R[j]; l = int(r[3]); k = r[2]; c = out[i, l]
            d = _one(r, P[i, 0], P[i, 1], P[i, 2])
            if r[1] > 0:
                h = max(k - abs(c - d), 0.0) / k
                out[i, l] = min(c, d) - h * h * k * 0.25
            else:
                h = max(k - abs(c + d), 0.0) / k
                out[i, l] = max(c, -d) + h * h * k * 0.25
    return out


@nb.njit(parallel=True, fastmath=True)
def _bone_distance(P, R, bones):
    out = np.full((P.shape[0], bones), 9.0, dtype=np.float32)
    for i in nb.prange(P.shape[0]):
        for j in range(R.shape[0]):
            b = int(R[j, 4])
            if b >= 0 and R[j, 1] > 0:
                out[i, b] = min(out[i, b], _one(R[j], P[i, 0], P[i, 1], P[i, 2]))
    return out


# --- Noise ---

@nb.njit(fastmath=True, inline='always')
def _hash(x, y, z, s):
    n = (x * 374761393 + y * 668265263 + z * 1274126177 + s * 974711) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1103515245) & 0xFFFFFFFF
    n = ((n ^ (n >> 16)) * 1540483477) & 0xFFFFFFFF
    return ((n ^ (n >> 15)) & 0xFFFFFF) / 16777215.0


@nb.njit(parallel=True, fastmath=True)
def _noise(P, sx, sy, sz, octaves, seed):
    out = np.empty(P.shape[0], dtype=np.float32)
    for i in nb.prange(P.shape[0]):
        total = 0.0; amp = 0.5; f = 1.0
        for o in range(octaves):
            x = P[i, 0] * sx * f + 100.0; y = P[i, 1] * sy * f + 100.0; z = P[i, 2] * sz * f + 100.0
            a = int(math.floor(x)); b = int(math.floor(y)); c = int(math.floor(z))
            u = x - a; v = y - b; w = z - c
            u = u * u * (3 - 2 * u); v = v * v * (3 - 2 * v); w = w * w * (3 - 2 * w)
            t = 0.0
            for da in range(2):
                for db in range(2):
                    for dc in range(2):
                        t += _hash(a + da, b + db, c + dc, seed + o) * (u if da else 1 - u) * (v if db else 1 - v) * (w if dc else 1 - w)
            total += (t * 2 - 1) * amp; amp *= 0.5; f *= 2.03
        out[i] = total
    return out


def noise(P, scale, octaves=3, seed=0):
    """Soft random values around 0, roughly -0.6 to 0.6. scale may differ for x, y and z."""
    s = scale if np.ndim(scale) else (scale,) * 3
    return _noise(P, float(s[0]), float(s[1]), float(s[2]), octaves, seed)


@nb.njit(parallel=True, fastmath=True)
def _cells(P, scale, seed):
    out = np.empty((P.shape[0], 2), dtype=np.float32)
    for i in nb.prange(P.shape[0]):
        x = P[i, 0] * scale + 100.0; y = P[i, 1] * scale + 100.0; z = P[i, 2] * scale + 100.0
        a = int(math.floor(x)); b = int(math.floor(y)); c = int(math.floor(z)); f1 = 9.0; f2 = 9.0; who = 0.0
        for da in range(-1, 2):
            for db in range(-1, 2):
                for dc in range(-1, 2):
                    ia = a + da; ib = b + db; ic = c + dc
                    d = math.sqrt((ia + _hash(ia, ib, ic, seed) - x) ** 2 + (ib + _hash(ia, ib, ic, seed + 1) - y) ** 2 + (ic + _hash(ia, ib, ic, seed + 2) - z) ** 2)
                    if d < f1:
                        f2 = f1; f1 = d; who = _hash(ia, ib, ic, seed + 3)
                    elif d < f2:
                        f2 = d
        out[i, 0] = f2 - f1; out[i, 1] = who
    return out


def cells(P, scale, seed=0):
    """Scales: distance to the edge of each cell, and a random number for each cell."""
    c = _cells(P, float(scale), seed)
    return c[:, 0], c[:, 1]


def ramp(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def rgb(html):
    return np.array([int(html[i:i + 2], 16) for i in (0, 2, 4)], dtype=F) / 255


def mix(a, b, t):
    t = np.asarray(t, dtype=F)
    return a * (1 - t[..., None]) + b * t[..., None]


# --- From shapes to a model ---

class Model:
    """A model gives: name, bones, shapes, box (two corners), and the functions layers() and paint()."""
    name = ''; bones = []; triangles = 14000; step = 0.0035; size = 2048; blend = 0.022
    detail_from = None   # function: which faces get a bigger share of the texture
    detail_times = 2.0

    def field(self, P):
        return _field(P.astype(F), self.table, len(self.shapes.layers))

    def layers(self, P, raw, fine):
        """Distance to each material. fine adds small details that only the textures show."""
        raise NotImplementedError

    def paint(self, P, N, raw, D, which, shade):
        """Returns color (n,3), roughness, metal and glow (n,3)."""
        raise NotImplementedError

    def distance(self, P, fine=False):
        out = np.empty(len(P), dtype=F)
        for i in range(0, len(P), 2000000):
            q = P[i:i + 2000000].astype(F)
            out[i:i + 2000000] = self.layers(q, self.field(q), fine).min(1)
        return out

    def slope(self, P, e, fine=False):
        n = np.zeros((len(P), 3), dtype=np.float64)
        for s in ((1, -1, -1), (-1, -1, 1), (-1, 1, -1), (1, 1, 1)):
            s = np.array(s, dtype=F)
            n += s * self.distance(P + s * e, fine)[:, None]
        return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)

    def snap(self, layer, start, way, skin=0.0):
        """Walks from start until it hits a layer. Used to lay things on a surface."""
        p = np.array(start, float); way = unit(way); l = self.shapes.layers[layer]
        t = np.linspace(0, 0.5, 2001); q = p + way * t[:, None]
        d = _field(q.astype(F), self.shapes.table(), len(self.shapes.layers))[:, l] - skin
        hit = np.nonzero(d <= 0)[0]
        if len(hit) == 0:
            raise ValueError('%s: nothing of %s from %s' % (self.name, layer, start))
        return q[hit[0]]

    def build(self, folder):
        import fast_simplification, xatlas
        from skimage.measure import marching_cubes
        from scipy import ndimage, sparse
        from scipy.sparse import csgraph
        from glb import write_glb
        t0 = time.time(); self.table = self.shapes.table()
        lo, hi = (np.array(c, float) for c in self.box); h = self.step; B = 8
        n = np.ceil((hi - lo) / h / B).astype(int)
        # Only measure closely near the surface
        g = np.stack(np.meshgrid(*[lo[i] + (np.arange(n[i]) + 0.5) * h * B for i in range(3)], indexing='ij'), -1).reshape(-1, 3)
        c = self.distance(g); near = np.nonzero(np.abs(c) < h * B * 1.3 + 0.012)[0]
        vol = np.repeat(np.repeat(np.repeat(c.reshape(n), B, 0), B, 1), B, 2).astype(F)
        o = np.stack(np.meshgrid(*[np.arange(B)] * 3, indexing='ij'), -1).reshape(-1, 3)
        for i in range(0, len(near), 4000):
            corner = np.stack(np.unravel_index(near[i:i + 4000], n), 1) * B
            at = (corner[:, None] + o[None]).reshape(-1, 3)
            vol[at[:, 0], at[:, 1], at[:, 2]] = self.distance(lo + at * h)
        P, faces, _, _ = marching_cubes(vol, 0.0, spacing=(h,) * 3, gradient_direction='ascent'); P = P + lo; del vol
        # Throw away loose crumbs and hollow spaces
        links = sparse.coo_matrix((np.ones(len(faces) * 2), (faces[:, [0, 1]].T.ravel(), faces[:, [1, 2]].T.ravel())), shape=(len(P),) * 2)
        count, label = csgraph.connected_components(links, directed=False); part = label[faces[:, 0]]
        a, b, d = (P[faces[:, i]] for i in range(3)); volume = np.bincount(part, np.einsum('ij,ij->i', a, np.cross(b, d)) / 6, minlength=count)
        if volume.sum() < 0:
            faces = faces[:, ::-1]; volume = -volume
        faces = faces[(volume > 2e-7)[part]]; many = len(faces)
        P, faces = fast_simplification.simplify(P.astype(F), faces.astype(np.int64), target_count=self.triangles, agg=3)
        P = P.astype(float)
        for i in range(3):
            P -= self.slope(P, 0.002) * np.clip(self.distance(P), -0.004, 0.004)[:, None]
        a, b, d = (P[faces[:, i]] for i in range(3)); ok = np.linalg.norm(np.cross(b - a, d - a), axis=1) > 1e-9; faces = faces[ok]
        used = np.unique(faces); back = np.full(len(P), -1); back[used] = np.arange(len(used)); P = P[used]; faces = back[faces]
        print('%s: %d triangles from %d, %d points, parts %d, %.0f s' % (self.name, len(faces), many, len(P), (volume > 2e-7).sum(), time.time() - t0)); sys.stdout.flush()
        W = self.weights(P, faces)
        # Unfold it. Faces that need more detail are unfolded bigger.
        big = self.detail_from(P[faces].mean(1)) if self.detail_from else np.zeros(len(faces), bool)
        atlas = xatlas.Atlas(); sets = [(faces[~big], 1.0)] + ([(faces[big], self.detail_times)] if big.any() else [])
        parts = []
        for f, times in sets:
            u, inv = np.unique(f, return_inverse=True); atlas.add_mesh((P[u] * times).astype(F), inv.reshape(-1, 3).astype(np.uint32)); parts.append(u)
        pack = xatlas.PackOptions(); pack.resolution = self.size; pack.padding = 5; pack.bilinear = True
        chart = xatlas.ChartOptions(); chart.max_iterations = 3; chart.normal_deviation_weight = 1.2; chart.max_cost = 4.0
        atlas.generate(chart, pack)
        src, uv, tri = [], [], []; base = 0
        for i, u in enumerate(parts):
            m, f, t = atlas[i]; src.append(u[m]); tri.append(f.astype(np.int64) + base); uv.append(t); base += len(m)
        src = np.concatenate(src); tri = np.concatenate(tri); uv = np.concatenate(uv)
        if atlas.atlas_count != 1:
            print('  warning: %d texture sheets' % atlas.atlas_count)
        P = P[src]; W = W[src]; N = self.slope(P, 0.003)
        T = _tangents(P, N, uv, tri)
        print('  unfolded into %d pieces, %d points, %.0f%% of the sheet used, %.0f s' % (atlas.chart_count, len(P), atlas.utilization * 100, time.time() - t0)); sys.stdout.flush()
        images = self.bake(P, N, T, uv, tri)
        order = np.argsort(-W, 1)[:, :4]; w = np.take_along_axis(W, order, 1); w[w < 0.01] = 0; w /= w.sum(1, keepdims=True)
        path = os.path.join(folder, self.name + '.glb')
        write_glb(path, self.name, P, N, T, uv, tri, order, w, self.bones, images)
        print('  %s, %.1f MB, %.0f s' % (path, os.path.getsize(path) / 1e6, time.time() - t0)); sys.stdout.flush()

    def weights(self, P, faces):
        """How much each joint moves each point: the closest shapes win, softly, and then it is smoothed out."""
        from scipy import sparse
        d = _bone_distance(P.astype(F), self.table, len(self.bones)); d = np.maximum(d, 0)
        W = np.exp(-(d - d.min(1, keepdims=True)) / self.blend); W[d > 5] = 0
        W = self.fix_weights(P, W); W /= W.sum(1, keepdims=True)
        e = np.concatenate([faces[:, [0, 1]], faces[:, [1, 2]], faces[:, [2, 0]]]); e = np.concatenate([e, e[:, ::-1]])
        A = sparse.csr_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(P),) * 2); A.data[:] = 1; A = sparse.diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
        for i in range(3):
            W = 0.5 * W + 0.5 * (A @ W)
        W = self.fix_weights(P, W)
        return W / W.sum(1, keepdims=True)

    def fix_weights(self, P, W):
        return W

    def bake(self, P, N, T, uv, tri):
        from scipy import ndimage
        S = self.size; who, bary = _raster(uv.astype(np.float64) * S, tri, S)
        y, x = np.nonzero(who >= 0); t = tri[who[y, x]]; b = bary[y, x][..., None].astype(float)
        pick = lambda A: (A[t] * b).sum(1)
        p = pick(P); n = pick(N); n /= np.linalg.norm(n, axis=1, keepdims=True)
        tan = pick(T[:, :3]); tan -= n * (tan * n).sum(1, keepdims=True); tan /= np.maximum(np.linalg.norm(tan, axis=1, keepdims=True), 1e-9); bit = np.cross(n, tan) * T[t[:, 0], 3:4]
        for i in range(3):
            p = p - n * np.clip(self.distance(p, True), -0.004, 0.004)[:, None]
        real = self.slope(p, 0.0009, True)
        # A point whose own surface looks away is hidden in a crease; keep the simple normal there.
        real = np.where(((real * n).sum(1) > 0.1)[:, None], real, n)
        local = np.stack([(real * tan).sum(1), (real * bit).sum(1), (real * n).sum(1)], 1)
        shade = np.ones(len(p))
        for far, part in ((0.008, 0.35), (0.025, 0.40), (0.07, 0.40)):
            shade -= part * np.clip(1 - self.distance(p + n * far) / far, 0, 1)
        shade = np.clip(shade, 0.12, 1)
        color = np.empty((len(p), 3), F); rough = np.empty(len(p), F); metal = np.empty(len(p), F); glow = np.empty((len(p), 3), F)
        for i in range(0, len(p), 1000000):
            s = slice(i, i + 1000000); q = p[s].astype(F); raw = self.field(q); D = self.layers(q, raw, True)
            color[s], rough[s], metal[s], glow[s] = self.paint(q, real[s].astype(F), raw, D, D.argmin(1), shade[s].astype(F))
        color = np.clip(color, 0, 1) * (0.55 + 0.45 * shade[:, None])
        # Spread the colors past the edges of each piece, so that no seams show.
        near = ndimage.distance_transform_edt(who < 0, return_distances=False, return_indices=True)
        def sheet(values, side):
            out = np.zeros((S, S, 3), F); out[y, x] = values; out = out[near[0], near[1]]
            im = Image.fromarray((np.clip(out, 0, 1) * 255 + 0.5).astype(np.uint8))
            f = io.BytesIO(); (im if side == S else im.resize((side, side), Image.BOX)).save(f, 'PNG', optimize=True); return f.getvalue()
        images = {'color': sheet(color, S), 'orm': sheet(np.stack([shade, rough, metal], 1), S // 2), 'normal': sheet(local * 0.5 + 0.5, S)}
        if glow.max() > 0.02:
            images['glow'] = sheet(glow, S // 2)
        return images


@nb.njit
def _raster(uv, tri, S):
    who = np.full((S, S), -1, dtype=np.int32); bary = np.zeros((S, S, 3), dtype=np.float32)
    for t in range(tri.shape[0]):
        ax, ay = uv[tri[t, 0]]; bx, by = uv[tri[t, 1]]; cx, cy = uv[tri[t, 2]]
        area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
        if abs(area) < 1e-9:
            continue
        for y in range(max(int(min(ay, by, cy)) - 1, 0), min(int(max(ay, by, cy)) + 2, S)):
            for x in range(max(int(min(ax, bx, cx)) - 1, 0), min(int(max(ax, bx, cx)) + 2, S)):
                px = x + 0.5; py = y + 0.5
                u = ((bx - px) * (cy - py) - (by - py) * (cx - px)) / area
                v = ((cx - px) * (ay - py) - (cy - py) * (ax - px)) / area
                w = 1 - u - v
                if u >= -1e-6 and v >= -1e-6 and w >= -1e-6:
                    who[y, x] = t; bary[y, x, 0] = u; bary[y, x, 1] = v; bary[y, x, 2] = w
    return who, bary


def _tangents(P, N, uv, tri):
    a, b, c = (P[tri[:, i]] for i in range(3)); ua, ub, uc = (uv[tri[:, i]].astype(float) for i in range(3))
    e1 = b - a; e2 = c - a; d1 = ub - ua; d2 = uc - ua; det = d1[:, 0] * d2[:, 1] - d1[:, 1] * d2[:, 0]; det = np.where(np.abs(det) < 1e-14, 1e-14, det)
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) / det[:, None]; s = (e2 * d1[:, 0:1] - e1 * d2[:, 0:1]) / det[:, None]
    # The picture's v goes down and glTF's normal map has green up, so the second direction is flipped.
    s = -s
    T = np.zeros_like(P); S = np.zeros_like(P); area = np.abs(det)[:, None]
    for i in range(3):
        np.add.at(T, tri[:, i], t * area); np.add.at(S, tri[:, i], s * area)
    T -= N * (T * N).sum(1, keepdims=True); T /= np.maximum(np.linalg.norm(T, axis=1, keepdims=True), 1e-12)
    hand = np.where((np.cross(N, T) * S).sum(1) < 0, -1.0, 1.0)
    return np.concatenate([T, hand[:, None]], 1)
