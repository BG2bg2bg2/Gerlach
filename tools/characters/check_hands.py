"""Where the palm and the fingers of each hand are, seen from the wrist joint, to place held things."""
import numpy as np
import assemble as A, meshes
for n in ('man', 'woman'):
    m, _ = meshes.load(A.OUT + n + '.glb'); w = np.array(A.PEOPLE[n]['bones']['hand_r']); k = (np.linalg.norm(m.P - w, axis=1) < .24) & (m.P[:, 1] < w[1] + .01) & (m.P[:, 0] > w[0] - .10) & (np.abs(m.P[:, 0] - w[0]) < .09); p = m.P[k] - w; print(n, len(p), 'lowest %.3f' % p[:, 1].min())
    for y in np.arange(-.01, p[:, 1].min(), -.02):
        s = p[np.abs(p[:, 1] - y) < .011]
        if len(s) > 4: print('  y%+.2f  x %+.3f..%+.3f  z %+.3f..%+.3f  middle x%+.3f z%+.3f' % (y, s[:, 0].min(), s[:, 0].max(), s[:, 2].min(), s[:, 2].max(), np.median(s[:, 0]), np.median(s[:, 2])))
