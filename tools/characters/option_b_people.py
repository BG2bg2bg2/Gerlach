"""The starfarers: a man and a woman in worn space suits, patched up with hide. Original designs, made in code.
usage: people.py [man|woman]"""
import math, os, sys
import numpy as np
from sculpt import Model, Shapes, noise, cells, ramp, rgb, mix, v3, unit, frame, F

RAW = ['head', 'hand', 'body', 'hair', 'eye', 'hard', 'teal', 'leather', 'hide', 'glow', 'sole', 'web', 'liner']
MATERIALS = ['skin', 'hair', 'eye', 'suit', 'hard', 'teal', 'leather', 'hide', 'glow', 'glove', 'sole', 'web']
SKIN, HAIR, EYE, SUIT, HARD, TEAL, LEATHER, HIDE, GLOW, GLOVE, SOLE, WEB = range(12)

MAN = dict(name='man', tall=1.0, shoulder=0.192, hip=0.094, chest=(0.160, 0.165, 0.116), waist=(0.140, 0.130, 0.098), pelvis=(0.152, 0.112, 0.104),
           bust=0, arm=1.0, leg=1.0, neck=0.054, head=1.04, jaw=1.0, hand=1.0, skin='c98f6d', hair_color='33241b', iris='5b3a20', pad='metal')
WOMAN = dict(name='woman', tall=0.945, shoulder=0.166, hip=0.093, chest=(0.134, 0.155, 0.100), waist=(0.112, 0.125, 0.084), pelvis=(0.156, 0.115, 0.104),
             bust=1, arm=0.83, leg=0.92, neck=0.047, head=1.0, jaw=0.88, hand=0.88, skin='d9a07e', hair_color='3a251a', iris='4f3a1e', pad='teal')


class Person(Model):
    triangles = 20000
    step = 0.0032
    detail_times = 2.1

    def __init__(self, look):
        self.look = look; self.name = look['name']; h = look['tall']; self.h = h
        self.box = ((-0.60, -0.004, -0.27), (0.60, 1.90 * h, 0.24))
        sx = look['shoulder']; hx = look['hip']; lean = math.radians(25)
        self.joint = J = {'hips': v3(0, .985 * h, 0), 'spine': v3(0, 1.11 * h, 0), 'chest': v3(0, 1.265 * h, .005), 'neck': v3(0, 1.505 * h, .022), 'head': v3(0, 1.600 * h, .014)}
        self.bones = [('hips', -1), ('spine', 0), ('chest', 1), ('neck', 2), ('head', 3)]
        down = v3(math.sin(lean), -math.cos(lean), .02); fore = unit(v3(math.sin(lean) * .92, -math.cos(lean), -.13))
        for s, n in ((-1, 'l'), (1, 'r')):
            m = v3(s, 1, 1); b = len(self.bones)
            J['arm_' + n] = v3(s * sx, 1.442 * h, .016)
            J['fore_' + n] = J['arm_' + n] + unit(down) * m * .288 * h
            J['hand_' + n] = J['fore_' + n] + fore * m * .258 * h
            J['thigh_' + n] = v3(s * hx, .945 * h, 0)
            J['shin_' + n] = v3(s * (hx + .010), .512 * h, -.012)
            J['foot_' + n] = v3(s * (hx + .014), .088, .020)
            self.bones += [('arm_' + n, 2), ('fore_' + n, b), ('hand_' + n, b + 1), ('thigh_' + n, 0), ('shin_' + n, b + 3), ('foot_' + n, b + 4)]
        self.bones = [(n, p, tuple(J[n])) for n, p in self.bones]
        self.shapes = Shapes(RAW, self.bones)
        self._head(); self._trunk()
        for s, n in ((-1, 'l'), (1, 'r')):
            self._arm(s, n); self._leg(s, n)
        self._gear(); self.table = self.shapes.table()
        top = 1.53 * h
        self.detail_from = lambda c: c[:, 1] > top

    # --- Body ---
    def _head(self):
        S = self.shapes; L = self.look; hs = L['head']; jaw = L['jaw']; woman = L['bust']; o = v3(0, 1.700 * self.h, 0)
        at = lambda x, y, z: o + v3(x, y - 1.700, z) * hs
        z = lambda *r: tuple(np.array(r) * hs)
        b = lambda *a, **k: S.ball('head', 'head', *a, **k); r = lambda *a, **k: S.rod('head', 'head', *a, **k)
        r(v3(0, 1.43 * self.h, .035), at(0, 1.635, .018), L['neck'] * 1.04, L['neck'] * .94, k=.02)
        S.rows[-1][4] = S.bones['neck']
        b(at(0, 1.718, .016), z(.0765, .096, .099), k=.03)             # skull
        b(at(0, 1.735, -.030), z(.066, .062, .056), k=.03)              # forehead
        b(at(0, 1.650, -.034), z(.0615 * jaw, .061, .056), k=.03)        # face
        for s in (-1, 1):
            r(at(s * .0585 * jaw, 1.648, .004), at(s * .0225 * jaw, 1.5905, -.066), .0165 * hs, .0150 * hs, k=.024)   # jaw line
            b(at(s * .043 * (.5 + .5 * jaw), 1.668, -.058), z(.0265, .0210, .0225), k=.030)                      # cheek bone
        b(at(0, 1.5905, -.0765), z(.0205 * jaw, .0155, .0165), k=.022)       # chin
        S.path('head', 'head', [at(-.052, 1.7090, -.0600), at(-.030, 1.7140, -.0785), at(0, 1.7090, -.0830), at(.030, 1.7140, -.0785), at(.052, 1.7090, -.0600)], [q * hs * (1 if not woman else .82) for q in (.0095, .0118, .0085, .0118, .0095)], k=.014)       # brow
        for s in (-1, 1):
            b(at(s * .0315, 1.6925, -.0965), z(.0200, .0120, .0165), k=.012, cut=True)                        # eye socket
        r(at(0, 1.7040, -.0880), at(0, 1.6630, -.1080), .0062 * hs, .0082 * hs * (.90 if woman else 1), k=.014)    # nose
        b(at(0, 1.6580, -.1062), z(.0088, .0080, .0098) if not woman else z(.0078, .0072, .0090), k=.008)
        for s in (-1, 1):
            b(at(s * (.0108 if not woman else .0095), 1.6545, -.0975), z(.0058, .0056, .0092), k=.007)
            b(at(s * .0062, 1.6485, -.1010), z(.0034, .0030, .0050), k=.003, cut=True)
        b(at(0, 1.6275, -.0745), z(.0270, .0200, .0165), k=.022)       # around the mouth
        full = 1.10 if woman else 1.0; self.mouth = at(0, 1.6262, -.095); wide = .0235 if not woman else .0215
        S.path('head', 'head', [at(-wide, 1.6252, -.0805), at(-.008, 1.6300, -.0902), at(0, 1.6290, -.0910), at(.008, 1.6300, -.0902), at(wide, 1.6252, -.0805)], [.0026, .0058 * full, .0053 * full, .0058 * full, .0026], k=.005)
        S.path('head', 'head', [at(-wide * .9, 1.6240, -.0800), at(0, 1.6200, -.0888), at(wide * .9, 1.6240, -.0800)], [.0028, .0072 * full, .0028], k=.005)
        S.path('head', 'head', [at(-wide, 1.6252, -.0846), at(0, 1.6250, -.0966), at(wide, 1.6252, -.0846)], [.0012, .0016, .0012], k=.002, cut=True)
        self.eyes = []
        for s in (-1, 1):
            e = at(s * .0315, 1.6915, -.0708); self.eyes.append(e); R = (.0142 if not woman else .0150) * hs
            S.ball('eye', 'head', e, R, k=.001)
            lid = lambda x, y: e + unit(v3(x, y, -math.sqrt(max(1 - x * x - y * y, .05)))) * R * 1.02
            S.path('head', 'head', [lid(-.93, .00), lid(-.55, .36), lid(0, .46), lid(.55, .36), lid(.93, .00)], [.0024, .0036, .0040, .0036, .0024], k=.0045)
            S.path('head', 'head', [lid(-.93, .02), lid(-.5, -.44), lid(0, -.58), lid(.5, -.44), lid(.93, .02)], [.0020, .0021, .0022, .0021, .0020], k=.0045)
            t = np.array([[math.cos(.35 * s), 0, math.sin(.35 * s)], [0, 1, 0], [-math.sin(.35 * s), 0, math.cos(.35 * s)]]).T
            b(at(s * .0775, 1.6870, .012), z(.0085, .0310, .0185), k=.010, turn=t)                               # ear
            b(at(s * .0850, 1.6900, .006), z(.0050, .0200, .0105), k=.006, turn=t, cut=True)
            S.path('head', 'head', [at(s * .078, 1.690, -.006), at(s * .084, 1.713, .000), at(s * .087, 1.717, .014), at(s * .087, 1.700, .028), at(s * .083, 1.676, .020), at(s * .078, 1.660, .004)], [q * hs for q in (.0030, .0036, .0038, .0038, .0034, .0052)], k=.004)
            r(at(s * .060, 1.648, .030), v3(s * .016, 1.500 * self.h, -.030), .0125 * hs, .0100 * hs, k=.022)
            S.rows[-1][4] = S.bones['neck']
        self.head_at = at
        rng = np.random.default_rng(4)
        if not woman:
            S.ball('hair', 'head', at(0, 1.727, .020), z(.0845, .1010, .1060), k=.01)
            S.ball('hair', 'head', at(0, 1.795, -.030), z(.0600, .0320, .0640), k=.03)
            for i in range(150):       # messy locks, swept forward and to one side
                a = rng.uniform(-1.2, 1.2); f = rng.uniform(-.8, .85); way = unit(v3(math.sin(a) * .9, 1.0, -f)); foot = at(0, 1.722, .018) + way * z(.077, .094, .099)
                flow = unit(way * .42 + v3(.30 + rng.uniform(-.35, .35), .10, -.85 + rng.uniform(-.2, .2))); long = rng.uniform(.026, .044) * hs
                S.path('hair', 'head', [foot, foot + flow * long * .55 + way * .004, foot + flow * long + way * rng.uniform(-.004, .005)], [.0125 * hs, .0100 * hs, .0032], k=.007)
        else:
            S.ball('hair', 'head', at(0, 1.725, .020), z(.0880, .1040, .1090), k=.02)
            S.ball('hair', 'head', at(0, 1.756, -.026), z(.0800, .0730, .0740), k=.02)
            for s in (-1, 1):
                S.path('hair', 'head', [at(s * .060, 1.750, -.022), at(s * .083, 1.690, -.024), at(s * .084, 1.630, -.028), at(s * .073, 1.588, -.036)], [.024 * hs, .021 * hs, .021 * hs, .016 * hs], k=.03)
                S.path('hair', 'head', [at(s * .070, 1.750, .040), at(s * .084, 1.680, .045), at(s * .080, 1.600, .040)], [.030 * hs, .030 * hs, .024 * hs], k=.04)
            S.path('hair', 'head', [at(0, 1.760, .085), at(0, 1.690, .100), at(0, 1.605, .085)], [.050 * hs, .044 * hs, .034 * hs], k=.05)
            # A parting on one side with a heavy front lock
            S.path('hair', 'head', [at(.028, 1.822, -.030), at(-.020, 1.800, -.072), at(-.058, 1.752, -.066), at(-.078, 1.695, -.044)], [.014 * hs, .019 * hs, .020 * hs, .018 * hs], k=.02)
            S.path('hair', 'head', [at(.030, 1.822, -.030), at(.058, 1.790, -.050), at(.076, 1.735, -.042)], [.012 * hs, .016 * hs, .017 * hs], k=.02)

    def _trunk(self):
        S = self.shapes; L = self.look; h = self.h; J = self.joint; w = L['chest'][0] / .160
        b = lambda *a, **k: S.ball('body', *a, **k)
        b('hips', v3(0, .975 * h, .004), L['pelvis'], k=.05)
        b('spine', v3(0, 1.115 * h, .000), L['waist'], k=.06)
        b('chest', v3(0, 1.300 * h, .010), L['chest'], k=.07)
        S.rod('body', 'spine', v3(0, 1.02 * h, .004), v3(0, 1.22 * h, .006), L['waist'][0] * .93, L['waist'][0] * .96, k=.06, flat=(0, 0, 1), by=1.42)
        for s in (-1, 1):
            if L['bust']:
                b('chest', v3(s * .061, 1.325 * h, -.066), (.066, .068, .056), k=.050)
            else:
                b('chest', v3(s * .074, 1.355 * h, -.066), (.080, .062, .046), k=.045)
            b('chest', v3(s * .088 * w, 1.335 * h, .058), (.082 * w, .125, .056), k=.05)
            S.rod('body', 'chest', v3(s * L['shoulder'] * .80, 1.462 * h, .020), v3(s * .030, 1.520 * h, .030), .040 * w, .034, k=.045)
            b('hips', v3(s * .072, .925 * h, .062), (.084, .092, .070 + .008 * L['bust']), k=.045)
        S.rod('body', 'chest', v3(-.13 * w, 1.425 * h, .012), v3(.13 * w, 1.425 * h, .012), .052 * w, k=.05)

    def _arm(self, s, n):
        S = self.shapes; J = self.joint; g = self.look['arm']; a, e, w = J['arm_' + n], J['fore_' + n], J['hand_' + n]
        S.ball('body', 'arm_' + n, a + v3(s * .004, -.012, 0), np.array([.060, .070, .060]) * (.35 + .65 * g), k=.045)
        S.rod('body', 'arm_' + n, a, e, .050 * g, .040 * g, k=.04)
        S.ball('body', 'arm_' + n, a * .52 + e * .48 + v3(0, 0, -.012), np.array([.044, .085, .042]) * g, k=.03, turn=frame(e - a, (1, 0, 0)))
        mid = e * .72 + w * .28
        S.rod('body', 'fore_' + n, e, mid, .041 * g, .044 * g, k=.03)
        S.rod('body', 'fore_' + n, mid, w, .044 * g, .029 * g, k=.03)
        # A half closed hand, so that it can hold things. Its grip runs from front to back.
        q = self.look['hand']; d = unit(w - e); inward = unit(v3(-s, 0, 0) - d * np.dot(v3(-s, 0, 0), d)); front = unit(np.cross(inward, d)); front = front if front[2] < 0 else -front
        at = lambda along, inn, fwd: w + (d * along + inward * inn + front * fwd) * q
        S.rod('hand', 'hand_' + n, at(-.03, 0, 0), at(.02, 0, .002), .0255 * q, .0265 * q, k=.02, flat=inward, by=1.35)
        S.rod('hand', 'hand_' + n, at(.022, .000, .012), at(.078, .000, .024), .0205 * q, .0195 * q, k=.02, flat=inward, by=1.55)
        S.rod('hand', 'hand_' + n, at(.022, .000, -.014), at(.074, .000, -.020), .0195 * q, .0180 * q, k=.02, flat=inward, by=1.55)
        for i, f in enumerate((.0325, .0110, -.0100, -.0300)):
            long = (1.0, 1.08, 1.02, .82)[i]; base = .080 - (.004 if i == 3 else 0)
            S.path('hand', 'hand_' + n, [at(base, -.002, f), at(base + .034 * long, .013, f * 1.02), at(base + .040 * long, .036 * long, f), at(base + .020 * long, .049 * long, f * .96)],
                   np.array([.0094, .0088, .0082, .0068]) * q * (1, 1, .98, .88)[i], k=.0015)
        S.path('hand', 'hand_' + n, [at(.010, .006, .022), at(.036, .022, .052), at(.064, .042, .060), at(.086, .054, .050)], np.array([.0175, .0138, .0118, .0094]) * q, k=.008)
        self.__dict__.setdefault('grip', {})[n] = at(.092, .026, 0)

    def _leg(self, s, n):
        S = self.shapes; J = self.joint; g = self.look['leg']; h = self.h; t, k, f = J['thigh_' + n], J['shin_' + n], J['foot_' + n]
        S.rod('body', 'thigh_' + n, t + v3(0, -.02, 0), k, .086 * g + .004 * self.look['bust'], .055 * g, k=.05)
        S.ball('body', 'thigh_' + n, t * .60 + k * .40 + v3(s * .006, 0, -.016), np.array([.066, .165, .062]) * g, k=.04)
        S.ball('body', 'thigh_' + n, t * .55 + k * .45 + v3(0, 0, .022), np.array([.058, .150, .052]) * g, k=.04)
        S.ball('body', 'shin_' + n, k + v3(0, 0, -.014), np.array([.047, .056, .044]) * g, k=.03)
        S.rod('body', 'shin_' + n, k, f + v3(0, .03, 0), .051 * g, .037 * g, k=.04)
        S.ball('body', 'shin_' + n, k * .72 + f * .28 + v3(0, 0, .026), np.array([.047, .100, .043]) * g, k=.035)
        # Boots
        b = .93 if self.look['bust'] else 1.0; x = f[0]; at = lambda dx, y, z: v3(x + s * dx, y, z * b)
        self.__dict__.setdefault('boot_top', {})[n] = top = .285 * h
        S.rod('leather', 'shin_' + n, k + (f - k) * ((k[1] - top) / (k[1] - f[1])), f + v3(0, .015, .002), .0600 * b, .0480 * b, k=.03)
        S.rod('leather', 'foot_' + n, at(0, .060, .038), at(0, .054, .050), .041 * b, .039 * b, k=.03)
        S.rod('leather', 'foot_' + n, at(0, .094, -.008), at(.004, .052, -.100), .042 * b, .034 * b, k=.035)
        S.rod('leather', 'foot_' + n, at(.002, .037, .030), at(.006, .036, -.120), .037 * b, .041 * b, k=.03)
        S.ball('leather', 'foot_' + n, at(.006, .042, -.132), np.array([.043, .034, .052]) * b, k=.025)
        for r in (.012, -.004):
            S.ring('leather', 'shin_' + n, k + (f - k) * ((k[1] - top + r) / (k[1] - f[1])), .0605 * b, .0605 * b, .0085, k=.008)
        S.box('hard', 'shin_' + n, v3(x + s * .010, top - .004, -.066 * b - .013), (.019, .012, .004), k=.002)
        S.rod('sole', 'foot_' + n, at(.001, .016, .044), at(.001, .016, -.010), .045 * b, .039 * b, k=.03)
        S.rod('sole', 'foot_' + n, at(.001, .016, -.010), at(.007, .016, -.126), .039 * b, .048 * b, k=.03)

    # --- What they wear ---
    def _gear(self):
        S = self.shapes; J = self.joint; L = self.look; h = self.h; woman = L['bust']
        front = lambda x, y: S_snap(x, y)
        def S_snap(x, y): return self.snap('body', (x, y, -.26), (0, 0, 1), .014)
        # Collar ring
        c = v3(0, 1.512 * h, .016); q = L['neck'] / .054
        for y, r, t in ((-.010, .090, .0135), (.010, .086, .0125), (.028, .081, .0095)):
            S.ring('hard', 'chest', c + v3(0, y, 0), (r * q + .004), (r * q + .008), t, k=.005, tilt=-.16)
        S.rod('liner', 'neck', v3(0, 1.480 * h, .022), v3(0, 1.556 * h, .020), L['neck'] + .016, L['neck'] + .0085, k=.004)
        # Two valves, two plates and a clip on the chest
        for s in (-1, 1):
            p = front(s * .072, 1.190 * h); S.ball('hard', 'chest', p, (.0225, .0225, .010), k=.003); S.ball('teal', 'chest', p - v3(0, 0, .005), (.0140, .0140, .0085), k=.002)
            if not woman:
                p = front(s * .078, 1.392 * h); S.box('hard', 'chest', p, (.034, .026, .007), .005); S.box('teal', 'chest', p - v3(0, 0, .0045), (.025, .017, .006), .004)
        if woman:
            p = front(.062, 1.420 * h); S.ball('teal', 'chest', p, (.018, .018, .007), k=.002)
        p = front(0, 1.445 * h); S.box('hard', 'chest', p, (.017, .010, .007), .003)
        # Belt with a buckle and pouches
        p = front(0, 1.055 * h); S.box('hard', 'hips', p - v3(0, 0, .004), (.028, .021, .007), .004)
        for a in (-1.0, 1.0, -2.2, 2.2):
            out = v3(math.sin(a), 0, -math.cos(a)); p = self.snap('body', v3(0, 1.036 * h, 0) + out * .32, -out, .012)
            S.box('leather', 'hips', p + out * .010, (.030, .034, .016), .009, turn=frame((0, -1, 0), (math.cos(a), 0, math.sin(a))))
        # A tool holster on the right leg
        p = v3(J['thigh_r'][0] + .118 * L['leg'] - .010, .775 * h, .000); S.box('leather', 'thigh_r', p, (.017, .078, .036), .012); S.rod('hard', 'thigh_r', p + v3(.002, .085, .006), p + v3(.002, .128, .010), .0135, .0120, k=.004)
        # Cuffs, and a small computer on the left arm
        for s, n in ((-1, 'l'), (1, 'r')):
            e, w = J['fore_' + n], J['hand_' + n]; g = L['arm']; at = lambda t: e + (w - e) * t; b = 'fore_' + n
            S.rod('hard', b, at(.70), at(.955), .0465 * g + .003, .0385 * g + .003, k=.004)
            for t in (.70, .955):
                S.rod('hard', b, at(t - .012), at(t + .012), (.0465 if t < .8 else .0385) * g + .0065, k=.004)
            if n == 'l':
                d = unit(w - e); out = unit(v3(s, 0, -.55) - d * np.dot(v3(s, 0, -.55), d)); turn = frame(d, np.cross(out, d)); p = at(.825) + out * (.0420 * g + .006)
                S.box('hard', b, p, (.027, .036, .011), .005, turn=turn); S.box('glow', b, p + out * .0055, (.020, .027, .0085), .003, turn=turn)
            a = J['arm_' + n]; pad = a + v3(s * .012, .004, .002)
            layer = 'teal' if L['pad'] == 'teal' else ('hard' if n == 'r' else 'hide')
            z = .86 if woman else 1.0
            S.ball(layer, 'arm_' + n, pad, np.array([.078, .072, .080]) * z, k=.004)
            S.box(layer, 'arm_' + n, pad + v3(-s * .012, -.105 * z, 0), (.2, .085 * z, .2), k=.008, cut=True)
            S.box(layer, 'arm_' + n, pad + v3(-s * .122 * z, .02, 0), (.070 * z, .2, .2), k=.008, cut=True)
        # A strip of hide tied around the left thigh and over one shoulder
        t, k = J['thigh_l'], J['shin_l']; p = t * .60 + k * .40
        S.rod('hide', 'thigh_l', p + v3(0, .040, -.004), p + v3(0, -.040, -.006), .090 * L['leg'], .083 * L['leg'], k=.01)

    # --- Materials ---
    def layers(self, P, raw, fine):
        L = self.look; h = self.h; J = self.joint; x, y, z = P.T; ax = np.abs(x); R = {n: raw[:, i] for i, n in enumerate(RAW)}
        out = np.full((len(P), 12), 9.0, F); body = R['body']; close = (body < .06) & (body > -.03)
        out[:, SKIN] = np.minimum(R['head'], R['hand'])
        # Hair: only above the hair line, in strands
        at = self.head_at; o = at(0, 1.7, 0); hs = L['head']; hy = (y - o[1]) / hs + 1.7; hz = z / hs; hx = ax / hs
        hair = R['hair']
        if L['bust']:
            face = np.sqrt((x / hs / .0615) ** 2 + ((hy - 1.652) / .100) ** 2 + ((hz + .098) / .066) ** 2)
            hair = np.maximum(hair, (1 - face) * .062 * hs)
            hair = np.maximum(hair, (1.578 + .006 * noise(P, 60, 2, 5) - hy) * hs)
            strand = noise(P * np.array([1, 1, 1], F), (150, 9, 150), 3, 11)
        else:
            line = np.interp(hz, [-.12, -.078, -.055, -.030, -.012, .012, .035, .065, .10], [1.790, 1.776, 1.768, 1.752, 1.700, 1.712, 1.668, 1.625, 1.610]) + .0085 * noise(P, 110, 3, 5)
            line = line - .012 * ramp(hx, .02, .055) * (hz < -.05)
            side = ramp(hy, 1.80, 1.72) * .0055
            hair = np.maximum(hair + side * hs, (line - hy) * .8 * hs)
            strand = noise(P, (120, 26, 60), 3, 11)
        hair = hair - .0032 * strand
        if fine:
            hair = hair - .0012 * noise(P, (420, 22, 420) if L['bust'] else (380, 50, 190), 2, 12)
        out[:, HAIR] = hair; out[:, EYE] = R['eye']
        # The suit follows the body, with folds where it bends
        c = np.nonzero(close)[0]
        if len(c):
            q = P[c]; qx, qy, qz = q.T; b = body[c]; T = np.full(len(c), .0125, F)
            bend = np.zeros(len(c), F)
            for n in 'lr':
                for j, r, k in (('fore_', .10, 1.0), ('shin_', .12, .9), ('arm_', .11, .6), ('thigh_', .13, .6)):
                    bend = np.maximum(bend, k * np.exp(-((q - J[j + n]) ** 2).sum(1) / r ** 2))
            bend = np.maximum(bend, .8 * np.exp(-((qy - 1.10 * h) / .06) ** 2))
            fold = 1 - np.abs(noise(q, (10, 30, 13), 2, 21)) * 3.2
            T += .0048 * np.clip(fold, -1, 1) * (.30 + bend) + .0035 * noise(q, 7, 2, 22)
            # Boots and cuffs squeeze it
            T -= .006 * ramp(qy, .36 * h, .30 * h)
            pad = self._knee(q); T += .0065 * pad
            # The band for the belt, the harness and the straps on the right leg
            web = self._web(q); flat = np.clip(1 - web / .004, 0, 1); T = T * (1 - .55 * flat) + .0125 * .55 * flat
            tear, rim = self._tears(q); T = T - .0085 * tear + .0025 * rim
            if fine:
                seam = self._seams(q); T -= .0016 * np.exp(-(seam / .0016) ** 2)
                T += .0007 * np.exp(-((seam - .0045) / .0012) ** 2) * (np.sin(qy * 900 + qz * 700) > -.2)
                T += .00022 * np.sin(qx * 2400) * np.sin(qy * 2400) + .0006 * noise(q, 90, 2, 23)
                zipper = np.where(qz < 0, np.abs(qx), 9); T += .0016 * ramp(zipper, .0085, .0065) * (qy > .93 * h) + .0014 * ramp(zipper, .0036, .0026) * (.5 + .5 * np.sign(np.sin(qy * 1500))) * (qy > .93 * h)
            suit = b - T
            suit = np.maximum(suit, np.where(ax[c] < .2, qy - 1.512 * h, -9)); suit = np.maximum(suit, .20 * h - qy)
            out[c, SUIT] = suit
            strap = np.maximum(b - .0165, web)
            if fine:
                strap = strap - .0006 * np.sin(qy * 1300) * np.sin((qx + qz) * 1300)
            out[c, WEB] = strap
        far = ~close; out[far, SUIT] = np.maximum(body[far] - .0125, np.where(ax[far] < .2, y[far] - 1.512 * h, -9)); out[far, SUIT] = np.maximum(out[far, SUIT], .20 * h - y[far]); out[far, WEB] = np.maximum(out[far, SUIT], .01)
        out[:, HARD] = np.minimum(R['hard'], 9); out[:, TEAL] = R['teal']; out[:, GLOW] = R['glow']
        leather = R['leather']; near = leather < .03
        if fine and near.any():
            q = P[near]; leather = leather.copy(); leather[near] += -.0007 * noise(q, 160, 3, 31) + .0012 * np.exp(-(self._laces(q) / .0022) ** 2) * -1
        out[:, LEATHER] = np.maximum(leather, .012 - y)
        hide = R['hide']; near = hide < .04
        if near.any():
            q = P[near]; hide = hide.copy(); hide[near] -= .006 * noise(q, (45, 22, 45), 3, 41) + (.0022 * noise(q, (330, 60, 330), 2, 42) if fine else 0)
            hide[near] += .010 * ramp(noise(q, 30, 2, 43), .1, .4) * ramp(np.abs(q[:, 1] - self._hide_middle(q)), .022, .040)
        out[:, HIDE] = hide
        # Gloves without fingers
        hand = R['hand']; glove = np.full(len(P), 9.0, F)
        for n in 'lr':
            w = J['hand_' + n]; d = unit(w - J['fore_' + n]); along = ((P - w.astype(F)) @ d.astype(F)) / L['hand']
            glove = np.where((x < 0) == (n == 'l'), np.maximum(hand - .0024, (np.maximum(along - .070, -.045 - along)) * L['hand']), glove)
        liner = np.maximum(R['liner'], y - 1.560 * h) + (.0012 * np.sin(y * 900) if fine else 0)
        out[:, GLOVE] = np.minimum(glove - (.0005 * noise(P, 250, 2, 51) if fine else 0), liner)
        sole = np.maximum(np.maximum(R['sole'], y - .026), .001 - y)
        if fine:
            sole = sole + .002 * ((np.sin(z * 420) > .4) & (y < .017))
        out[:, SOLE] = sole
        out[:, SKIN] = np.maximum(out[:, SKIN], 0.001 - y)
        return out

    def _hide_middle(self, q):
        J = self.joint; m = J['thigh_l'][1] * .60 + J['shin_l'][1] * .40
        return np.where(q[:, 1] > 1.2 * self.h, q[:, 1], m)

    def _knee(self, q):
        out = np.zeros(len(q), F)
        for n in 'lr':
            k = self.joint['shin_' + n]; d = np.maximum(np.abs(q[:, 0] - k[0]) / .046, np.abs(q[:, 1] - k[1]) / .066); out = np.maximum(out, ramp(d, 1.06, .96) * (q[:, 2] < k[2] - .012))
        ribs = .72 + .28 * np.sign(np.sin((q[:, 1]) * 260)); return out * ribs

    def _web(self, q):
        """Distance to the edge of the belt, the shoulder straps and the leg straps."""
        h = self.h; x, y, z = q.T; J = self.joint; ax = np.abs(x)
        belt = np.abs(y - 1.055 * h - .012 * z / .1) - .0165
        belt = np.where(ax > .27, 9, belt)
        strap = np.maximum(np.abs(ax - (.112 if not self.look['bust'] else .100) - .10 * np.maximum(1.25 * h - y, 0)) - .0155, np.maximum(1.070 * h - y, y - 1.56 * h))
        d = np.minimum(belt, strap)
        for m in (.835, .715):
            d = np.minimum(d, np.where(x > .0, np.abs(y - m * h + .04 * (z - .02)) - .0115, 9))
        return d.astype(F)

    TEARS = (('thigh_r', 'shin_r', .74, -1, .046, .024), ('arm_l', 'fore_l', .55, -1, .034, .022), ('shin_l', 'foot_l', .22, -1, .026, .020))

    def _tears(self, q):
        """How torn the suit is, and its frayed rim."""
        a = np.zeros(len(q), F); rim = np.zeros(len(q), F); wild = noise(q, 48, 3, 61)
        for i, (u, v, t, side, w, tall) in enumerate(self.TEARS):
            p = self.joint[u] * (1 - t) + self.joint[v] * t; x = q[:, 0] - p[0] - (.085 if u == 'chest' else 0); y = q[:, 1] - p[1]
            d = np.sqrt(((x + y * .5) / w) ** 2 + ((y - x * .4) / tall) ** 2) + wild * 1.1; ok = ((q[:, 2] - p[2]) * -side < 0) if side > 0 else (q[:, 2] < p[2] - .004)
            a = np.maximum(a, ramp(d, 1.0, .86) * ok); rim = np.maximum(rim, np.exp(-((d - 1.10) / .10) ** 2) * ok)
        return a, rim

    def _seams(self, q):
        """Distance to the closest seam."""
        h = self.h; x, y, z = q.T; J = self.joint; ax = np.abs(x); d = np.full(len(q), 9.0, F)
        trunk = (ax < .19) & (y > .9 * h)
        d = np.where(trunk & (y < 1.40 * h), np.abs(z - .012), d)
        for m in (1.235, 1.130):
            d = np.where(trunk, np.minimum(d, np.abs(y - m * h - .25 * np.maximum(ax - .04, 0) * (z < 0))), d)
        for n in 'lr':
            t, k, f = J['thigh_' + n], J['shin_' + n], J['foot_' + n]; mine = ((x < 0) == (n == 'l'))
            leg = mine & (y < .90 * h) & (ax < .30); d = np.where(leg, np.minimum(d, np.abs(z - .010)), d)
            for m in (k[1] + .085, k[1] - .085):
                d = np.where(leg, np.minimum(d, np.abs(y - m)), d)
            a, e, w = J['arm_' + n], J['fore_' + n], J['hand_' + n]; arm = mine & (ax > .20) & (y > w[1])
            along = ((q - a.astype(F)) @ unit(e - a).astype(F)); d = np.where(arm, np.minimum(d, np.minimum(np.abs(z - .02), np.abs(along - .115))), d)
        return d

    def _laces(self, q):
        out = np.full(len(q), 9.0, F)
        for n in 'lr':
            f = self.joint['foot_' + n]; x = q[:, 0] - f[0]; y = q[:, 1]; ok = (np.abs(x) < .026) & (q[:, 2] < f[2] - .02) & (y > .085) & (y < .25 * self.h)
            w = np.abs(((y - np.abs(x) * .5) * 52) % 1 - .5) / 52; out = np.where(ok, np.minimum(out, w), out)
        return out

    def paint(self, P, N, raw, D, which, shade):
        L = self.look; h = self.h; x, y, z = P.T; n = len(P); ax = np.abs(x)
        color = np.zeros((n, 3), F); rough = np.full(n, .85, F); metal = np.zeros(n, F); glow = np.zeros((n, 3), F)
        soft = noise(P, 9, 4, 71); fine = noise(P, 85, 3, 72); dirt = np.clip(soft * .9 + fine * .5 + .10, 0, 1)
        def on(m): return np.nonzero(which == m)[0]
        # Skin
        i = on(SKIN); p = P[i]; at = self.head_at; hs = L['head']; o = at(0, 1.7, 0); hx = p[:, 0] / hs; hy = (p[:, 1] - o[1]) / hs + 1.7; hz = p[:, 2] / hs; head = p[:, 1] > 1.50 * h; a = np.abs(hx)
        base = rgb(L['skin']); c = np.repeat(base[None], len(i), 0) * (1 + .10 * noise(p, 40, 3, 73) + .05 * noise(p, 260, 2, 74))[:, None]
        red = np.array([1.06, .86, .82], F)
        warm = np.exp(-((a - .042) / .020) ** 2 - ((hy - 1.660) / .018) ** 2) * (hz < -.03) * .55 + np.exp(-(a / .013) ** 2 - ((hy - 1.658) / .012) ** 2) * (hz < -.08) * .6 + np.exp(-((a - .082) / .010) ** 2) * (np.abs(hz - .01) < .04) * .5
        c = c * mix(np.ones(3, F)[None], red[None], np.where(head, warm, .25))
        lip = np.sqrt((hx / .0240) ** 2 + ((hy - 1.6252) / (.0088 if not L['bust'] else .0105)) ** 2) ; lipc = rgb('ad6e58') if not L['bust'] else rgb('bb6c5e')
        c = mix(c, lipc[None], np.where(head & (hz < -.07), ramp(lip, 1.30, .60) * (.70 if not L['bust'] else .85), 0))
        line = np.exp(-((hy - 1.6252) / .0011) ** 2) * (a < .0225) * (hz < -.075); c = mix(c, rgb('4a2119')[None], np.where(head, line * .32, 0))
        brow = np.interp(a, [.012, .018, .034, .050, .056], [1.7092, 1.7105, 1.7142, 1.7112, 1.7078]); thick = np.interp(a, [.010, .015, .030, .056], [.0008, .0036, .0038, .0010]) * (1 if not L['bust'] else .72)
        hairs = ramp(np.abs(hy - brow) / np.maximum(thick, 1e-4) + .7 * noise(p, (420, 200, 420), 2, 75), 1.35, .35) * (a > .011) * (a < .057) * (hz < -.045); c = mix(c, rgb(L['hair_color'])[None] * .8, np.where(head, hairs * .62, 0))
        for e in self.eyes:                        # lashes and shadow around the eyes
            d = np.linalg.norm((p - e.astype(F)) * np.array([.86, 1.25, 1], F), axis=1) / hs; c = mix(c, rgb('3a1f18')[None], np.where(head, ramp(d, .0198, .0152) * .34, 0))
        if not L['bust']:
            jaw = np.where(head, ramp(hy, 1.660, 1.630) * (hz < .012) * (1 - ramp(lip, 1.5, 1.0)) * ramp(hy, 1.545, 1.575), 0); c = mix(c, rgb('6d5344')[None], jaw * (.34 + .5 * np.clip(noise(p, 520, 1, 76), 0, 1)))
            shaved = np.where(head, ramp(hy, 1.62, 1.66) * (hz > .0) * (a > .05), 0); c = mix(c, rgb(L['hair_color'])[None], shaved * .25)
        c = mix(c, rgb('8a7258')[None], np.clip(dirt[i] - .34, 0, 1) * np.where(head, .30, .55))
        near = ramp(D[i, HAIR], .0085, .0005) * ramp(noise(p, (330, 45, 330), 2, 77) + ramp(D[i, HAIR], .006, .0) * .5, -.05, .25) * head; c = mix(c, rgb(L['hair_color'])[None], near * .85); color[i] = c; rough[i] = .60 + .16 * fine[i]
        # Hair
        i = on(HAIR); p = P[i]; streak = noise(p, (260, 14, 260) if L['bust'] else (240, 40, 120), 3, 81); base = rgb(L['hair_color'])
        color[i] = base[None] * (1.0 + 1.0 * streak + .25 * noise(p, 25, 2, 82))[:, None] + rgb('6b4a30')[None] * np.clip(streak, 0, 1)[:, None] * .5; rough[i] = .46
        # Eyes
        i = on(EYE); p = P[i]; e = np.stack(self.eyes)[(p[:, 0] > 0).astype(int)]; w = (p - e) / np.linalg.norm(p - e, axis=1, keepdims=True); r = np.linalg.norm((w - np.array([0, -.02, -1]))[:, :2], axis=1); turn = np.arctan2(w[:, 1], w[:, 0])
        iris = rgb(L['iris'])[None] * (1.0 + .55 * np.sin(turn * 23) * .5 + .7 * ramp(r, .20, .40))[:, None]
        c = mix(rgb('ded5cb')[None] * np.ones((len(i), 1), F), iris, ramp(r, .52, .48)); c = mix(c, rgb('1c120c')[None], np.exp(-((r - .50) / .035) ** 2) * .45); c = mix(c, np.full((1, 3), .015, F), ramp(r, .225, .195))
        color[i] = c; rough[i] = .10
        glint = np.linalg.norm(w[:, :2] - np.array([.16, .22]), axis=1); color[i] = mix(color[i], np.ones((1, 3), F), ramp(glint, .10, .07) * .9)
        # Suit
        i = on(SUIT); p = P[i]; c = np.repeat(rgb('d9d2c0')[None], len(i), 0); low = ramp(p[:, 1], .75 * h, .25 * h); grime = np.clip(soft[i] * 1.1 + fine[i] * .45 + .02 + .30 * low, 0, 1)
        side = ramp(np.abs(p[:, 0]), .098, .108) * (p[:, 1] > .93 * h) * (p[:, 1] < 1.225 * h) * (np.abs(p[:, 0]) < .19); c = mix(c, rgb('3f8f8d')[None], side * .92)
        gray = self._knee(p); c = mix(c, rgb('b1aca0')[None], np.clip(gray, 0, 1) * .8)
        c = mix(c, rgb('84745d')[None], grime * .62); c = mix(c, rgb('5e4a36')[None], ramp(fine[i], .22, .48) * .35)
        seam = self._seams(p); c = c * (1 - .45 * np.exp(-(seam / .0022) ** 2))[:, None]
        zipper = np.where(p[:, 2] < 0, np.abs(p[:, 0]), 9) + 9 * (p[:, 1] < .93 * h); c = mix(c, rgb('8d8f90')[None], ramp(zipper, .0040, .0030)); metal[i] = ramp(zipper, .0040, .0030) * .8; c = c * (1 - .35 * np.exp(-((zipper - .0085) / .0015) ** 2))[:, None]
        tear, rim = self._tears(p); c = mix(c, rgb('e9e2d2')[None], rim * .5); c = mix(c, rgb('4d3529')[None] * (1 + .5 * noise(p, (300, 60, 300), 2, 83))[:, None], tear)
        color[i] = c; rough[i] = np.where(metal[i] > .4, .45, .84)
        # The rest
        i = on(HARD); worn = np.clip(fine[i] * 1.6, 0, 1); armour = (P[i, 0] > .13) & (P[i, 1] > 1.38 * h) & (ax[i] > .13); c = np.where(armour[:, None], rgb('6f7f88')[None], rgb('8f9294')[None]); color[i] = mix(c, rgb('b9bcbc')[None], worn * .7) * (1 - .35 * np.clip(soft[i], 0, 1))[:, None]; rough[i] = .42 + .25 * np.clip(soft[i] + .3, 0, 1); metal[i] = np.where(armour, .35, .75)
        i = on(TEAL); color[i] = mix(rgb('2c8f8c')[None] * (1 + .25 * soft[i])[:, None], rgb('b8b4a4')[None], ramp(fine[i], .26, .42) * .75); rough[i] = .38 + .3 * np.clip(fine[i] + .2, 0, 1)
        i = on(LEATHER); c = rgb('5d4c40')[None] * (1 + .35 * soft[i] + .35 * fine[i])[:, None]; cuff = (P[i, 1] > .262 * h) & (P[i, 1] < .5); c = np.where(cuff[:, None], c * np.array([1.35, 1.05, .82], F), c); c = mix(c, rgb('9a876a')[None], np.clip(ramp(fine[i], .18, .5) * .5 + .35 * ramp(P[i, 1], .10, .02), 0, 1)); lace = np.exp(-(self._laces(P[i]) / .0024) ** 2); color[i] = mix(c, rgb('c2b08e')[None], lace * .85); rough[i] = .68
        i = on(HIDE); fur = noise(P[i], (300, 45, 300), 3, 84); color[i] = mix(rgb('7a4d2c')[None], rgb('b98a55')[None], np.clip(.45 + fur * .9 + soft[i] * .6, 0, 1)); rough[i] = .95
        i = on(GLOW); p = P[i]; bars = np.sign(np.sin(p[:, 1] * 620)) * .22 + .78; c = rgb('2fd6e0')[None] * bars[:, None]; color[i] = c * .5; glow[i] = c; rough[i] = .2
        i = on(GLOVE); back = N[i, 0] * np.sign(P[i, 0]); c = mix(rgb('3a3c3e')[None], rgb('2f7f7d')[None], ramp(back, .55, .75) * .9); color[i] = c * (1 + .5 * fine[i])[:, None]; rough[i] = .8
        i = on(SOLE); color[i] = rgb('2d2a27')[None] * (1 + .5 * fine[i])[:, None]; color[i] = mix(color[i], rgb('8a7a60')[None], np.clip(dirt[i] * .5, 0, .5)); rough[i] = .95
        i = on(WEB); color[i] = mix(rgb('6e6a60')[None], rgb('94886f')[None], np.clip(.4 + soft[i] + fine[i] * .5, 0, 1)); rough[i] = .92
        return color, rough, metal, glow

    def fix_weights(self, P, W):
        """Arms must not pull the hips along, and the head moves as one."""
        b = {n: i for i, (n, _, _) in enumerate(self.bones)}; h = self.h
        head = ramp(P[:, 1], 1.545 * h, 1.575 * h); W = W * (1 - head)[:, None]; W[:, b['head']] += head
        for s, n in ((-1, 'l'), (1, 'r')):
            hand = self.joint['hand_' + n]; far = np.linalg.norm(P - hand, axis=1) < .14 * self.look['hand']
            for k in ('thigh_l', 'thigh_r', 'hips'):
                W[far, b[k]] = 0
            other = P[:, 0] * s < -.012; leg = ['thigh_' + n, 'shin_' + n, 'foot_' + n, 'arm_' + n, 'fore_' + n, 'hand_' + n]
            for k in leg:
                W[other, b[k]] = 0
        W[W.sum(1) < 1e-6, b['hips']] = 1
        return W


if __name__ == '__main__':
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../art/models'); os.makedirs(out, exist_ok=True)
    for look in (MAN, WOMAN):
        if len(sys.argv) < 2 or sys.argv[1] == look['name']:
            Person(look).build(out)
