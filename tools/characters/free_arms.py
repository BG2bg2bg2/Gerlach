"""Cuts arms free that the raw model has fused to the body, for example a glove that touches a pocket."""
import numpy as np
from scipy import sparse
from scipy.sparse import csgraph
from meshes import Mesh


def _rod(X, a, b):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.clip(((X - a) @ (b - a)) / ((b - a) ** 2).sum(), 0, 1); return np.linalg.norm(X - a - t[:, None] * (b - a), axis=1)


def _weld(P):
    _, same = np.unique(np.round(P / 1e-5).astype(np.int64), axis=0, return_inverse=True); return same.ravel()


def free_arms(m, b, thick):
    """Returns the mesh with both arms cut loose, and for each point: 0 anything, 1 left arm, 2 right arm, 3 body."""
    side = np.zeros(len(m.P), int)
    for number, s, k in ((1, '_l', -1), (2, '_r', 1)):
        m, side = _free(m, side, number, k, *(np.array(b[n + s], float) for n in ('fore', 'hand', 'thigh', 'shin')), np.array(b['hips'], float), thick)
    return m, side


def _free(m, side, number, k, fore, hand, thigh, shin, hips, thick):
    P, F = m.P, m.F; same = _weld(P); mid = P[F].mean(1); top = fore[1] + .04; low = mid[:, 1] < top; mine = low & (mid[:, 0] * k > .02)
    palm = hand + [0, -.13, -.05]
    d_arm = np.minimum(_rod(mid, fore, hand) - .050 * thick, _rod(mid, hand, palm) - .035); d_leg = np.minimum(_rod(mid, thigh, shin) - .085 * thick, _rod(mid, hips, thigh * [.6, 1, 1]) - .10 * thick)
    arm = mine & (d_arm < .012) & (d_arm < d_leg - .015); body = low & ~arm & ((d_leg < .02) & (d_leg < d_arm - .015) | (mid[:, 0] * k < .10 * thick))
    # The shortest cut over the skin between the two. Cutting along a crease is cheaper than across smooth skin.
    f = same[F]; e = np.concatenate([f[:, [0, 1]], f[:, [1, 2]], f[:, [2, 0]]]); owner = np.tile(np.arange(len(F)), 3); key = np.sort(e, 1); o = np.lexsort((key[:, 1], key[:, 0])); key, owner = key[o], owner[o]; pair = np.nonzero((key[1:] == key[:-1]).all(1))[0]; i, j = owner[pair], owner[pair + 1]; ok = low[i] & low[j]; pair, i, j = pair[ok], i[ok], j[ok]
    where = np.zeros((same.max() + 1, 3)); where[same] = P; long = np.linalg.norm(where[key[pair, 0]] - where[key[pair, 1]], axis=1); n = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    bend = 1 - (n[i] * n[j]).sum(1); hollow = ((mid[j] - mid[i]) * n[i]).sum(1) > 0; cost = np.maximum((long * np.where(hollow, 1 / (1 + 4 * bend), 1.0) * 1e5).astype(np.int32), 1)
    N = len(F); S, T = N, N + 1; big = 10 ** 8; a, c = np.nonzero(arm)[0], np.nonzero(body)[0]
    G = sparse.csr_matrix((np.r_[cost, cost, np.full(len(a) + len(c), big)].astype(np.int32), (np.r_[i, j, np.full(len(a), S), c], np.r_[j, i, a, np.full(len(c), T)])), shape=(N + 2, N + 2)); flow = csgraph.maximum_flow(G, S, T); rest = G - flow.flow; rest.data[rest.data < 0] = 0; rest.eliminate_zeros()
    reach = csgraph.breadth_first_order(rest, S, return_predecessors=False); is_arm = np.zeros(N + 2, bool); is_arm[reach] = True; is_arm = is_arm[:N] & low
    # Small loose parts belong to whatever is closest.
    crossing = is_arm[i] != is_arm[j]; print('  %s hand: cut %.0f cm of skin' % ('left' if k < 0 else 'right', 100 * long[crossing].sum()))
    cut = {tuple(x) for x in key[pair[crossing]]}
    # Points of the arm become its own
    Q, UV, sd, FF = list(P), list(m.UV), list(side), F.copy(); own = {}
    others = np.zeros(len(P), bool); others[F[~is_arm].ravel()] = True
    for t in np.nonzero(is_arm)[0]:
        for c3 in range(3):
            v = F[t, c3]
            if others[v] and mid[t, 1] < top - .02:
                if v not in own: own[v] = len(Q); Q.append(P[v].copy()); UV.append(m.UV[v]); sd.append(number)
                FF[t, c3] = own[v]
    Q, UV, sd = np.array(Q), np.array(UV), np.array(sd); av = np.unique(FF[is_arm]); sd[av] = number; bv = np.unique(FF[low & ~is_arm & (mid[:, 0] * k > 0)]); sd[bv[sd[bv] == 0]] = 3
    # Close the holes on both sides
    extra, lids = [], []
    for part, sign in ((is_arm, 1), (~is_arm, -1)):
        nxt = {}
        for t in np.nonzero(part & low)[0]:
            for c3 in range(3):
                u, v = FF[t, c3], FF[t, (c3 + 1) % 3]; su, sv = same[F[t, c3]], same[F[t, (c3 + 1) % 3]]
                if (min(su, sv), max(su, sv)) in cut: nxt.setdefault(sv, []).append((su, v, u))
        while nxt:
            start = at = next(iter(nxt)); loop = []
            while at in nxt:
                go = nxt[at].pop();
                if not nxt[at]: del nxt[at]
                loop.append(go); at = go[0]
                if at == start: break
            ring = np.array([Q[g[1]] for g in loop]); uv = np.array([UV[g[1]] for g in loop]); one = uv[len(uv) // 2]; base = len(Q) + len(extra); center = ring.mean(0)
            extra += [(p, one, number if sign > 0 else 3) for p in ring] + [(center, one, number if sign > 0 else 3)]; L = len(ring); ends = L if at == start else L - 1; lids += [(base + q, base + (q + 1) % L, base + L) for q in range(ends)]
            print('    closed a hole of %d points, %.1f cm wide, at %s%s' % (L, 100 * np.ptp(ring, axis=0).max(), center.round(3), '' if at == start else '  (open end)'))
    if extra: Q = np.concatenate([Q, [x[0] for x in extra]]); UV = np.concatenate([UV, [x[1] for x in extra]]); sd = np.concatenate([sd, [x[2] for x in extra]]); FF = np.concatenate([FF, np.array(lids, int).reshape(-1, 3)])
    # A hair of space between the two, so that they are never joined again.
    Q[(sd == number)] += [k * .0015, 0, 0]; return Mesh(Q, None, UV, FF, m.images), sd
