"""Makes the ground, water and noise textures. All original, made from random numbers, and they repeat without seams.
Every texture: R = height or brightness, G and B = slope of the surface (0.5 is flat), A = a second pattern."""
import numpy as np
from PIL import Image
N = 512
def noise(rng, power, low=1, high=N // 2, stretch=(1, 1)):
    f = np.fft.fftfreq(N) * N
    y, x = np.meshgrid(f * stretch[0], f * stretch[1], indexing='ij')
    r = np.hypot(x, y); r[0, 0] = 1
    a = r ** -power * ((r >= low) & (r <= high)); a[0, 0] = 0
    v = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * a).real
    return v / v.std()
def unit(v, spread=2.4): return np.clip(v / (2 * spread) + 0.5, 0, 1)
def at(img, dx, dy):
    """Looks up img at moved places, wrapping around the edges."""
    y, x = np.meshgrid(np.arange(N), np.arange(N), indexing='ij'); x = x + dx; y = y + dy
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int); fx = x - x0; fy = y - y0
    g = lambda j, i: img[j % N, i % N]
    return (g(y0, x0) * (1 - fx) + g(y0, x0 + 1) * fx) * (1 - fy) + (g(y0 + 1, x0) * (1 - fx) + g(y0 + 1, x0 + 1) * fx) * fy
def cells(rng, count):
    """Distance to the closest and second closest of some random points."""
    p = rng.random((count, 2)) * N; y, x = np.meshgrid(np.arange(N), np.arange(N), indexing='ij')
    a = np.full((N, N), 1e9); b = a.copy()
    for q in p:
        dx = np.abs(x - q[0]); dy = np.abs(y - q[1]); d = np.hypot(np.minimum(dx, N - dx), np.minimum(dy, N - dy))
        b = np.where(d < a, a, np.minimum(b, d)); a = np.minimum(a, d)
    return a, b
def save(name, height, extra, strength, shape=None):
    """shape: use the slopes of this instead, for example without the smallest grains."""
    s = height if shape is None else shape
    gx = (np.roll(s, -1, 1) - np.roll(s, 1, 1)) * strength; gy = (np.roll(s, -1, 0) - np.roll(s, 1, 0)) * strength
    out = np.stack([height, np.clip(0.5 - gx, 0, 1), np.clip(0.5 - gy, 0, 1), extra], -1)
    Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA').save('art/textures/%s.png' % name)
    print(name, 'mean %.2f, slope spread %.2f' % (height.mean(), (np.clip(0.5 - gx, 0, 1)).std()))
# Grass: thousands of short blades seen from above
r = np.random.default_rng(1); h = unit(noise(r, 1.2, 2, 40)) * 0.35
for i in range(15000):
    x, y = r.random(2) * N; turn = r.random() * 2 * np.pi; long = r.uniform(6, 17); tall = r.uniform(0.35, 1.0); t = np.linspace(0, 1, int(long * 1.6)); bend = r.uniform(-0.5, 0.5)
    px = (x + np.cos(turn + bend * t) * t * long).astype(int) % N; py = (y + np.sin(turn + bend * t) * t * long).astype(int) % N
    np.maximum.at(h, (py, px), tall * (0.45 + 0.55 * t))
soft = (h * 4 + sum(np.roll(h, s, a) for s in (1, -1) for a in (0, 1))) / 8
save('grass', soft, unit(noise(r, 1.6, 2, 30)), 0.8)
# Sand: ripples and grains
r = np.random.default_rng(2); warp = noise(r, 2.0, 1, 12) * 9; y, x = np.meshgrid(np.arange(N), np.arange(N), indexing='ij')
ripple = 0.5 + 0.5 * np.sin(2 * np.pi * (x * 3 + y * 11) / N + warp * 0.32); ripple = ripple ** 1.5
fade = unit(noise(r, 2.2, 1, 6), 1.2); grain = noise(r, 0.2, 60)
dune = ripple * 0.55 * fade + 0.25
save('sand', np.clip(dune + grain * 0.02, 0, 1), unit(noise(r, 1.2, 3, 60)), 3.0, dune + grain * 0.004)
# Rock: broken plates, cracks and roughness
r = np.random.default_rng(3); a, b = cells(r, 46); dx = noise(r, 1.7, 2, 40) * 7; dy = noise(r, 1.7, 2, 40) * 7
crack = np.clip(at(b - a, dx, dy) / 16, 0, 1) ** 0.6; plate = unit(at(np.round(noise(r, 2.0, 2, 9) * 2.2) / 2.2, dx, dy), 2.6); rough = noise(r, 1.15, 5, 200)
save('rock', np.clip(crack * 0.42 + plate * 0.36 + rough * 0.05 + 0.1, 0, 1), unit(1 - np.abs(noise(r, 1.5, 3, 80)), 1.6), 2.6)
# Bark: long uneven ridges, up is up
r = np.random.default_rng(6); ridge = 1 - np.abs(noise(r, 1.3, 3, 90, (0.16, 1.0))) / 1.7; warp = noise(r, 1.8, 2, 20) * 5
bark = np.clip(at(ridge, warp, warp * 0.3), 0, 1); flakes = unit(noise(r, 1.0, 12, 200, (0.6, 1.0)))
save('bark', np.clip(bark * 0.62 + flakes * 0.34, 0, 1), unit(noise(r, 1.5, 2, 30)), 1.8)
# Water: slopes of small waves
r = np.random.default_rng(4); w = noise(r, 1.7, 3, 60, (1.0, 1.5)); ridge = 1 - np.abs(noise(r, 1.5, 3, 26)) * 0.9
save('water', unit(w), np.clip(ridge, 0, 1) ** 3, 5.0)
# Clouds and patches: four soft patterns
r = np.random.default_rng(5)
out = np.stack([unit(noise(r, p, l, 220), 2.2) for p, l in ((1.75, 1), (1.6, 2), (1.35, 4), (1.75, 1))], -1)
Image.fromarray((out * 255 + 0.5).astype(np.uint8), 'RGBA').save('art/textures/noise.png'); print('noise')
