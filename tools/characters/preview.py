"""Prepares raw raptors for a look inside the game, before joints are made: right size, not metal, as light as the picture.
usage: preview.py NAME PICTURE OUT.glb        NAME is a file in concept/models3d/four"""
import os, sys
import numpy as np
from PIL import Image
import assemble as A
from meshes import load, face_front, stand


def middle_light(picture):
    a = np.asarray(Image.open(picture).convert('RGB').resize((672, 416), Image.BOX)).astype(float) / 255; back = np.median(a[:25].reshape(-1, 3), 0); k = np.abs(a - back).sum(2) > .22; return np.median(a.mean(2)[k]), a[k]


def lighten(m, picture):
    """One curve for all colors, so that the middle brightness is that of the picture. The colors themselves stay."""
    want = middle_light(picture)[0] * .72  # the sun in the game is stronger than the light in the picture
    a = np.asarray(m.images['color']).astype(float) / 255; S = a.shape[0]; px = a[(m.UV[:, 1] * S).astype(int).clip(0, S - 1), (m.UV[:, 0] * S).astype(int).clip(0, S - 1)]; have = np.median(px.mean(1)); k = np.clip(want * (1 - have) / (have * (1 - want)), 1, 3)
    k = min(k, 2.2); a = k * a / (1 + (k - 1) * a); g = a.mean(2, keepdims=True); a = np.clip(g + (a - g) * 1.15, 0, 1); mid = np.median(px.mean(1)); a = np.clip(a * (.88 + .24 * np.clip(g / max(want, .05), 0, 1.5) / 1.5 * 1.2), 0, 1)
    m.images['color'] = Image.fromarray((a * 255).astype(np.uint8)); o = np.asarray(m.images['orm']).copy(); o[..., 2] = o[..., 2] // 6; o[..., 1] = np.clip(o[..., 1], 120, 225); m.images['orm'] = Image.fromarray(o); return have, want, k


def straighten(m):
    """Some models come out turned. The long side goes along z, with the head, which is the higher end, in front."""
    flat = m.P[:, [0, 2]] - m.P[:, [0, 2]].mean(0); way = np.linalg.svd(flat, full_matrices=False)[2][0]; along = flat @ way; high = np.quantile(m.P[along > np.quantile(along, .9), 1], .9), np.quantile(m.P[along < np.quantile(along, .1), 1], .9); way = way if high[0] > high[1] else -way
    if way @ [0, -1] > .97: return
    # way has to become (0, -1)
    x, z = m.P[:, 0].copy(), m.P[:, 2].copy(); nx, nz = m.N[:, 0].copy(), m.N[:, 2].copy(); m.P[:, 0] = -(x * way[1] - z * way[0]); m.P[:, 2] = -(x * way[0] + z * way[1]); m.N[:, 0] = -(nx * way[1] - nz * way[0]); m.N[:, 2] = -(nx * way[0] + nz * way[1]); mid = (m.P.max(0) + m.P.min(0)) / 2; m.P[:, [0, 2]] -= mid[[0, 2]]; print('  turned by %.0f degrees' % np.degrees(np.arccos(np.clip(way @ [0, -1], -1, 1))))


def color_crest(m, above=1.70):
    """The thin crest feathers came out nearly white. They get the coral of the picture back, light and dark stay."""
    from sculpt import _raster
    im = np.asarray(m.images['color']).astype(float) / 255; S = im.shape[0]; who, bary = _raster(m.UV * S, m.F, S); y, x = np.nonzero(who >= 0); p = (m.P[m.F[who[y, x]]] * bary[y, x][..., None]).sum(1); c = im[y, x]
    skull = np.interp(p[:, 2], [-1.5, -1.3, -1.1, -.9, -.75], [1.80, above + .04, above, above - .10, above - .22]); on = np.clip((p[:, 1] - skull) / .03, 0, 1) * (p[:, 2] < -.72) * np.clip((c[:, 0] - c[:, 2]) / .08, 0, 1); light = c.mean(1) / max(np.median(c[on > .5].mean(1)), .1); new = np.array([.86, .25, .09]) * np.clip(light, .3, 1.35)[:, None] ** 1.3
    im[y, x] = c * (1 - .85 * on[:, None]) + new * .85 * on[:, None]; m.images['color'] = Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)); print('  crest: %.1f%% of the skin' % (100 * (on > .5).mean()))


if __name__ == '__main__':
    name, picture, out = sys.argv[1:4]; m, _ = load(A.RAW + 'four/' + name + '.glb'); straighten(face_front(m)); stand(m, long=3.38); print(name, 'light %.2f, picture %.2f, lifted %.2f times' % lighten(m, picture), 'height %.2f, head x %.2f' % (m.P[:, 1].max(), m.P[m.P[:, 2] < -1.55][:, 0].mean()))
    if name == 'teal': color_crest(m)
    A.OUT = os.path.dirname(os.path.abspath(out)) + '/'; os.makedirs(A.OUT, exist_ok=True); A.save(os.path.basename(out)[:-4], m, [('root', -1, (0., 0., 0.))] + [('spare%d' % i, 0, (0., 0., 0.)) for i in range(3)], np.eye(4)[np.zeros(len(m.P), int)])
