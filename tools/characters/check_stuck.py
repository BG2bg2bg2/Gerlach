"""Finds skin that joins an arm to the rest of the body, below the armpit. A good model has none.
usage: check_stuck.py [man|woman]"""
import json, struct, sys
import numpy as np
import assemble as A


def read(path):
    b = open(path, 'rb').read(); n = struct.unpack('<I', b[12:16])[0]; j = json.loads(b[20:20 + n]); d = b[28 + n:]
    def acc(i):
        a = j['accessors'][i]; v = j['bufferViews'][a['bufferView']]; t = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}[a['componentType']]; k = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        return np.frombuffer(d, t, a['count'] * k, v.get('byteOffset', 0) + a.get('byteOffset', 0)).reshape(-1, k)
    p = j['meshes'][0]['primitives'][0]; at = p['attributes']; return acc(at['POSITION']).astype(float), acc(p['indices']).reshape(-1, 3).astype(int), acc(at['JOINTS_0']).astype(int), acc(at['WEIGHTS_0']).astype(float)


def check(name):
    P, F, J, w = read(A.OUT + name + '.glb'); bones = [n for n, _, _ in A.people_bones(A.PEOPLE[name]['bones'])]; W = np.zeros((len(P), len(bones))); np.add.at(W, (np.arange(len(P))[:, None], J), w); total = 0
    for s in '_l', '_r':
        arm = W[:, [bones.index(b + s) for b in ('arm', 'fore', 'hand')]].sum(1); elbow = A.PEOPLE[name]['bones']['fore' + s][1]
        jump = np.ptp(arm[F], axis=1); low = P[F].mean(1)[:, 1] < elbow + .08; bad = low & (jump > .25); half = low & (arm[F].min(1) > .1) & (arm[F].max(1) < .9); q = P[F[bad | half]].reshape(-1, 3); total += bad.sum() + half.sum()
        print(name, s[1], 'triangles that stretch: %d, half and half: %d' % (bad.sum(), half.sum()), '' if len(q) == 0 else 'from %s to %s' % (q.min(0).round(3), q.max(0).round(3)))
    return total


if __name__ == '__main__':
    sys.exit(1 if sum([check(n) for n in sys.argv[1:] or ['man', 'woman']]) else 0)
