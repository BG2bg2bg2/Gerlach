"""The alien raptor: teal scales, a coral crest and stripe, glowing spots. An original design, made in code.
It is sculpted standing, mouth slightly open. The joints match engine/godot/world/raptor_rig.gd."""
import math, os
import numpy as np
from sculpt import Model, Shapes, noise, cells, ramp, rgb, mix, v3, unit, frame, F

RAW = ['body', 'jaw', 'eye', 'teeth', 'claw', 'crest', 'mouth']
SKIN, EYE, TEETH, CLAW, CREST, MOUTH = range(6)
NECK = [v3(0, 1.17, -.40), v3(0, 1.30, -.58), v3(0, 1.47, -.70), v3(0, 1.625, -.770)]
SPINE = [v3(0, 1.135, -.36), v3(0, 1.115, -.12), v3(0, 1.120, .14), v3(0, 1.135, .34), v3(0, 1.140, .50)]
TAIL = [v3(0, 1.140, .47), v3(0, 1.150, .91), v3(0, 1.165, 1.33), v3(0, 1.180, 1.73), v3(0, 1.190, 2.11)]


class Raptor(Model):
    name = 'raptor'
    triangles = 22000
    step = 0.0048
    blend = 0.030
    detail_times = 1.9
    box = ((-.40, -.012, -1.42), (.40, 2.12, 2.16))

    def __init__(self):
        J = {'body': v3(0, 1.083, .04), 'neck': v3(0, 1.22, -.46), 'neck2': v3(0, 1.45, -.690), 'head': v3(0, 1.640, -.785), 'jaw': v3(0, 1.615, -.835)}
        self.bones = [('body', -1), ('neck', 0), ('neck2', 1), ('head', 2), ('jaw', 3)]
        for i in range(4):
            J['tail%d' % i] = TAIL[i]; self.bones.append(('tail%d' % i, 0 if i == 0 else len(self.bones) - 1))
        for i, s in enumerate((-1, 1)):
            b = len(self.bones)
            J['arm%d' % i] = v3(s * .142, 1.080, -.375); J['fore%d' % i] = v3(s * .186, .865, -.262); J['hand%d' % i] = v3(s * .168, .815, -.500)
            J['thigh%d' % i] = v3(s * .155, 1.083, .040); J['shin%d' % i] = v3(s * .186, .703, -.220); J['foot%d' % i] = v3(s * .186, .321, .102); J['toes%d' % i] = v3(s * .188, .040, .030)
            self.bones += [('arm%d' % i, 0), ('fore%d' % i, b), ('hand%d' % i, b + 1), ('thigh%d' % i, 0), ('shin%d' % i, b + 3), ('foot%d' % i, b + 4), ('toes%d' % i, b + 5)]
        self.joint = J; self.bones = [(n, p, tuple(J[n])) for n, p in self.bones]
        self.shapes = Shapes(RAW, self.bones); self._body(); self._head()
        for i, s in enumerate((-1, 1)):
            self._arm(i, s); self._leg(i, s)
        self.table = self.shapes.table()
        self.detail_from = lambda c: (c[:, 2] < -.80) & (c[:, 1] > 1.45)

    def _body(self):
        S = self.shapes; X = (1, 0, 0)
        S.rod('body', 'body', SPINE[0], SPINE[1], .222, .262, k=.10, flat=X, by=1.22)
        S.rod('body', 'body', SPINE[1], SPINE[2], .262, .240, k=.10, flat=X, by=1.20)
        S.rod('body', 'body', SPINE[2], SPINE[3], .240, .192, k=.10, flat=X, by=1.26)
        S.rod('body', 'body', SPINE[3], SPINE[4], .192, .142, k=.10, flat=X, by=1.18)
        S.ball('body', 'body', v3(0, .985, -.300), (.105, .105, .170), k=.09)                              # breast bone
        for s in (-1, 1):
            S.ball('body', 'body', v3(s * .098, 1.150, -.300), (.090, .150, .145), k=.07)                    # shoulder blade
            S.ball('body', 'body', v3(s * .060, 1.300, .020), (.050, .050, .300), k=.08)                     # muscles along the back
        S.rod('body', 'neck', NECK[0], NECK[1], .192, .152, k=.12, flat=X, by=1.20)
        S.rod('body', 'neck', NECK[1], NECK[2], .152, .126, k=.08, flat=X, by=1.16)
        S.rod('body', 'neck2', NECK[2], NECK[3], .126, .104, k=.07, flat=X, by=1.12)
        r = [.142, .108, .070, .044, .012]
        for i in range(4):
            S.rod('body', 'tail%d' % i, TAIL[i], TAIL[i + 1], r[i], r[i + 1], k=.07, flat=X, by=1.12)

    def _head(self):
        S = self.shapes; X = (1, 0, 0); b = lambda *a, **k: S.ball('body', 'head', *a, **k); r = lambda *a, **k: S.rod('body', 'head', *a, **k)
        b(v3(0, 1.690, -.845), (.079, .078, .112), k=.05)
        r(v3(0, 1.690, -.900), v3(0, 1.672, -1.080), .068, .053, k=.05, flat=X, by=1.12)
        r(v3(0, 1.672, -1.080), v3(0, 1.655, -1.225), .053, .040, k=.03, flat=X, by=1.08)
        r(v3(0, 1.738, -.930), v3(0, 1.708, -1.190), .017, .013, k=.04)                                    # ridge on the snout
        for s in (-1, 1):
            r(v3(s * .052, 1.650, -.900), v3(s * .030, 1.634, -1.205), .021, .017, k=.022)                   # upper lip
            b(v3(s * .058, 1.655, -.845), (.036, .052, .062), k=.04)                                        # cheek
            b(v3(s * .066, 1.712, -.925), (.024, .026, .036), k=.016, cut=True)
            S.path('body', 'head', [v3(s * .046, 1.752, -.850), v3(s * .066, 1.750, -.900), v3(s * .058, 1.735, -.965), v3(s * .040, 1.716, -1.020)], [.012, .0165, .0145, .008], k=.016)
            e = v3(s * .0570, 1.7130, -.9230); self.__dict__.setdefault('eyes', []).append(e); S.ball('eye', 'head', e, .0215, k=.001)
            for lift, g in ((.0165, .0062), (-.0175, .0056)):
                S.path('body', 'head', [e + v3(s * .011, lift * .15, .0235), e + v3(s * .0195, lift, .010), e + v3(s * .0195, lift, -.010), e + v3(s * .010, lift * .15, -.0240)], [.0045, g, g, .0045], k=.007)
            b(v3(s * .021, 1.686, -1.252), (.0062, .0065, .0110), k=.004, cut=True)                           # nostril
        # The lower jaw hangs a little open, so that it can move freely.
        way = lambda t, x=0.0: v3(x, 1.603 - .062 * t, -.840 - .350 * t)
        S.rod('jaw', 'jaw', way(-.06), way(.45), .037, .029, k=.03, flat=(0, 1, 0), by=1.15); S.rod('jaw', 'jaw', way(.45), way(1.0), .029, .021, k=.03, flat=(0, 1, 0), by=1.2)
        for s in (-1, 1):
            S.rod('jaw', 'jaw', way(-.10, s * .053), way(.55, s * .040), .021, .016, k=.02); S.rod('jaw', 'jaw', way(.55, s * .040), way(1.0, s * .020), .016, .014, k=.02)
            for i in range(12):                                                                              # teeth
                t = i / 11; x = s * (.0475 - .020 * t); up = v3(x, 1.632 - .006 * t, -.915 - .300 * t); long = (.040 - .016 * abs(t - .5)) * (1 if i % 2 else .78)
                S.rod('teeth', 'head', up, up + v3(0, -long, .006), .0074, .0010, k=.001)
                if i < 11:
                    t = (i + .5) / 11; low = way(.24 + .72 * t, s * (.0415 - .021 * t)) + v3(0, .014, 0); S.rod('teeth', 'jaw', low, low + v3(0, .0290 if i % 2 else .0225, .004), .0066, .0010, k=.001)
        S.rod('mouth', 'jaw', way(.02) + v3(0, .016, 0), way(.80) + v3(0, .010, 0), .021, .011, k=.01, flat=(0, 1, 0), by=1.7)   # tongue

    def _arm(self, i, s):
        S = self.shapes; J = self.joint; a, e, w = J['arm%d' % i], J['fore%d' % i], J['hand%d' % i]
        S.ball('body', 'arm%d' % i, a * .75 + e * .25, (.052, .105, .076), k=.05, turn=frame(e - a, (1, 0, 0)))
        S.rod('body', 'arm%d' % i, a, e, .062, .041, k=.05); S.rod('body', 'fore%d' % i, e, e * .5 + w * .5, .044, .041, k=.03); S.rod('body', 'fore%d' % i, e * .5 + w * .5, w, .041, .027, k=.03)
        S.ball('body', 'hand%d' % i, w + v3(0, -.008, -.018), (.028, .022, .040), k=.02)
        for j in range(3):
            x = (j - 1) * .030; base = w + v3(x * .7, -.012, -.046); mid = base + v3(x * .8, -.012, -.068); tip = mid + v3(x * .2, -.046, -.028)
            S.path('body', 'hand%d' % i, [base, mid, tip], [.0160, .0142, .0118], k=.006)
            S.path('claw', 'hand%d' % i, [tip + v3(0, .004, .002), tip + v3(0, -.030, -.022), tip + v3(0, -.070, -.014)], [.0120, .0092, .0010], k=.002)

    def _leg(self, i, s):
        S = self.shapes; J = self.joint; t, k, f, g = J['thigh%d' % i], J['shin%d' % i], J['foot%d' % i], J['toes%d' % i]; X = (1, 0, 0)
        S.rod('body', 'thigh%d' % i, t + v3(-s * .012, .010, .010), k + v3(0, .03, .015), .190, .100, k=.09, flat=X, by=1.48)
        S.ball('body', 'thigh%d' % i, t * .55 + k * .45 + v3(s * .018, 0, .050), (.064, .190, .100), k=.06, turn=frame(k - t, X))
        S.ball('body', 'shin%d' % i, k + v3(0, 0, -.004), (.050, .062, .056), k=.04)
        S.rod('body', 'shin%d' % i, k, f, .073, .042, k=.05); S.ball('body', 'shin%d' % i, k * .70 + f * .30 + v3(0, -.010, .044), (.062, .150, .074), k=.05, turn=frame(f - k, X))
        S.rod('body', 'shin%d' % i, k * .35 + f * .65 + v3(0, 0, .040), f + v3(0, .015, .030), .016, .018, k=.02)                          # tendon
        S.ball('body', 'foot%d' % i, f, (.037, .042, .044), k=.03); S.rod('body', 'foot%d' % i, f, g, .042, .041, k=.03)
        for j in range(3):
            turn = (j - 1) * .42; way = v3(math.sin(turn) * 1.0, 0, -math.cos(turn)); long = (.150, .185, .150)[j]; at = lambda d, y: g + way * d + v3(0, y - g[1], 0)
            S.path('body', 'toes%d' % i, [at(0, .040), at(long * .5, .036), at(long, .026)], [.036, .029, .0225], k=.018)
            S.ball('body', 'toes%d' % i, at(long * .55, .030), .0300, k=.012)
            S.path('claw', 'toes%d' % i, [at(long - .004, .032), at(long + .045, .030), at(long + .085, .007)], [.0150, .0105, .0014], k=.002)
        inner = g + v3(-s * .036, .034, -.012); up = inner + v3(-s * .010, .042, -.048)                                                 # the big claw, held up
        S.path('body', 'toes%d' % i, [inner, up], [.026, .0235], k=.015)
        S.path('claw', 'toes%d' % i, [up, up + v3(0, .062, -.040), up + v3(0, .078, -.112), up + v3(0, .022, -.172)], [.0225, .0205, .0140, .0012], k=.002)

    CREST_AT = (1.690, -.835)

    def _crest(self, P):
        """A tall fan of skin on the head, held up by spines."""
        y = P[:, 1] - self.CREST_AT[0]; z = P[:, 2] - self.CREST_AT[1]; far = np.sqrt(y * y + z * z); a = np.degrees(np.arctan2(y, -z))       # 0 is forward, 90 is up, 180 is back
        first, last, spines = 74.0, 172.0, 7; t = np.clip((a - first) / (last - first), 0, 1) * (spines - 1); rib = np.abs(t - np.round(t)) * 2      # 0 on a spine, 1 between two
        reach = np.interp(t, range(7), [.130, .195, .240, .262, .262, .238, .185]) * (1 - .17 * rib ** 1.4)
        thick = .0028 + .0062 * np.clip(1 - rib * 2.6, 0, 1) * np.clip(1.25 - far / reach, .15, 1) + .012 * np.clip(1 - far / .11, 0, 1)
        edge = np.maximum(first - a, a - last) * np.pi / 180 * np.maximum(far, .02)
        return np.maximum(np.maximum(np.abs(P[:, 0]) - thick, far - reach), edge), rib, far / reach

    def layers(self, P, raw, fine):
        x, y, z = P.T; out = np.full((len(P), 6), 9.0, F); body = raw[:, 0].copy(); jaw = raw[:, 1]
        # A gap between the jaws, from the lips to the cheeks
        near = (np.abs(body) < .03) | (np.abs(jaw) < .03); skin = body.copy()
        c = np.nonzero((z > -.62) & (z < 2.0) & (np.abs(body) < .06) & (y > 1.1) & (np.abs(x) < .06))[0]
        if len(c):                                   # low bumps along the back
            q = P[c]; bump = np.maximum(0, 1 - np.abs(((q[:, 2] * 15.0) % 1) - .5) * 3.2) * np.maximum(0, 1 - np.abs(q[:, 0]) / .017) * (q[:, 1] > 1.18); skin[c] -= .020 * bump * np.interp(q[:, 2], [-.6, 0, 1.2, 2.0], [1, 1, .55, .15])
        # The throat joins the jaw at the back only
        k = .045; h = np.clip(k - np.abs(skin - jaw), 0, None) / k; joined = np.minimum(skin, jaw) - h * h * k * .25; back = ramp(z, -.885, -.815); skin = np.minimum(skin, jaw) * (1 - back) + joined * back
        if fine:
            c = np.nonzero(near)[0]; q = P[c]; belly = self._belly(q); big, _ = cells(q * np.array([1, 1, .8], F), 78, 3); small, _ = cells(q, 170, 4)
            skin[c] -= (.0015 * ramp(big, .02, .30) * (1 - belly) + .0007 * ramp(small, .02, .30) * belly - .0008) + .0016 * noise(q, 26, 3, 5)
            wide = np.sin(q[:, 2] * 210 + 6 * noise(q, 9, 2, 6)) * belly; skin[c] -= .0009 * wide
        out[:, SKIN] = np.maximum(skin, .001 - y); out[:, EYE] = raw[:, 2]; out[:, TEETH] = raw[:, 3]
        out[:, CLAW] = np.maximum(raw[:, 4], .001 - y) - (.0006 * noise(P, (90, 90, 90), 2, 7) if fine else 0); out[:, MOUTH] = raw[:, 6]
        crest, rib, t = self._crest(P); out[:, CREST] = crest - (.0008 * noise(P, 120, 3, 8) if fine else 0)
        return out

    def _belly(self, q):
        """1 underneath, 0 on the back and sides."""
        x, y, z = q.T; line = np.interp(z, [-1.25, -.90, -.80, -.70, -.58, -.42, -.10, .30, .60, 1.2, 2.1], [1.532, 1.588, 1.580, 1.440, 1.250, 1.080, 1.010, 1.000, 1.075, 1.125, 1.180])
        return ramp(line - y + .018 * noise(q, 16, 3, 9), -.030, .030) * np.interp(y, [.70, .86], [0, 1])

    def _spots(self, q):
        """Glowing dots along the side: distance divided by their size."""
        x, y, z = q.T; best = np.full(len(q), 9.0, F)
        for i, p in enumerate(np.linspace(-.66, 1.75, 23)):
            high = np.interp(p, [-.66, -.45, 0, .45, .9, 1.75], [1.455, 1.275, 1.235, 1.200, 1.180, 1.185]) + .014 * math.sin(i * 2.4); size = np.interp(p, [-.66, 0, .5, 1.75], [.0100, .0165, .0145, .0050]) * (1 + .25 * math.sin(i * 1.7))
            best = np.minimum(best, np.sqrt((y - high) ** 2 + (z - p) ** 2) / size)
        return np.where(np.abs(x) > .012, best, 9)

    def paint(self, P, N, raw, D, which, shade):
        n = len(P); x, y, z = P.T; color = np.zeros((n, 3), F); rough = np.full(n, .6, F); metal = np.zeros(n, F); glow = np.zeros((n, 3), F); on = lambda m: np.nonzero(which == m)[0]
        i = on(SKIN); p = P[i]; px, py, pz = p.T; soft = noise(p, 8, 4, 21); mid = noise(p, 38, 3, 22); belly = self._belly(p); edge, tone = cells(p * np.array([1, 1, .8], F), 78, 3)
        c = mix(rgb('0f6e78')[None], rgb('2ba99b')[None], np.clip(.42 + soft * 1.1 + mid * .4, 0, 1)); c = mix(c, rgb('3a4f8f')[None], ramp(soft, .12, .42) * .45); c = c * (.80 + .40 * tone)[:, None]
        c = mix(c, rgb('083c48')[None], ramp(N[i, 1], .45, .95) * .62)                                           # darker along the top
        band = np.sin(pz * 17 + 2.2 * noise(p, 5, 2, 23) + (py - 1.1) * 5); c = mix(c, rgb('06333f')[None], ramp(band, .35, .75) * .72 * (py > .72) * (1 - belly) * ramp(np.abs(px) + py * .1, .10, .16))
        line = np.interp(pz, [-1.25, -.90, -.80, -.70, -.58, -.42, -.10, .30, .60, 1.2, 2.1], [1.532, 1.588, 1.580, 1.440, 1.250, 1.080, 1.010, 1.000, 1.075, 1.125, 1.180])
        d = (py - line - .052 + .022 * noise(p, 13, 3, 24)) / np.interp(pz, [-1.2, -.8, -.5, .3, 1.3, 2.0], [.012, .034, .046, .034, .016, .006]); stripe = ramp(np.abs(d), 1.15, .75) * (py > .80) * ramp(pz, -1.05, -.90)
        c = mix(c, mix(rgb('e2603a')[None], rgb('f08a52')[None], np.clip(.5 + mid, 0, 1)), stripe * .94)
        throat = belly * ramp(pz, -.30, -.52) * (pz > -.86); cream = mix(rgb('dcc9a0')[None], rgb('e8875e')[None], throat * .8) * (1 + .18 * mid)[:, None]; c = mix(c, cream, belly)
        leg = ramp(py, .80, .45); c = mix(c, mix(rgb('0f5561')[None], rgb('2d8f8c')[None], np.clip(.5 + soft + mid * .5, 0, 1)), leg * .75); c = mix(c, rgb('e2703f')[None], leg * ramp(np.sin(py * 62 + 3 * noise(p, 12, 2, 25)), .55, .85) * .75)
        c = c * (1 - .38 * (1 - ramp(edge, .0, .16)))[:, None]
        inside = (D[i, MOUTH] < .040) & (pz < -.86) & (py < 1.642 - .06 * np.clip((-pz - .84) / .35, 0, 1)) & (py > 1.60 - .062 * np.clip((-pz - .84) / .35, 0, 1)) & (np.abs(px) < .046); c = np.where(inside[:, None], rgb('7a2a30')[None] * (1 + .3 * mid)[:, None], c)
        for e in self.eyes:
            c = mix(c, rgb('08262e')[None], ramp(np.linalg.norm(p - e.astype(F), axis=1), .040, .025) * .8)
        face = (pz < -.90) & (py > 1.66); c = mix(c, rgb('e2603a')[None], face * ramp(np.abs(py - 1.690 + (pz + 1.0) * -.10 + .01 * mid), .013, .006) * (pz > -1.21) * (pz < -.965) * .85)
        spot = self._spots(p); c = mix(c, rgb('0a4854')[None], ramp(spot, 1.9, 1.3) * .7); lit = ramp(spot, 1.05, .70); c = mix(c, rgb('5ff2f0')[None], lit); glow[i] = rgb('35e6e8')[None] * lit[:, None] * .85
        color[i] = c; rough[i] = np.where(inside, .25, np.clip(.50 + .15 * mid + .22 * belly, .3, .9)); metal[i] = .10 * (1 - belly)
        i = on(EYE); p = P[i]; e = np.stack(self.eyes)[(p[:, 0] > 0).astype(int)]; w = (p - e) / np.linalg.norm(p - e, axis=1, keepdims=True); s = np.sign(p[:, 0]); look = np.stack([s * .93, np.full(len(i), .02), np.full(len(i), -.36)], 1); r = np.arccos(np.clip((w * look).sum(1), -1, 1)); side = w[:, 2] * .93 + w[:, 0] * s * .36
        c = mix(rgb('ff9a1f')[None], rgb('c8400c')[None], ramp(r, .35, .95)); c = c * (1 + .35 * noise(p, 500, 2, 26))[:, None]; c = mix(c, rgb('120603')[None], ramp(np.sqrt((side / .13) ** 2 + (w[:, 1] / .52) ** 2), 1.08, .92)); c = mix(c, rgb('1c0d08')[None], ramp(r, 1.0, 1.15)); color[i] = c; rough[i] = .08; glow[i] = c * .18
        i = on(TEETH); color[i] = mix(rgb('e9dfc4')[None], rgb('b59a68')[None], np.clip(.35 + noise(P[i], 90, 2, 27), 0, 1)); rough[i] = .3
        i = on(CLAW); color[i] = mix(rgb('1c1a1c')[None], rgb('5b5148')[None], np.clip(noise(P[i], (160, 40, 160), 2, 28) + .15, 0, 1)); rough[i] = .32
        i = on(CREST); _, rib, t = self._crest(P[i]); vein = noise(P[i], (60, 60, 60), 3, 29); c = mix(rgb('f0693c')[None], rgb('c23326')[None], np.clip(t * .9 + vein * .5, 0, 1)); c = mix(c, rgb('ffb060')[None], ramp(rib, .22, .05) * .65); c = mix(c, rgb('134c58')[None], ramp(t, .42, .24)); c = mix(c, rgb('5a1420')[None], ramp(t, .90, .99) * .7); color[i] = c; rough[i] = .55; glow[i] = c * .05
        i = on(MOUTH); color[i] = rgb('b4485a')[None] * (1 + .25 * noise(P[i], 80, 2, 30))[:, None]; rough[i] = .25
        return np.clip(color, 0, 1), rough, metal, glow

    def fix_weights(self, P, W):
        b = {n: i for i, (n, _, _) in enumerate(self.bones)}; x, y, z = P.T
        # The jaw takes what is below the gap; the rest of the head follows the skull. The crest belongs to the skull.
        gap = 1.630 - .035 * np.clip((-z - .84) / .35, 0, 1); front = ramp(z, -.835, -.880); low = front * (y < gap); high = front * (y >= gap)
        W = W * (1 - low - high)[:, None]; W[:, b['jaw']] += low; W[:, b['head']] += high
        crest = self._crest(P.astype(F))[0] < .004; crest &= y > 1.72; W[crest] = 0; W[crest, b['head']] = 1
        for i, s in enumerate((-1, 1)):
            other = x * s < -.004
            for n in ('arm', 'fore', 'hand', 'thigh', 'shin', 'foot', 'toes'):
                W[other, b['%s%d' % (n, i)]] = 0
            toes = ramp(y, .085, .055) * (y < .2); W *= (1 - np.where(other, 0, toes))[:, None]; W[:, b['toes%d' % i]] += np.where(other, 0, toes)
        W[W.sum(1) < 1e-6, b['body']] = 1
        return W


if __name__ == '__main__':
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../art/models'); os.makedirs(out, exist_ok=True)
    Raptor().build(out)
