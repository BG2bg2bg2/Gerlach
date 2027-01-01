"""Concept pictures for choosing the art style. Z-Image Turbo (Apache-2.0) on the ComfyUI server."""
import os, json,time,urllib.request as u,urllib.parse as q
B = os.environ.get('COMFYUI') or (open(os.path.expanduser('~/games/tools/comfyui.txt')).read().strip() if os.path.exists(os.path.expanduser('~/games/tools/comfyui.txt')) else 'http://127.0.0.1:8188')  # the picture server
LOOKS={
 'A_painted':("Stylized hand-painted 3D adventure game screenshot. Soft painterly textures with visible brush strokes, chunky rounded simple shapes, slightly exaggerated proportions, warm golden sunlight, rich saturated colors, gentle colored shadows.","hand-painted stylized 3D game character art, chunky shapes, painterly textures"),
 'B_vivid':("Semi-realistic science-fiction exploration game screenshot. Natural proportions, detailed but clean materials, vivid slightly alien colors, teal sea and orange-pink sky, a huge ringed planet faint in the sky, atmospheric haze, soft volumetric sunlight, crisp modern real-time 3D rendering.","semi-realistic 3D game character render, natural proportions, clean detailed materials, vivid colors"),
 'C_lowpoly':("Low-poly 3D game screenshot. Clean flat-shaded facets, visible triangles, simple geometric trees and rocks, no surface texture, bright cheerful palette, soft ambient light, crisp minimal shapes, elegant and cozy.","low-poly 3D game character render, flat-shaded triangular facets, no textures, clean simple geometry"),
}
SCENES={
 'world':(1344,768,"{s} Wide view of a wild prehistoric beach: pale sand, clear shallow water, tall tree ferns and conifers, large grey boulders and one rock with copper colored lumps, green hills behind. In the foreground, seen from behind, a survivor in simple brown animal hide clothing holds a wooden spear with a stone tip. Further away on the grass stands one feathered raptor dinosaur looking at him. No text, no interface."),
 'pair':(1344,768,"{c}. Two full-body figures side by side on a plain light grey studio background, both completely visible from head to feet: on the left a male survivor with short messy dark hair in a simple brown animal hide tunic and leather wraps, standing and holding a wooden spear with a stone tip; on the right one raptor dinosaur in side view, standing on two legs, small clawed arms, long stiff tail, a short feather crest and striped rust and cream coloring. No text."),
}
NEG="text, watermark, logo, user interface, extra legs, extra heads, extra limbs, two tails, deformed, blurry"
def post(p,d):
    return json.load(u.urlopen(u.Request(B+p,json.dumps(d).encode(),{'Content-Type':'application/json'}),timeout=30))
jobs=[]
for look,(s,c) in LOOKS.items():
    for scene,(w,h,t) in SCENES.items():
        for seed in (11,22,33):
            name=f'{look}_{scene}_{seed}'
            g={'1':{'class_type':'UnetLoaderGGUF','inputs':{'unet_name':'z_image_turbo-Q8_0.gguf'}},
               '2':{'class_type':'CLIPLoader','inputs':{'clip_name':'qwen_3_4b.safetensors','type':'lumina2'}},
               '3':{'class_type':'VAELoader','inputs':{'vae_name':'z-image-ae.safetensors'}},
               '4':{'class_type':'CLIPTextEncode','inputs':{'clip':['2',0],'text':t.format(s=s,c=c)}},
               '5':{'class_type':'CLIPTextEncode','inputs':{'clip':['2',0],'text':NEG}},
               '6':{'class_type':'EmptyLatentImage','inputs':{'width':w,'height':h,'batch_size':1}},
               '7':{'class_type':'KSampler','inputs':{'model':['1',0],'positive':['4',0],'negative':['5',0],'latent_image':['6',0],'seed':seed,'steps':8,'cfg':1.0,'sampler_name':'euler','scheduler':'simple','denoise':1.0}},
               '8':{'class_type':'VAEDecode','inputs':{'samples':['7',0],'vae':['3',0]}},
               '9':{'class_type':'SaveImage','inputs':{'images':['8',0],'filename_prefix':'dino_looks/'+name}}}
            jobs.append((name,post('/prompt',{'prompt':g})['prompt_id']))
t0=time.time()
for name,pid in jobs:
    while True:
        d=json.load(u.urlopen(B+'/history/'+pid,timeout=30)).get(pid)
        if d: break
        if time.time()-t0>560: raise SystemExit('too slow, waiting for '+name)
        time.sleep(2)
    if d['status']['status_str']!='success': print(name,'FAILED',str(d['status'])[:300]); continue
    im=d['outputs']['9']['images'][0]
    open(name+'.png','wb').write(u.urlopen(B+'/view?'+q.urlencode({'filename':im['filename'],'subfolder':im['subfolder'],'type':'output'}),timeout=60).read())
print('done in %.0f s'%(time.time()-t0))
