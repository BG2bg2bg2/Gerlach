"""Makes the feather pictures for the dinosaurs: paints single light feathers with Z-Image Turbo, cuts them out and puts four on one sheet.
usage: make_feathers.py [paint]        writes art/feathers/sheet.png (root at the top, light grey, see-through)"""
import json, os, sys, time, urllib.parse as q, urllib.request as u
import numpy as np
from PIL import Image
from scipy import ndimage
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from from_picture import get
OUT = os.path.dirname(os.path.abspath(__file__)) + '/../../art/feathers/'; W, H = 256, 768
SCAN = "Flat scan of exactly one single isolated bird feather, perfectly straight and vertical, quill at the bottom and tip at the top, complete feather inside the frame, on a pure solid black background, no shadow, sharp macro detail of the barbs and the shaft. {0} No text."
KINDS = {
    'body1': "A short broad rounded body contour feather of a hawk, pale grey with a slightly darker middle and a clean light edge at the rounded tip.",
    'body2': "A short broad body contour feather, pale silver grey with fine barbs, softly split rounded tip and a little down at the base.",
    'neck': "A narrow pointed hackle feather from the neck of a rooster, pale silver grey, slender lance shape with a light shaft.",
    'flight': "A long narrow straight wing flight feather of an eagle, pale grey with a few faint darker cross bars, strong white shaft, rounded tip.",
}


def paint():
    n = lambda kind, **i: {'class_type': kind, 'inputs': i}; jobs = []
    for name, text in KINDS.items():
        for seed in (11, 22, 33):
            g = {'1': n('UnetLoaderGGUF', unet_name='z_image_turbo-Q8_0.gguf'), '2': n('CLIPLoader', clip_name='qwen_3_4b.safetensors', type='lumina2'), '3': n('VAELoader', vae_name='z-image-ae.safetensors'), '4': n('CLIPTextEncode', clip=['2', 0], text=SCAN.format(text)), '5': n('CLIPTextEncode', clip=['2', 0], text='text'),
                 '6': n('EmptyLatentImage', width=640, height=1280, batch_size=1), '7': n('KSampler', model=['1', 0], positive=['4', 0], negative=['5', 0], latent_image=['6', 0], seed=seed, steps=10, cfg=1.0, sampler_name='euler', scheduler='simple', denoise=1.0), '8': n('VAEDecode', samples=['7', 0], vae=['3', 0]), '9': n('SaveImage', images=['8', 0], filename_prefix='dino_characters/feather')}
            jobs.append(('%s_%d.png' % (name, seed), json.load(get('/prompt', data=json.dumps({'prompt': g}).encode(), headers={'Content-Type': 'application/json'}))['prompt_id']))
    t0 = time.time()
    for path, pid in jobs:
        while not (d := json.load(get('/history/' + pid)).get(pid)):
            if time.time() - t0 > 500: sys.exit('too slow')
            time.sleep(1.5)
        im = d['outputs']['9']['images'][0]; open(OUT + path, 'wb').write(get('/view?' + q.urlencode({'filename': im['filename'], 'subfolder': im['subfolder'], 'type': 'output'})).read())
    print('%d feathers painted in %.0f s' % (len(jobs), time.time() - t0))


def cut(path):
    """One feather, upright with the root at the top, filling the picture. Also returns how good the cut is."""
    a = np.asarray(Image.open(path).convert('RGB')).astype(float) / 255; g = a.max(2); back = np.quantile(np.r_[g[:20].ravel(), g[:, :12].ravel(), g[:, -12:].ravel()], .8); m = g > back + .10; lab, n = ndimage.label(ndimage.binary_dilation(m, iterations=3)); size = ndimage.sum(m, lab, range(1, n + 1)); m &= lab == 1 + int(np.argmax(size)); share = size.max() / size.sum()
    y, x = np.nonzero(m); p = np.stack([x, y], 1).astype(float); mid = p.mean(0); way = np.linalg.svd((p - mid)[::17], full_matrices=False)[2][0]; way = way if way[1] > 0 else -way; turn = np.degrees(np.arctan2(way[0], way[1])); solid = ndimage.binary_fill_holes(ndimage.binary_closing(m, iterations=2)); alpha = np.clip(ndimage.gaussian_filter(np.where(solid, np.clip((g - back) / .16, 0, 1) * .5 + .5, 0), .8), 0, 1)
    rgba = Image.fromarray((np.dstack([a, alpha]) * 255).astype(np.uint8), 'RGBA').rotate(-turn, Image.BICUBIC, expand=True); b = np.asarray(rgba)[..., 3] > 110; ys, xs = np.nonzero(b); rgba = rgba.crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1)); b = np.asarray(rgba)[..., 3] > 110; wide = b.sum(1); h = len(wide)
    # The quill is the thin end.
    if wide[int(h * .90):].mean() < wide[:int(h * .10)].mean(): rgba = rgba.transpose(Image.FLIP_TOP_BOTTOM)
    b = np.asarray(rgba)[..., 3] > 110; wide = b.sum(1); start = int(np.argmax(wide > wide.max() * .16)); start = max(0, start - int(h * .03)); rgba = rgba.crop((0, start, rgba.width, rgba.height)); return rgba, share, rgba.width / rgba.height


def sheet():
    out = np.zeros((H, W * 4, 4)); view = []
    for i, name in enumerate(KINDS):
        best = None
        for seed in (11, 22, 33):
            im, share, shape = cut(OUT + '%s_%d.png' % (name, seed)); al = np.asarray(im)[..., 3] / 255.; fill = (al > .5).mean(); even = 1 - ((al > .5) ^ (al > .5)[:, ::-1]).mean(); score = share * 2 + fill + even; print('  %-7s seed %d: one piece %.2f, width/length %.2f, filled %.2f, even %.2f' % (name, seed, share, shape, fill, even))
            if best is None or score > best[0]: best = (score, im, seed)
        im = best[1].resize((W - 8, H - 8), Image.LANCZOS); a = np.asarray(im).astype(float) / 255; g = a[..., :3].mean(2); al = a[..., 3]; ok = al > .6; mid, lo, hi = np.median(g[ok]), np.quantile(g[ok], .03), np.quantile(g[ok], .985); g = np.clip(.74 + (g - mid) * .62 / max(hi - lo, .2), .30, 1.0)
        # Color goes on beyond the edge, so that no dark line appears around the feather far away.
        near = ndimage.distance_transform_edt(~ok, return_distances=False, return_indices=True); g = g[near[0], near[1]]; x = i * W; out[:, x:x + W, :3] = .74; out[4:H - 4, x + 4:x + W - 4, :3] = g[..., None]; out[4:H - 4, x + 4:x + W - 4, 3] = al; print('  ', name, 'uses seed', best[2])
    Image.fromarray((out * 255).astype(np.uint8), 'RGBA').save(OUT + 'sheet.png', optimize=True); s = Image.new('RGBA', (W * 4, H), (30, 70, 90, 255)); s.alpha_composite(Image.open(OUT + 'sheet.png')); s.convert('RGB').save(OUT + 'look.png')


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    if 'paint' in sys.argv: paint()
    sheet()
