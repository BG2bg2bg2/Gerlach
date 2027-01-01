#!/usr/bin/env python3
"""How well can the actor of a scene be seen? Compares two films of it, with and without the animal (--empty).
usage: scene_contrast.py FOLDER EMPTY_FOLDER [every]     (needs numpy, scipy and pillow)
Brightness is 0 to 255. "ring" is the background right around the animal. Contrast 1.0 means that both are equally bright.
"colour" is the distance between both mean colours in CIE Lab: above 10 is easy to see, also where the brightness is the same."""
import sys, glob, os
import numpy as np
from PIL import Image
from scipy import ndimage as nd
def lab_of(c):
    c = np.asarray(c) / 255; c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    t = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]]) / [0.9505, 1, 1.089]
    t = np.where(t > 0.008856, np.cbrt(t), 7.787 * t + 16 / 116)
    return np.array([116 * t[1] - 16, 500 * (t[0] - t[1]), 200 * (t[1] - t[2])])


full, empty = sys.argv[1:3]
step = int(sys.argv[3]) if len(sys.argv) > 3 else 12
print("frame  share   left right   top  bottom | animal  ring  contrast colour | edge pixels at the left right top bottom")
for f in sorted(glob.glob(full + "/f*.jpg"))[::step]:
    a, b = (np.asarray(Image.open(p).convert("RGB")).astype(float) for p in (f, os.path.join(empty, os.path.basename(f))))
    h, w = a.shape[:2]
    m = nd.binary_opening(np.abs(a - b).max(2) > 14, iterations=1)
    lab, n = nd.label(nd.binary_dilation(m, iterations=3))
    if n:
        size = nd.sum(m, lab, range(1, n + 1)); m &= lab == 1 + int(np.argmax(size))
    if m.sum() < 60:
        print(f"{os.path.basename(f)[1:5]}   nothing to see"); continue
    y, x = np.where(m); lum = a @ [0.2126, 0.7152, 0.0722]
    ring = nd.binary_dilation(m, iterations=14) & ~nd.binary_dilation(m, iterations=3)
    bar = round(h * 0.115); ring[:bar] = ring[h - bar:] = False
    if not ring.any(): continue
    p, q = lum[m].mean(), lum[ring].mean()
    print(f"{os.path.basename(f)[1:5]}  {100 * m.mean():5.1f}%  {x.min() / w:5.2f} {x.max() / w:5.2f} {y.min() / h:5.2f} {y.max() / h:6.2f} | {p:6.1f} {q:5.1f}   {(max(p, q) + 5) / (min(p, q) + 5):5.2f}   {np.linalg.norm(lab_of(a[m].mean(0)) - lab_of(a[ring].mean(0))):5.1f} | {m[:, :3].any(1).sum()} {m[:, -3:].any(1).sum()} {m[bar:bar + 3].any(0).sum()} {m[h - bar - 3:h - bar].any(0).sum()}")
