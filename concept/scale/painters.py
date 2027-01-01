"""The picture models on the ComfyUI server behind one function, and a contest between them.
usage: painters.py contest NAME MODEL[,MODEL] [seeds]     paints the animal NAME from dinos.json with each model, writes cut/contest_MODEL_SEED.png
Licenses are in docs/LICENSES.md. Only use models whose pictures may be sold."""
import io, json, os, sys, time, urllib.parse as q
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../../tools/characters')
from from_picture import get, upload
n = lambda kind, **i: {'class_type': kind, 'inputs': i}
BAD = 'low quality, blurry, deformed, extra limbs, missing limbs, merged legs, cropped, cut off tail, text, watermark, cartoon, plastic toy, oversaturated'


def zimage(text, w, h, seed, **o):
    return {'1': n('UnetLoaderGGUF', unet_name='z_image_turbo-Q8_0.gguf'), '2': n('CLIPLoader', clip_name='qwen_3_4b.safetensors', type='lumina2'), 'vae': n('VAELoader', vae_name='z-image-ae.safetensors'), '4': n('CLIPTextEncode', clip=['2', 0], text=text), '5': n('CLIPTextEncode', clip=['2', 0], text='text'), '6': n('EmptyLatentImage', width=w, height=h, batch_size=1),
            's': n('KSampler', model=['1', 0], positive=['4', 0], negative=['5', 0], latent_image=['6', 0], seed=seed, steps=o.get('steps', 10), cfg=1.0, sampler_name='euler', scheduler='simple', denoise=1.0), 'pic': n('VAEDecode', samples=['s', 0], vae=['vae', 0])}


def krea(text, w, h, seed, **o):
    return {'1': n('UnetLoaderGGUF', unet_name='Krea-2-Turbo-Q4_K_M-4.93bpw.gguf'), '2': n('CLIPLoader', clip_name='qwen3vl_4b_fp8_scaled.safetensors', type='krea2'), 'vae': n('VAELoader', vae_name='qwen_image_vae.safetensors'), '4': n('CLIPTextEncode', clip=['2', 0], text=text), '5': n('CLIPTextEncode', clip=['2', 0], text=BAD + ', glitch, scanlines, black and white'), '6': n('EmptyLatentImage', width=w, height=h, batch_size=1),
            's': n('KSampler', model=['1', 0], positive=['4', 0], negative=['5', 0], latent_image=['6', 0], seed=seed, steps=o.get('steps', 8), cfg=o.get('cfg', 1.3), sampler_name='euler', scheduler='simple', denoise=1.0), 'pic': n('VAEDecode', samples=['s', 0], vae=['vae', 0])}


def qwen(text, w, h, seed, **o):
    return {'1': n('UnetLoaderGGUF', unet_name='qwen-image-2512-Q4_K_M.gguf'), 'shift': n('ModelSamplingAuraFlow', model=['1', 0], shift=3.1), '2': n('CLIPLoader', clip_name='qwen_2.5_vl_7b_fp8_scaled.safetensors', type='qwen_image'), 'vae': n('VAELoader', vae_name='qwen_image_vae.safetensors'), '4': n('CLIPTextEncode', clip=['2', 0], text=text), '5': n('CLIPTextEncode', clip=['2', 0], text=BAD), '6': n('EmptySD3LatentImage', width=w, height=h, batch_size=1),
            's': n('KSampler', model=['shift', 0], positive=['4', 0], negative=['5', 0], latent_image=['6', 0], seed=seed, steps=o.get('steps', 30), cfg=o.get('cfg', 4.0), sampler_name='euler', scheduler='simple', denoise=1.0), 'pic': n('VAEDecode', samples=['s', 0], vae=['vae', 0])}


def hidream(text, w, h, seed, **o):
    return {'1': n('CheckpointLoaderSimple', ckpt_name='hidream_o1_image_fp8_scaled.safetensors'), 'a': n('ModelNoiseScale', model=['1', 0], noise_scale=8.0), 'b': n('HiDreamO1PatchSeamSmoothing', model=['a', 0], start_percent=.8, end_percent=1.0, pattern='single_shift', passes='ramp_2_4', blend='median', strength=1.0), '4': n('CLIPTextEncode', clip=['1', 1], text=text), '5': n('CLIPTextEncode', clip=['1', 1], text=BAD), '6': n('EmptyHiDreamO1LatentImage', width=w, height=h, batch_size=1),
            'sig': n('BasicScheduler', model=['b', 0], scheduler='normal', steps=o.get('steps', 40), denoise=1.0), 'how': n('KSamplerSelect', sampler_name='dpmpp_2m_sde_gpu'), 's': n('SamplerCustom', model=['b', 0], add_noise=True, noise_seed=seed, cfg=o.get('cfg', 5.0), positive=['4', 0], negative=['5', 0], sampler=['how', 0], sigmas=['sig', 0], latent_image=['6', 0]), 'pic': n('VAEDecode', samples=['s', 0], vae=['1', 2])}


MODELS = {'zimage': (zimage, 1664, 704), 'krea': (krea, 1664, 704), 'qwen': (qwen, 1664, 928), 'hidream': (hidream, 2432, 1120)}


def paint(model, text, seed, size=None, cut=False, over=None, keep=.35, **o):
    """Returns the picture and how many seconds the server worked on it (waiting for others is not counted).
    With cut, the picture comes back cropped to the animal, with everything else transparent.
    With over (a picture file) it paints over that picture: keep .35 changes the skin and leaves the shape alone, .6 changes the shape too."""
    make, w, h = MODELS[model]; w, h = size or (w, h); g = make(text, w, h, seed, **o); g['save'] = n('SaveImage', images=['pic', 0], filename_prefix='dino_scale/' + model)
    if over: g.update(old=n('LoadImage', image=upload(Image.open(over).convert('RGB'), 'paint_over_%s_%d.png' % (model, seed))), big=n('ImageScale', image=['old', 0], upscale_method='lanczos', width=w, height=h, crop='disabled')); g['6'] = n('VAEEncode', pixels=['big', 0], vae=['vae', 0]); g['s']['inputs']['denoise'] = keep
    if cut: g.update(bgm=n('LoadBackgroundRemovalModel', bg_removal_name='birefnet.safetensors'), mask=n('RemoveBackground', bg_removal_model=['bgm', 0], image=['pic', 0]), grey=n('MaskToImage', mask=['mask', 0]), cut=n('SaveImage', images=['grey', 0], filename_prefix='dino_scale/cut'))
    try: pid = json.load(get('/prompt', data=json.dumps({'prompt': g}).encode(), headers={'Content-Type': 'application/json'}))['prompt_id']
    except Exception as e: sys.exit('refused: ' + (e.read().decode()[:900] if hasattr(e, 'read') else str(e)))
    t0 = time.time()
    while not (d := json.load(get('/history/' + pid)).get(pid)):
        if time.time() - t0 > 2400: sys.exit('too slow')
        time.sleep(3)
    if d['status']['status_str'] != 'success': sys.exit('FAILED ' + str([m[1].get('exception_message') for m in d['status']['messages'] if m[0] == 'execution_error'])[:900])
    t = {m[0]: m[1]['timestamp'] / 1000 for m in d['status']['messages']}; sec = t['execution_success'] - t['execution_start']
    def load(node): v = d['outputs'][node]['images'][0]; return Image.open(io.BytesIO(get('/view?' + q.urlencode({'filename': v['filename'], 'subfolder': v['subfolder'], 'type': 'output'})).read()))
    im = load('save').convert('RGB')
    if cut: m = np.asarray(load('cut').convert('L').resize(im.size)); im.putalpha(Image.fromarray(m)); y, x = np.nonzero(m > 100); im = im.crop((x.min(), y.min(), x.max() + 1, y.max() + 1))
    return im, sec


def measure(im):
    """Facts about a cut-out animal that faces right: how long the tail is (as a share of the whole), how high it stands and where feet touch the ground."""
    a = np.asarray(im)[..., 3] > 128; h, w = a.shape; low = np.array([h - 1 - np.argmax(c[::-1]) if c.any() else 0 for c in a.T]) / h  # lowest point per column, 1 = ground
    leg = np.nonzero(low > .82)[0]; first = leg[0] / w if len(leg) else 0; x = np.nonzero(low > .93)[0] / w; feet = []
    for v in x:
        if feet and v - feet[-1][1] < .012: feet[-1][1] = v
        else: feet.append([v, v])
    feet = [f for f in feet if f[1] - f[0] > .008]; return {'tail': round(float(first), 2), 'height': round(h / w, 2), 'feet': [round(float(a + b) / 2, 2) for a, b in feet]}


if __name__ == '__main__':
    from scale_card import LOOK
    what, name, models = sys.argv[1:4]; seeds = [int(s) for s in sys.argv[4].split(',')] if len(sys.argv) > 4 else [1, 2]; text = LOOK.format(side='right', text=json.load(open(HERE + '/dinos.json'))[name]['look'])
    for m in models.split(','):
        for s in seeds: im, sec = paint(m, text, s); im.save(HERE + '/cut/contest_%s_%d.png' % (m, s)); print(m, 'seed', s, im.size, '%d s' % sec, flush=True)
