"""Four feathered raptors to choose from. Z-Image Turbo (Apache-2.0) on the ComfyUI server. Writes four/NAME_SEED.png"""
import json, os, sys, time, urllib.parse as q, urllib.request as u
os.chdir(os.path.dirname(os.path.abspath(__file__))); sys.path.insert(0, '../../tools/characters')
from PIL import Image
from from_picture import get
FRAME = ("Game creature concept sheet, plain light grey studio background, soft even light. Exactly one raptor dinosaur, full body in exact side view facing left, head held straight forward, completely visible from snout to tail tip, "
         "standing on two strong legs with a large curved claw on each foot. Semi-realistic 3D game render, scientifically accurate feathered dromaeosaur. The whole neck, body, thighs and tail are covered in a thick coat of soft layered overlapping feathers, clearly visible individual feathers. "
         "Long wing feathers on both arms, folded slightly away from the body, and a fan of long feathers at the end of the long level tail. The snout, shins, feet and claws are bare scaly skin. Mouth closed. A large wide open round bright eye with a black pupil, alert look. {0} No text.")
SETS = {
    '1_teal': "Deep teal feathers with coral orange stripes, a tall swept-back coral orange feather crest on the head, coral-tipped wing and tail feathers, bright orange eye.",
    '2_hawk': "Coloring of a hawk: warm brown back feathers with dark bars, cream speckled chest and belly, rust-red tail fan with dark bands, small brown feather crest, bright golden yellow eye.",
    '3_tropical': "Coloring of a tropical macaw: vivid royal blue back and wings, golden yellow chest and throat, turquoise neck, long blue and yellow tail feathers, a small blue feather crest, bright pale yellow eye.",
    '4_raven': "Glossy raven black feathers with violet and blue sheen, a bright crimson red bare head and red feathered neck ruff, black wing feathers with crimson tips, black tail fan with crimson tips, bright amber eye.",
}
os.makedirs('four', exist_ok=True); jobs = []; n = lambda kind, **i: {'class_type': kind, 'inputs': i}; seeds = [int(x) for x in sys.argv[1].split(',')] if len(sys.argv) > 1 else [101, 202, 303]
for name, detail in SETS.items():
    for seed in seeds:
        g = {'1': n('UnetLoaderGGUF', unet_name='z_image_turbo-Q8_0.gguf'), '2': n('CLIPLoader', clip_name='qwen_3_4b.safetensors', type='lumina2'), '3': n('VAELoader', vae_name='z-image-ae.safetensors'),
             '4': n('CLIPTextEncode', clip=['2', 0], text=FRAME.format(detail)), '5': n('CLIPTextEncode', clip=['2', 0], text='text, extra legs, blurry'), '6': n('EmptyLatentImage', width=1344, height=832, batch_size=1),
             '7': n('KSampler', model=['1', 0], positive=['4', 0], negative=['5', 0], latent_image=['6', 0], seed=seed, steps=10, cfg=1.0, sampler_name='euler', scheduler='simple', denoise=1.0),
             '8': n('VAEDecode', samples=['7', 0], vae=['3', 0]), '9': n('SaveImage', images=['8', 0], filename_prefix='dino_characters/four')}
        jobs.append(('four/%s_%d.png' % (name, seed), json.load(get('/prompt', data=json.dumps({'prompt': g}).encode(), headers={'Content-Type': 'application/json'}))['prompt_id']))
t0 = time.time()
for path, pid in jobs:
    while not (d := json.load(get('/history/' + pid)).get(pid)):
        if time.time() - t0 > 560: sys.exit('too slow')
        time.sleep(2)
    if d['status']['status_str'] != 'success': print(path, 'FAILED', str(d['status'])[:300]); continue
    im = d['outputs']['9']['images'][0]; open(path, 'wb').write(get('/view?' + q.urlencode({'filename': im['filename'], 'subfolder': im['subfolder'], 'type': 'output'})).read())
w, h = 896, 555
for name in SETS:
    files = [p for p, _ in jobs if name in p and os.path.exists(p)]; s = Image.new('RGB', (w * len(files), h)); [s.paste(Image.open(p).convert('RGB').resize((w, h)), (i * w, 0)) for i, p in enumerate(files)]; s.save('four/sheet_%s.png' % name)
print('%d pictures in %.0f s' % (len(jobs), time.time() - t0))
