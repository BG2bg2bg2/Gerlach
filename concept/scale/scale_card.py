"""Cards that show a dinosaur next to an average man, to scale. Animals: Krea 2 Turbo through painters.py. Man and land: Z-Image Turbo. The size is measured here.
usage: scale_card.py paint NAME [seeds]     paints and cuts out the animal, writes cut/NAME_SEED.png and a sheet to choose from
       scale_card.py card NAME [seed]       writes cards/NN-NAME.png
All facts come from dinos.json. NAME 'man' or 'land' paints the man or the background."""
import io, json, os, sys, time, urllib.parse as q, urllib.request as u
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
HERE = os.path.dirname(os.path.abspath(__file__)); os.chdir(HERE); sys.path.insert(0, HERE + '/../../tools/characters')
from from_picture import get, upload
LOOK = "Photorealistic scientific life reconstruction of a dinosaur, museum quality paleoart, exact side view in profile facing {side}, whole animal completely visible from snout to tail tip with empty space around it, tail held straight out level behind the body, standing on flat ground, plain light grey studio background, soft daylight. Exactly one animal. {text} No text, no people."
MAN = "Photo of exactly one average adult man, 1.75 m tall, average build, short brown hair, khaki shirt, long beige trousers and brown boots, standing straight and relaxed with arms at his sides, facing the camera, whole body visible from head to feet with space around him, plain light grey studio background, soft daylight. No text."
LAND = "Wide photo of an empty flat dry floodplain with pale brown dirt ground, a few low ferns and distant conifer trees and low hills far away on a level horizon, soft cloudy blue-grey sky, natural daylight. Camera at eye height. No animals, no people, no text."
n = lambda kind, **i: {'class_type': kind, 'inputs': i}


def run(graph):
    try: pid = json.load(get('/prompt', data=json.dumps({'prompt': graph}).encode(), headers={'Content-Type': 'application/json'}))['prompt_id']
    except u.HTTPError as e: sys.exit('refused: ' + e.read().decode()[:800])
    t0 = time.time()
    while not (d := json.load(get('/history/' + pid)).get(pid)):
        if time.time() - t0 > 400: sys.exit('too slow')
        time.sleep(1.5)
    if d['status']['status_str'] != 'success': sys.exit('FAILED ' + str([m for m in d['status']['messages'] if m[0] == 'execution_error'])[:800])
    return {k: Image.open(io.BytesIO(get('/view?' + q.urlencode({'filename': v['images'][0]['filename'], 'subfolder': v['images'][0]['subfolder'], 'type': 'output'})).read())) for k, v in d['outputs'].items() if v.get('images')}


def paint(text, w, h, seed, cut=True):
    g = {'1': n('UnetLoaderGGUF', unet_name='z_image_turbo-Q8_0.gguf'), '2': n('CLIPLoader', clip_name='qwen_3_4b.safetensors', type='lumina2'), '3': n('VAELoader', vae_name='z-image-ae.safetensors'), '4': n('CLIPTextEncode', clip=['2', 0], text=text), '5': n('CLIPTextEncode', clip=['2', 0], text='text'), '6': n('EmptyLatentImage', width=w, height=h, batch_size=1),
         '7': n('KSampler', model=['1', 0], positive=['4', 0], negative=['5', 0], latent_image=['6', 0], seed=seed, steps=10, cfg=1.0, sampler_name='euler', scheduler='simple', denoise=1.0), '8': n('VAEDecode', samples=['7', 0], vae=['3', 0]), 'pic': n('SaveImage', images=['8', 0], filename_prefix='dino_scale/pic')}
    if cut: g.update(bgm=n('LoadBackgroundRemovalModel', bg_removal_name='birefnet.safetensors'), mask=n('RemoveBackground', bg_removal_model=['bgm', 0], image=['8', 0]), grey=n('MaskToImage', mask=['mask', 0]), cut=n('SaveImage', images=['grey', 0], filename_prefix='dino_scale/cut'))
    out = run(g); im = out['pic'].convert('RGB')
    if not cut: return im
    m = np.asarray(out['cut'].convert('L').resize(im.size)); im.putalpha(Image.fromarray(m)); y, x = np.nonzero(m > 100); return im.crop((x.min(), y.min(), x.max() + 1, y.max() + 1))


def font(size, bold=True):
    for f in ('/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf' % ('-Bold' if bold else ''), '/usr/share/fonts/truetype/liberation/LiberationSans-%s.ttf' % ('Bold' if bold else 'Regular')):
        if os.path.exists(f): return ImageFont.truetype(f, size)
    return ImageFont.load_default(size)


def feet(im):
    """Lowest row of the figure and where along the picture it touches the ground."""
    a = np.asarray(im)[..., 3] > 128; h = a.shape[0]; low = a[int(h * .965):].any(0); x = np.nonzero(low)[0]; return x.min(), x.max()


def longer_tail(im, until, times):
    """Painters make long tails too short. Lengthens the tail (the left part, up to `until` of the width) `times` over, and leaves the rest alone.
    The change grows slowly from the hips, so no step shows."""
    a = np.asarray(im).astype(float); w = a.shape[1]; n0 = int(until * w); new = round(n0 * times); ramp = .35
    t = (np.arange(new) + .5) / new; soft = np.clip((1 - t) / ramp, 0, 1); speed = 1 + (soft * soft * (3 - 2 * soft)) * 50; lo, hi = 0., 1.
    for _ in range(60):  # how much faster the tip is stretched, so that the tail still ends exactly at the hips
        k = (lo + hi) / 2; step = 1 - k * (speed - 1) / 50; lo, hi = (k, hi) if step.sum() > n0 else (lo, k)
    at = np.cumsum(step) - step / 2; at *= (n0 - .5) / at[-1]; i = np.clip(at.astype(int), 0, w - 2); f = (at - i)[None, :, None]; a[..., :3] *= a[..., 3:] / 255
    tail = a[:, i] * (1 - f) + a[:, i + 1] * f; out = np.concatenate([tail, a[:, n0:]], 1); out[..., :3] *= 255 / np.maximum(out[..., 3:], 1); return Image.fromarray(np.clip(out + .5, 0, 255).astype('uint8'), 'RGBA')


def card(name, seed):
    d = json.load(open('dinos.json'))[name]; W, H, ground = 1600, 1200, 985; beast = Image.open('cut/%s_%s.png' % (name, seed)); man = Image.open('cut/man.png'); beast = beast.transpose(Image.FLIP_LEFT_RIGHT) if d.get('flip') else beast; beast = longer_tail(beast, *d['tail']) if d.get('tail') else beast
    # The picture is as wide as the animal is long, a little less because no neck and tail are perfectly straight.
    wide = d['length'] * d.get('straight', .96); room = W - 90; gap = .55; man_wide = 1.75 * man.width / man.height; ppm = min(room / (wide + gap + man_wide), 600 / max(d.get('tall', 0), wide * beast.height / beast.width), 330)
    b = beast.resize((round(wide * ppm), round(wide * ppm * beast.height / beast.width)), Image.LANCZOS); m = man.resize((round(man_wide * ppm), round(1.75 * ppm)), Image.LANCZOS); tall = b.height / ppm
    land = Image.open('cut/land.png').convert('RGB'); horizon = json.load(open('cut/land.json'))['horizon']; eye = ground - 1.62 * ppm; k = max(W / land.width, eye / horizon, (H - eye) / (land.height - horizon)); land = land.resize((round(land.width * k), round(land.height * k)), Image.LANCZOS); x0 = (land.width - W) // 2; y0 = round(horizon * k - eye); y0 = min(max(y0, 0), land.height - H); im = land.crop((x0, y0, x0 + W, y0 + H)).convert('RGBA')
    # A light veil at the top, so the words can be read
    veil = Image.new('L', (1, H)); [veil.putpixel((0, y), int(max(0, min(1, (400 - y) / 160)) * 175)) for y in range(H)]; im.paste(Image.new('RGB', (W, H), (238, 241, 242)), (0, 0), veil.resize((W, H)))
    total = b.width + round(gap * ppm) + m.width; left = (W - total) // 2; bx, mx = left, left + b.width + round(gap * ppm)
    # Height lines, one per metre
    dr = ImageDraw.Draw(im, 'RGBA'); top = max(int(np.ceil(tall)), 2); step = 1 if top <= 8 else 2 if top <= 16 else 5
    for v in range(0, top + 1, step):
        y = ground - v * ppm
        if y > 330: dr.line((40, y, W - 40, y), fill=(20, 26, 30, 70 if v else 0), width=1); dr.text((W - 44, y - 3), '%d m' % v, font=font(19), fill=(25, 30, 34, 215), anchor='rb') if v else None
    for pic, x in ((b, bx), (m, mx)):
        s = Image.new('L', (W, H), 0); f0, f1 = feet(pic); ds = ImageDraw.Draw(s); ds.ellipse((x + f0 - .10 * pic.width - 8, ground - 9, x + f1 + .10 * pic.width + 8, ground + max(12, .07 * pic.height)), fill=150); s = s.filter(ImageFilter.GaussianBlur(11)); im.paste(Image.new('RGB', (W, H), (28, 22, 18)), (0, 0), s); im.alpha_composite(pic, (x, ground - pic.height + 6))
    dr = ImageDraw.Draw(im, 'RGBA'); dr.text((W / 2, 46), '%s vs HUMAN' % d['name'].upper(), font=font(58), fill='white', stroke_width=5, stroke_fill=(24, 28, 30), anchor='mm')
    def block(cx, title, lines):
        dr.text((cx, 112), title, font=font(34), fill=(14, 16, 18), anchor='mm')
        for i, l in enumerate(lines): dr.text((cx, 152 + i * 32), l, font=font(24), fill=(14, 16, 18), anchor='mm')
    block(min(max(bx + b.width * .48, 520), W - 760), d['name'].upper(), d['facts']); block(min(mx + m.width / 2, W - 190), 'HUMAN', ['Height: 1.75 m (5 ft 9 in)', 'Weight: about 75 kg'])
    # Scale bar and footer
    long = next(v for v in (10, 5, 2, 1, .5) if v * ppm < W * .45); x1, y1 = 60, H - 110; dr.rectangle((x1, y1, x1 + long * ppm, y1 + 10), fill=(250, 250, 250), outline=(20, 20, 20), width=2); dr.text((x1, y1 - 8), '%g m' % long, font=font(22), fill='white', stroke_width=3, stroke_fill=(20, 20, 20), anchor='lb')
    dr.rectangle((0, H - 78, W, H), fill=(18, 22, 24, 215)); dr.text((W / 2, H - 53), d['note'], font=font(21), fill='white', anchor='mm'); dr.text((W / 2, H - 22), d['guess'], font=font(19, False), fill=(205, 212, 214), anchor='mm')
    os.makedirs('cards', exist_ok=True); out = 'cards/%02d-%s.png' % (d['number'], name); im.convert('RGB').save(out); print(out, '%.1f pixels per metre; animal %d px = %.2f m long, %.2f m to its highest point; man %d px = %.2f m' % (ppm, b.width, b.width / ppm, tall, m.height, m.height / ppm))


if __name__ == '__main__':
    os.makedirs('cut', exist_ok=True); what, name = sys.argv[1:3]
    if what == 'card': card(name, sys.argv[3] if len(sys.argv) > 3 else json.load(open('dinos.json'))[name]['seed'])
    elif name == 'man':
        for s in (1, 2, 3): im = paint(MAN, 832, 1344, s); im.save('cut/man_%d.png' % s); print(s, im.size)
    elif name == 'land':
        for s in (1, 2, 3): paint(LAND, 1536, 1152, s, False).save('cut/land_%d.png' % s)
    else:
        import painters
        d = json.load(open('dinos.json'))[name]; seeds = [int(x) for x in sys.argv[3].split(',')] if len(sys.argv) > 3 else [1, 2, 3, 4]; pics = []
        for s in seeds: im = painters.paint('krea', LOOK.format(side='right', text=d['look']), s, size=d.get('canvas', (2304, 1088)), cut=True)[0]; im.save('cut/%s_%d.png' % (name, s)); pics.append(im); print('%s seed %d:' % (name, s), painters.measure(im))
        sheet = Image.new('RGB', (1500, 20 + 620 * ((len(pics) + 1) // 2)), (225, 228, 228)); dr = ImageDraw.Draw(sheet)
        for i, p in enumerate(pics): p = p.copy(); p.thumbnail((730, 580)); sheet.paste(p, (i % 2 * 750 + 10, i // 2 * 620 + 40), p); dr.text((i % 2 * 750 + 12, i // 2 * 620 + 8), 'Number %d' % seeds[i], font=font(24), fill='black')
        sheet.save('cut/sheet_%s.png' % name)
