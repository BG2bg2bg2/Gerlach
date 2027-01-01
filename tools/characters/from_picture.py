"""Turns a picture into a textured 3D model with TRELLIS.2 (MIT) on the ComfyUI server.
usage: from_picture.py PICTURE OUT.glb [seed] [faces] [detail 1024-1536] [left|right|all]"""
import io, json, os, sys, time, urllib.parse as q, urllib.request as u, uuid
from PIL import Image
B = os.environ.get('COMFYUI') or (open(os.path.expanduser('~/games/tools/comfyui.txt')).read().strip() if os.path.exists(os.path.expanduser('~/games/tools/comfyui.txt')) else 'http://127.0.0.1:8188')  # the picture server


def get(path, **kw):
    return u.urlopen(u.Request(B + path, **kw), timeout=120)


def upload(im, name):
    f = io.BytesIO(); im.save(f, 'PNG'); mark = uuid.uuid4().hex
    body = ('--%s\r\nContent-Disposition: form-data; name="image"; filename="%s"\r\nContent-Type: image/png\r\n\r\n' % (mark, name)).encode() + f.getvalue()
    body += ('\r\n--%s\r\nContent-Disposition: form-data; name="overwrite"\r\n\r\ntrue\r\n--%s--\r\n' % (mark, mark)).encode()
    return json.load(get('/upload/image', data=body, headers={'Content-Type': 'multipart/form-data; boundary=' + mark}))['name']


def graph(image, seed, faces, detail, prefix, texture=2048):
    n = lambda kind, **i: {'class_type': kind, 'inputs': i}
    return {
        'img': n('LoadImage', image=image), 'bgm': n('LoadBackgroundRemovalModel', bg_removal_name='birefnet.safetensors'),
        'mask': n('RemoveBackground', bg_removal_model=['bgm', 0], image=['img', 0]),
        'crop': n('ImageCropToMask', images=['img', 0], masks=['mask', 0], width=1024, height=1024, pad_factor=1.0, padding=0, background='#000000'),
        'see': n('SaveImage', images=['crop', 0], filename_prefix=prefix + '_input'),
        'dino': n('CLIPVisionLoader', clip_name='dino_v3_vit_l.safetensors'), 'cond': n('Trellis2Conditioning', clip_vision_model=['dino', 0], image=['crop', 0]),
        'unet': n('UNETLoader', unet_name='trellis_2_int8_convrot.safetensors', weight_dtype='default'),
        'svae': n('VAELoader', vae_name='trellis_2_shape_vae_bf16.safetensors'), 'tvae': n('VAELoader', vae_name='trellis_2_texture_vae_bf16.safetensors'),
        # Rough structure
        'm1a': n('CFGOverride', model=['unet', 0], cfg=1.0, start_percent=0.667, end_percent=1.0), 'm1b': n('RescaleCFG', model=['m1a', 0], multiplier=0.7), 'm1': n('ModelSamplingSD3', model=['m1b', 0], shift=5.0),
        'l1': n('EmptyTrellis2LatentStructure', batch_size=1),
        's1': n('KSampler', model=['m1', 0], positive=['cond', 0], negative=['cond', 1], latent_image=['l1', 0], seed=seed, steps=12, cfg=7.5, sampler_name='euler', scheduler='normal', denoise=1.0),
        'v1': n('VaeDecodeStructureTrellis2', samples=['s1', 0], vae=['svae', 0], resolution='32'),
        # Shape, first coarse and then fine
        'm2a': n('CFGOverride', model=['unet', 0], cfg=1.0, start_percent=0.769, end_percent=1.0), 'm2': n('RescaleCFG', model=['m2a', 0], multiplier=0.5),
        'c2': n('Trellis2ShapeStage', positive=['cond', 0], negative=['cond', 1], voxel=['v1', 0]),
        's2': n('KSampler', model=['m2', 0], positive=['c2', 0], negative=['c2', 1], latent_image=['c2', 2], seed=seed + 1, steps=20, cfg=7.5, sampler_name='euler', scheduler='normal', denoise=1.0),
        'c3': n('Trellis2UpsampleStage', positive=['c2', 0], negative=['c2', 1], shape_latent=['s2', 0], vae=['svae', 0], target_resolution=detail),
        's3': n('KSampler', model=['m2', 0], positive=['c3', 0], negative=['c3', 1], latent_image=['c3', 2], seed=seed + 1, steps=12, cfg=7.5, sampler_name='euler', scheduler='simple', denoise=1.0),
        'shape': n('VaeDecodeShapeTrellis', samples=['s3', 0], vae=['svae', 0]),
        # Colors
        'c4': n('Trellis2TextureStage', positive=['c3', 0], negative=['c3', 1], shape_latent=['s3', 0]),
        's4': n('KSampler', model=['unet', 0], positive=['c4', 0], negative=['c4', 1], latent_image=['c4', 2], seed=seed + 2, steps=12, cfg=1.0, sampler_name='euler', scheduler='normal', denoise=1.0),
        'color': n('VaeDecodeTextureTrellis', samples=['s4', 0], vae=['tvae', 0], shape_subdivides=['shape', 1]),
        # One closed surface, few triangles, unfolded, with the details baked into pictures
        'solid': n('RemeshMesh', **{'mesh': ['shape', 0], 'resolution': 768, 'sign_mode': 'solid', 'band': 1.0, 'project_back': 0.0, 'fix_poles': False, 'smooth_iters': 20, 'drop_small_components': 0.01, 'precluster_max_verts': 20000000}),
        'few': n('DecimateMesh', mesh=['solid', 0], target_face_count=faces, placement_mode='qem'), 'soft': n('MeshSmoothNormals', mesh=['few', 0], crease_angle=180.0),
        'uv': n('UnwrapMesh', mesh=['soft', 0], segmenter='adaptive', resolution=texture, padding=4, weld_distance=0.0002),
        'bake': n('BakeTextureFromVoxel', mesh=['uv', 0], voxel_colors=['color', 0], texture_size=texture, reference_mesh=['shape', 0]),
        'normal': n('BakeNormalMapFromMesh', low_poly=['uv', 0], high_poly=['solid', 0], resolution=texture, cage_distance=0.03, ignore_backfaces=True),
        'ao': n('BakeAmbientOcclusion', low_poly=['uv', 0], high_poly=['solid', 0], resolution=1024),
        'done': n('ApplyTextureToMesh', mesh=['uv', 0], base_color=['bake', 0], metallic=['bake', 1], roughness=['bake', 2], occlusion=['ao', 0], normal_map=['normal', 0]),
        'save': n('SaveGLB', mesh=['done', 0], filename_prefix=prefix),
    }


def fill_defaults(g):
    """Gives every setting that is not mentioned its default, also the ones that belong to a chosen mode."""
    info = json.load(get('/object_info'))
    for node in g.values():
        spec = info[node['class_type']]['input']
        for part in ('required', 'optional'):
            for key, want in spec.get(part, {}).items():
                more = want[1] if len(want) > 1 else {}
                if key not in node['inputs'] and 'default' in more:
                    node['inputs'][key] = more['default']
                for option in (more.get('options') or []) if 'DYNAMICCOMBO' in str(want[0]) else []:
                    if option['key'] == node['inputs'].get(key):
                        for sub, w in {**option['inputs'].get('required', {}), **option['inputs'].get('optional', {})}.items():
                            node['inputs'].setdefault('%s.%s' % (key, sub), (w[1] if len(w) > 1 else {}).get('default'))
        known = {k.split('.')[0] for p in ('required', 'optional') for k in spec.get(p, {})}
        node['inputs'] = {k: v for k, v in node['inputs'].items() if k.split('.')[0] in known}
    return g


def main():
    a = sys.argv[1:] + [None] * 6; im = Image.open(a[0]).convert('RGB'); w, h = im.size; side = a[5] or 'all'
    if side != 'all':
        im = im.crop((0, 0, w // 2, h) if side == 'left' else (w // 2, 0, w, h))
    name = os.path.splitext(os.path.basename(a[1]))[0]; t0 = time.time()
    g = fill_defaults(graph(upload(im, 'dino_%s.png' % name), int(a[2] or 42), int(a[3] or 24000), int(a[4] or 1024), 'dino_3d/' + name))
    try:
        r = json.load(get('/prompt', data=json.dumps({'prompt': g}).encode(), headers={'Content-Type': 'application/json'}))
    except u.HTTPError as e:
        sys.exit('refused: ' + e.read().decode()[:1500])
    while True:
        d = json.load(get('/history/' + r['prompt_id'])).get(r['prompt_id'])
        if d: break
        if time.time() - t0 > 1500: sys.exit('too slow')
        time.sleep(3)
    if d['status']['status_str'] != 'success':
        sys.exit('FAILED: ' + str([m for m in d['status']['messages'] if m[0] == 'execution_error'])[:1500])
    for out in d['outputs'].values():
        for files in out.values():
            for f in files if isinstance(files, list) else []:
                if isinstance(f, dict) and 'filename' in f and f.get('type') == 'output':
                    data = get('/view?' + q.urlencode({'filename': f['filename'], 'subfolder': f['subfolder'], 'type': 'output'})).read()
                    path = a[1] if f['filename'].endswith('.glb') else os.path.splitext(a[1])[0] + '_input.png'
                    open(path, 'wb').write(data); print('%s %.1f MB' % (path, len(data) / 1e6))
    print('done in %.0f s' % (time.time() - t0))


if __name__ == '__main__':
    main()
