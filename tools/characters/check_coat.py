"""Shows where skin is visible between the feathers, from both sides, above and the front. S = skin where feathers should be, f = feather, . = bare on purpose."""
import io, json, struct, sys
import numpy as np, numba as nb
from PIL import Image
import assemble as A


def surfaces(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); d = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]; return np.frombuffer(d, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    out = []
    for p in j['meshes'][0]['primitives']:
        at = p['attributes']; ref = j['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index']; im = j['images'][j['textures'][ref]['source']]; v = j['bufferViews'][im['bufferView']]; s = v.get('byteOffset', 0); out.append((acc(at['POSITION']).astype(float), acc(p['indices']).reshape(-1, 3).astype(np.int64), acc(at['TEXCOORD_0']).astype(float), np.asarray(Image.open(io.BytesIO(d[s:s + v['byteLength']])).convert('RGBA')), acc(at['JOINTS_0']).astype(int), acc(at['WEIGHTS_0'])))
    return out


@nb.njit
def draw(X, Y, Z, UV, F, tex, W, H, who, depth, tag):
    h, w = tex.shape[0], tex.shape[1]
    for t in range(F.shape[0]):
        a, b, c = F[t]; ar = (X[b] - X[a]) * (Y[c] - Y[a]) - (Y[b] - Y[a]) * (X[c] - X[a])
        if abs(ar) < 1e-9: continue
        for y in range(max(int(min(Y[a], Y[b], Y[c])), 0), min(int(max(Y[a], Y[b], Y[c])) + 2, H)):
            for x in range(max(int(min(X[a], X[b], X[c])), 0), min(int(max(X[a], X[b], X[c])) + 2, W)):
                u = ((X[b] - x) * (Y[c] - y) - (Y[b] - y) * (X[c] - x)) / ar; v = ((X[c] - x) * (Y[a] - y) - (Y[c] - y) * (X[a] - x)) / ar; q = 1 - u - v
                if u < 0 or v < 0 or q < 0: continue
                z = u * Z[a] + v * Z[b] + q * Z[c]
                if z >= depth[y, x]: continue
                tu, tv = u * UV[a, 0] + v * UV[b, 0] + q * UV[c, 0], u * UV[a, 1] + v * UV[b, 1] + q * UV[c, 1]
                if tag > 0 and tex[min(max(int(tv * h), 0), h - 1), min(max(int(tu * w), 0), w - 1), 3] < 102: continue
                depth[y, x] = z; who[y, x] = tag if tag > 0 else -1 - t


if __name__ == '__main__':
    import raptor_parts
    names = list(raptor_parts.BONES); (P, F, UV, T, J, w), feather = surfaces(A.OUT + 'raptor.glb'); most = np.array([names[i].rstrip('0123456789') for i in np.take_along_axis(J, w.argmax(1)[:, None], 1)[:, 0]])[F[:, 0]]; mid = P[F].mean(1); wish = np.isin(most, ('body', 'neck', 'neck2', 'tail', 'thigh', 'arm')) | ((most == 'head') & (mid[:, 2] > -1.16) & (mid[:, 1] < 1.70)); wish &= ~((most == 'thigh') & (mid[:, 1] < .57)) & ~((most == 'arm') & (mid[:, 1] < .80)); W, H = 1200, 700
    for title, right, up, ahead in (('left side', (0, 0, 1), (0, 1, 0), (1, 0, 0)), ('right side', (0, 0, -1), (0, 1, 0), (-1, 0, 0)), ('above', (0, 0, 1), (1, 0, 0), (0, -1, 0)), ('below', (0, 0, 1), (-1, 0, 0), (0, 1, 0))):
        who = np.zeros((H, W), np.int64); depth = np.full((H, W), 9.0); look = lambda Q: (Q @ np.array(right, float) / 3.7 * W + W / 2, H / 2 - (Q @ np.array(up, float) - (.95 if up[1] else 0)) / 3.7 * W, Q @ np.array(ahead, float))
        draw(*look(P), UV, F, T, W, H, who, depth, 0); draw(*look(feather[0]), feather[2], feather[1], feather[3], W, H, who, depth, 1); skin = who < 0; bad = np.zeros_like(skin); bad[skin] = wish[-1 - who[skin]]; print('%s: skin shows on %.1f%% of the feathered area' % (title, 100 * bad.sum() / max((bad | (who == 1)).sum(), 1)))
        if '--map' in sys.argv:
            for y in range(0, H, 20):
                line = ''.join('S' if bad[y:y + 20, x:x + 10].mean() > .3 else 'f' if (who[y:y + 20, x:x + 10] == 1).mean() > .3 else '.' if skin[y:y + 20, x:x + 10].any() else ' ' for x in range(0, W, 10)); print(line) if line.strip() else None
