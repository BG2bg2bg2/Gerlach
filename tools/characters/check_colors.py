"""How shiny and how light the raw models are, compared with the concept picture."""
import os
import numpy as np
from PIL import Image
import meshes
ROOT = os.path.dirname(os.path.abspath(__file__)) + '/../../concept/'
for n in ('man', 'woman', 'raptor'):
    m, _ = meshes.load(ROOT + 'models3d/%s.glb' % n); o = np.asarray(m.images['orm']).astype(float) / 255; c = np.asarray(m.images['color']).astype(float) / 255; u = c.sum(2) > .02
    print(n, 'rough %.2f, metal mean %.2f, more than half metal %.0f%%, light %.2f' % (o[..., 1][u].mean(), o[..., 2][u].mean(), 100 * (o[..., 2][u] > .5).mean(), np.median(c.mean(2)[u])))
im = np.asarray(Image.open(ROOT + 'characters/pick_raptor_3_alien.png').convert('RGB')).astype(float) / 255; back = np.median(im[:50, :50].reshape(-1, 3), 0); k = np.abs(im - back).sum(2) > .25; print('concept raptor light %.2f' % np.median(im.mean(2)[k]))
