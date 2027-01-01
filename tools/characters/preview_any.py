"""Prepares a raw model of any animal for a look inside the game, before joints are made.
usage: preview_any.py RAW.glb PICTURE OUT.glb LENGTH_IN_METRES"""
import os, sys
import numpy as np
import assemble as A
from meshes import load, face_front, stand
from preview import lighten


def turn(m):
    """Long side along z, the thick end (head, neck and body) in front, the thin end (tail) behind. Returns how far it had to turn."""
    flat = m.P[:, [0, 2]] - (m.P[:, [0, 2]].max(0) + m.P[:, [0, 2]].min(0)) / 2; way = np.linalg.svd(flat - flat.mean(0), full_matrices=False)[2][0]; along = flat @ way; a, b = along.min(), along.max(); tip = .12 * (b - a)
    high = lambda k: np.ptp(m.P[k, 1]); way = way if high(along > b - tip) > high(along < a + tip) else -way
    x, z = m.P[:, 0].copy(), m.P[:, 2].copy(); nx, nz = m.N[:, 0].copy(), m.N[:, 2].copy()
    m.P[:, 0] = -(x * way[1] - z * way[0]); m.P[:, 2] = -(x * way[0] + z * way[1]); m.N[:, 0] = -(nx * way[1] - nz * way[0]); m.N[:, 2] = -(nx * way[0] + nz * way[1])
    mid = (m.P.max(0) + m.P.min(0)) / 2; m.P[:, [0, 2]] -= mid[[0, 2]]; return np.degrees(np.arccos(np.clip(way @ [0, -1], -1, 1)))


def facts(m):
    """Numbers to compare with the skeleton: height, width, how far the head turns to a side, where feet stand, how straight the tail is."""
    P = m.P; L = np.ptp(P[:, 2]); front = P[P[:, 2] < P[:, 2].min() + .07 * L]; tail = P[P[:, 2] > P[:, 2].max() - .25 * L]; low = P[P[:, 1] < .04 * np.ptp(P[:, 1])]; feet = []
    for p in low[np.argsort(low[:, 2])]:
        near = [f for f in feet if np.hypot(*(np.mean(f, 0) - p[[0, 2]])) < .045 * L]; near[0].append(p[[0, 2]]) if near else feet.append([p[[0, 2]]])
    return 'long %.2f, high %.2f, wide %.2f, head to the side %.2f, head height %.2f, tail bends %.2f to the side, feet %s' % (L, P[:, 1].max(), np.ptp(P[:, 0]), front[:, 0].mean(), front[:, 1].mean(), np.ptp([tail[(tail[:, 2] > a) & (tail[:, 2] <= a + .05 * L), 0].mean() for a in np.linspace(tail[:, 2].min(), tail[:, 2].max() - .05 * L, 5)]), [tuple(np.round(np.mean(f, 0), 2)) for f in feet if len(f) > 5])


if __name__ == '__main__':
    raw, picture, out, long = sys.argv[1:5]; m, _ = load(raw); deg = turn(face_front(m)); stand(m, long=float(long)); light = lighten(m, picture)
    print(os.path.basename(raw), 'turned %.0f degrees, %d triangles,' % (deg, len(m.F)), facts(m), 'light %.2f, picture %.2f, lifted %.2f' % light)
    A.OUT = os.path.dirname(os.path.abspath(out)) + '/'; os.makedirs(A.OUT, exist_ok=True); A.save(os.path.basename(out)[:-4], m, [('root', -1, (0., 0., 0.))] + [('spare%d' % i, 0, (0., 0., 0.)) for i in range(3)], np.eye(4)[np.zeros(len(m.P), int)])
