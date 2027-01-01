"""Small helpers to read, measure and cut models. Everything faces -Z with its feet on y = 0."""
import io, json, struct
import numpy as np
from PIL import Image


class Mesh:
    def __init__(self, P, N, UV, F, images):
        self.P, self.N, self.UV, self.F, self.images = P, N, UV, F, images

    def keep(self, faces):
        """Only these faces (a mask), without the points that nothing uses any more."""
        F = self.F[faces]; used = np.unique(F); back = np.full(len(self.P), -1); back[used] = np.arange(len(used))
        return Mesh(self.P[used], self.N[used], self.UV[used], back[F], self.images)

    def middles(self):
        return self.P[self.F].mean(1)


def load(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); data = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        start = v.get('byteOffset', 0) + a.get('byteOffset', 0); step = v.get('byteStride') or np.dtype(t).itemsize * k
        raw = np.lib.stride_tricks.as_strided(np.frombuffer(data, np.uint8, offset=start), (a['count'], np.dtype(t).itemsize * k), (step, 1)); return np.frombuffer(raw.tobytes(), t).reshape(a['count'], k)
    p = j['meshes'][0]['primitives'][0]; at = p['attributes']; m = j['materials'][p['material']]
    def pic(ref):
        if not ref: return None
        im = j['images'][j['textures'][ref['index']]['source']]; v = j['bufferViews'][im['bufferView']]; s = v.get('byteOffset', 0); return Image.open(io.BytesIO(data[s:s + v['byteLength']])).convert('RGB')
    pbr = m['pbrMetallicRoughness']
    images = {'color': pic(pbr.get('baseColorTexture')), 'orm': pic(pbr.get('metallicRoughnessTexture')), 'normal': pic(m.get('normalTexture')), 'ao': pic(m.get('occlusionTexture'))}
    P = acc(at['POSITION']).astype(float); N = acc(at['NORMAL']).astype(float) if 'NORMAL' in at else None
    return Mesh(P, N, acc(at['TEXCOORD_0']).astype(float), acc(p['indices']).reshape(-1, 3).astype(np.int64), images), j


def face_front(m):
    """Models from a picture look towards +Z; ours look towards -Z."""
    m.P = m.P * [-1, 1, -1]; m.N = m.N * [-1, 1, -1] if m.N is not None else None
    return m


def stand(m, tall=None, long=None):
    size = m.P.max(0) - m.P.min(0); k = tall / size[1] if tall else long / size[2]
    m.P = m.P * k; low = m.P.min(0); high = m.P.max(0); m.P -= [0, low[1], 0]
    return m


def solid(P, F, h):
    """A grid of small cubes that are inside the model. Returns the grid and its first corner."""
    from scipy import ndimage
    lo = P.min(0) - 3 * h; n = np.ceil((P.max(0) - lo) / h).astype(int) + 4; g = np.zeros(n, bool)
    a, b, c = (P[F[:, i]] for i in range(3)); k = int(np.ceil(max(np.linalg.norm(b - a, axis=1).max(), np.linalg.norm(c - a, axis=1).max()) / h * 1.5)) + 1; k = min(k, 60)
    for i in range(k + 1):
        for l in range(k + 1 - i):
            q = ((a + (b - a) * i / k + (c - a) * l / k - lo) / h).astype(int); g[q[:, 0], q[:, 1], q[:, 2]] = True
    return ndimage.binary_fill_holes(g), lo


def slices(g, lo, h, y):
    """The separate pieces of the model at this height: list of (cubes, x middle, z middle, x size, z size)."""
    from scipy import ndimage
    s = g[:, int((y - lo[1]) / h), :]; lab, n = ndimage.label(s, np.ones((3, 3))); out = []
    for i in range(1, n + 1):
        x, z = np.nonzero(lab == i)
        if len(x) >= 6:
            out.append((len(x), lo[0] + (x.mean() + .5) * h, lo[2] + (z.mean() + .5) * h, (np.ptp(x) + 1) * h, (np.ptp(z) + 1) * h))
    return sorted(out, key=lambda t: t[1])
