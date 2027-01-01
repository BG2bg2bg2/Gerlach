"""Suchomimus, the boss of world 1: first one body with the right anatomy, then four color designs painted over that same body.
Z-Image Turbo (Apache-2.0) on the ComfyUI server.
usage: four_suchomimus.py body SEED,SEED,...            writes suchomimus/body_SEED.png
       four_suchomimus.py colors BODY.png [STRENGTH] [SEEDS]   writes suchomimus/NAME_SEED.png"""
import json, os, sys, time, urllib.parse as q, urllib.request as u
os.chdir(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, '../../tools/characters')
from PIL import Image
from from_picture import get, upload

# After Sereno and others 1998, see worlds/early_cretaceous/DINOSAURS.md. James: like a Spinosaurus without the sail. What makes the animal special comes first, or the painter draws an ordinary big theropod.
SHAPE = ("A dinosaur with the head of a gharial crocodile: Suchomimus, a spinosaurid like Baryonyx. The snout is extremely long, thin, low and flat like a gharial or slender-snouted crocodile, three times longer than it is high, "
         "with a small rounded bulge at the tip, jaws closed, thin interlocking crocodile teeth along the jaw line. The back is smooth and muscular, with only a slight low fleshy ridge above the hips. "
         "Big muscular arms hanging down free from the body, each hand has one enormous curved hook claw on the thumb, as long as a sickle, hands held above the ground. ")
POSE = ("Two strong separate hind legs with three-toed feet, one a little in front of the other, back horizontal, long heavy level tail. Pebbly scaly skin, no feathers. {0} "
        "Exact side view facing left, head straight forward, the whole animal from snout to tail tip inside the picture, plain light grey studio background, soft even light, wide open eye, semi-realistic 3D game creature render. No text.")
COLORS = {
    '1_river': "Coloring of a river crocodile: grey green back with darker mottling, sandy yellow belly, rust red stripe along the top of the back, amber eye.",
    '2_ember': "Charcoal black skin with glowing ember orange cracks between the scales along the back, neck and flanks, dark red throat, bright orange eye.",
    '3_deep': "Deep ocean blue back fading to a pale silver belly, turquoise stripes and rows of small glowing cyan spots along the flanks, neck and back, bright cyan eye.",
    '4_crimson': "Dark slate grey body with a pale bone colored belly, vivid crimson red bars across the back and tail, crimson red markings on the snout and around the eye, bright yellow eye.",
}


# Dark and light end of the skin. The body gets these colors before it is repainted, or the olive of the first picture stays.
TINT = {'1_river': None, '2_ember': ((8, 7, 8), (74, 62, 60)), '3_deep': ((8, 26, 66), (150, 185, 205)), '4_crimson': ((22, 25, 31), (176, 168, 156))}


def tint(body, name):
    """Gives the animal new base colors. Light and shadow stay."""
    import numpy as np
    from PIL import ImageFilter
    if not TINT[name]: return body
    a = np.asarray(body).astype(float); back = np.median(a[:40].reshape(-1, 3), 0); m = Image.fromarray(((np.abs(a - back).sum(2) > 60) * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5)).filter(ImageFilter.GaussianBlur(1.5)); m = np.asarray(m)[..., None] / 255
    g = a.mean(2, keepdims=True); on = g[m[..., 0] > .9]; lo, hi = np.quantile(on, [.03, .97]); t = np.clip((g - lo) / (hi - lo), 0, 1); dark, light = (np.array(c, float) for c in TINT[name])
    return Image.fromarray(np.clip(a * (1 - m) + (dark + (light - dark) * t) * m, 0, 255).astype(np.uint8))


def graph(text, seed, start=None, strength=1.0):
    n = lambda kind, **i: {'class_type': kind, 'inputs': i}
    g = {'1': n('UnetLoaderGGUF', unet_name='z_image_turbo-Q8_0.gguf'), '2': n('CLIPLoader', clip_name='qwen_3_4b.safetensors', type='lumina2'), '3': n('VAELoader', vae_name='z-image-ae.safetensors'),
         '4': n('CLIPTextEncode', clip=['2', 0], text=text), '5': n('CLIPTextEncode', clip=['2', 0], text='text, extra legs, blurry'), '6': n('EmptyLatentImage', width=1536, height=768, batch_size=1),
         '7': n('KSampler', model=['1', 0], positive=['4', 0], negative=['5', 0], latent_image=['6', 0], seed=seed, steps=10, cfg=1.0, sampler_name='euler', scheduler='simple', denoise=strength),
         '8': n('VAEDecode', samples=['7', 0], vae=['3', 0]), '9': n('SaveImage', images=['8', 0], filename_prefix='dino_characters/suchomimus')}
    if start:
        g['10'] = n('LoadImage', image=start); g['6'] = n('VAEEncode', pixels=['10', 0], vae=['3', 0])
    return g


def run(jobs):
    """jobs: list of (path, graph)"""
    os.makedirs('suchomimus', exist_ok=True); t0 = time.time()
    sent = [(path, json.load(get('/prompt', data=json.dumps({'prompt': g}).encode(), headers={'Content-Type': 'application/json'}))['prompt_id']) for path, g in jobs]
    for path, pid in sent:
        while not (d := json.load(get('/history/' + pid)).get(pid)):
            if time.time() - t0 > 560: sys.exit('too slow')
            time.sleep(2)
        if d['status']['status_str'] != 'success':
            print(path, 'FAILED', str(d['status'])[:300]); continue
        im = d['outputs']['9']['images'][0]
        open(path, 'wb').write(get('/view?' + q.urlencode({'filename': im['filename'], 'subfolder': im['subfolder'], 'type': 'output'})).read())
    print('%d pictures in %.0f s' % (len(sent), time.time() - t0))


if __name__ == '__main__':
    if sys.argv[1] == 'body':
        run([('suchomimus/body_%s.png' % s, graph(SHAPE + POSE.format("Grey green back with darker mottling, sandy yellow belly, amber eye."), int(s))) for s in sys.argv[2].split(',')])
    else:
        body = Image.open(sys.argv[2]).convert('RGB').resize((1536, 768), Image.LANCZOS); start = {name: upload(tint(body, name), 'dino_suchomimus_%s.png' % name) for name in COLORS}; strength = float(sys.argv[3]) if len(sys.argv) > 3 else .6
        run([('suchomimus/%s_%s.png' % (name, s), graph(SHAPE + POSE.format(text), int(s), start[name], strength)) for name, text in COLORS.items() for s in (sys.argv[4].split(',') if len(sys.argv) > 4 else ['11', '22'])])
