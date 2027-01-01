"""Concept pictures for choosing the characters and the raptor. Z-Image Turbo (Apache-2.0) on the ComfyUI server.
usage: make.py [name filter]"""
import json, os, sys, time, urllib.request as u, urllib.parse as q
os.chdir(os.path.dirname(os.path.abspath(__file__)))
B = os.environ.get('COMFYUI') or (open(os.path.expanduser('~/games/tools/comfyui.txt')).read().strip() if os.path.exists(os.path.expanduser('~/games/tools/comfyui.txt')) else 'http://127.0.0.1:8188')  # the picture server
PAIR = ("Game character concept sheet, plain light grey studio background, soft even light. Exactly two adults standing side by side with a gap between them, "
        "facing the viewer, both completely visible from head to feet, relaxed standing pose with arms slightly away from the body, empty hands: "
        "a man on the left and a woman on the right. {0} No text.")
BEAST = ("Game creature concept sheet, plain light grey studio background, soft even light. Exactly one raptor dinosaur, full body in side view facing left, "
         "completely visible from snout to tail tip, standing on two strong legs with a large curved claw on each foot, two small clawed arms, long stiff tail held level. {0} No text.")
SETS = {
    'people_1_natural': (PAIR, "Semi-realistic 3D game render with natural proportions and detailed clean materials. Both are castaway survivors in their late twenties. He has short messy dark hair and light stubble, she has shoulder-length dark brown hair tied back loosely. Both wear simple brown animal hide: he a sleeveless tunic with a rope belt, she a sleeveless hide top and a knee-length hide skirt, both with leather wraps on forearms and feet."),
    'people_2_heroic': (PAIR, "Stylized 3D adventure game render with slightly exaggerated heroic proportions, big expressive faces, strong clean shapes, smooth materials and vivid colors. Both are adventurers in their late twenties. He is broad with swept-back auburn hair and a short beard, she is athletic with a thick red-brown braid. Both wear fitted layered hide and fur clothing with a fur collar, wide leather belts with pouches, hide trousers and tall fur boots."),
    'people_3_tribal': (PAIR, "Semi-realistic 3D game render, vivid colors. Both are fierce dinosaur hunters around thirty with warm brown skin and teal war paint on face and arms. He has black hair in short dreadlocks, she has long black hair with small braids. Both wear armor made of scaly teal and rust dinosaur leather, bone and claw necklaces, coral and teal feathers on the shoulders, scaly leather trousers and wrapped boots."),
    'people_4_starfarer': (PAIR, "Semi-realistic science-fiction 3D game render, clean detailed materials. Both are crashed space travellers in their late twenties. He has short dark hair, she has a chin-length dark bob. Both wear worn and torn off-white and teal space jumpsuits with the sleeves ripped off, patched with brown animal hide and rope, one hide shoulder pad, sturdy boots, and a small glowing cyan device on the left wrist."),
    'raptor_1_feathered': (BEAST, "Semi-realistic 3D game render. Lean natural raptor covered in short feathers, striped rust and cream coloring, a small feather crest on the head, feathered forearms and a feather fan at the tail tip, amber eyes."),
    'raptor_2_scaly': (BEAST, "Semi-realistic 3D game render. Classic muscular raptor with bare scaly skin and no feathers, dark green back with black tiger stripes and a pale tan belly, a strong jaw with visible teeth, yellow eyes with slit pupils."),
    'raptor_3_alien': (BEAST, "Semi-realistic science-fiction 3D game render. Vivid alien raptor with smooth deep teal skin, coral orange stripes and throat, a tall coral sail-like crest on the head, thin glowing cyan spots along its side, bright orange eyes."),
    'raptor_4_brute': (BEAST, "Stylized 3D adventure game render, strong exaggerated shapes. Heavy brutish raptor with an oversized head, thick neck and huge foot claws, charcoal purple skin, bony spikes along the spine, crimson markings around the eyes, a scarred snout."),
}
NEG = "text, watermark, logo, extra legs, extra heads, extra limbs, two tails, deformed, blurry, cropped"

def get(path, **kw): return u.urlopen(u.Request(B + path, **kw), timeout=60)

jobs = []
for name, (frame, detail) in SETS.items():
    if len(sys.argv) > 1 and sys.argv[1] not in name:
        continue
    for seed in (101, 202, 303):
        w, h = (1152, 1152) if name.startswith('people') else (1344, 832)
        g = {'1': {'class_type': 'UnetLoaderGGUF', 'inputs': {'unet_name': 'z_image_turbo-Q8_0.gguf'}},
             '2': {'class_type': 'CLIPLoader', 'inputs': {'clip_name': 'qwen_3_4b.safetensors', 'type': 'lumina2'}},
             '3': {'class_type': 'VAELoader', 'inputs': {'vae_name': 'z-image-ae.safetensors'}},
             '4': {'class_type': 'CLIPTextEncode', 'inputs': {'clip': ['2', 0], 'text': frame.format(detail)}},
             '5': {'class_type': 'CLIPTextEncode', 'inputs': {'clip': ['2', 0], 'text': NEG}},
             '6': {'class_type': 'EmptyLatentImage', 'inputs': {'width': w, 'height': h, 'batch_size': 1}},
             '7': {'class_type': 'KSampler', 'inputs': {'model': ['1', 0], 'positive': ['4', 0], 'negative': ['5', 0], 'latent_image': ['6', 0], 'seed': seed, 'steps': 8, 'cfg': 1.0, 'sampler_name': 'euler', 'scheduler': 'simple', 'denoise': 1.0}},
             '8': {'class_type': 'VAEDecode', 'inputs': {'samples': ['7', 0], 'vae': ['3', 0]}},
             '9': {'class_type': 'SaveImage', 'inputs': {'images': ['8', 0], 'filename_prefix': 'dino_characters/' + name}}}
        r = json.load(get('/prompt', data=json.dumps({'prompt': g}).encode(), headers={'Content-Type': 'application/json'}))
        jobs.append(('%s_%d' % (name, seed), r['prompt_id']))
t0 = time.time()
for name, pid in jobs:
    while True:
        d = json.load(get('/history/' + pid)).get(pid)
        if d: break
        if time.time() - t0 > 560: sys.exit('too slow, waiting for ' + name)
        time.sleep(2)
    if d['status']['status_str'] != 'success':
        print(name, 'FAILED', str(d['status'])[:300]); continue
    im = d['outputs']['9']['images'][0]
    open(name + '.png', 'wb').write(get('/view?' + q.urlencode({'filename': im['filename'], 'subfolder': im['subfolder'], 'type': 'output'})).read())
print('%d pictures in %.0f s' % (len(jobs), time.time() - t0))
