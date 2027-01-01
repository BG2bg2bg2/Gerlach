"""Several animals above each other at exactly the same scale, each with the same 1.75 m man. usage: lineup.py OUT.png TITLE NAME NAME ..."""
import json, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scale_card import font, feet, HERE
out, title, names = sys.argv[1], sys.argv[2], sys.argv[3:]; data = json.load(open('dinos.json')); W, row, head = 1600, 640, 110; H = head + row * len(names) + 60
man = Image.open('cut/man.png'); mw = 1.75 * man.width / man.height; ppm = (W - 110) / (max(data[n]['length'] * .96 for n in names) + .5 + mw); ppm = min(ppm, 430 / max(data[n]['length'] * .96 * Image.open('cut/%s_%s.png' % (n, data[n]['seed'])).height / Image.open('cut/%s_%s.png' % (n, data[n]['seed'])).width for n in names)); im = Image.new('RGBA', (W, H), (24, 28, 30, 255)); land = Image.open('cut/land.png').convert('RGB'); hz = json.load(open('cut/land.json'))['horizon']
dr = ImageDraw.Draw(im); dr.text((W / 2, head / 2), title, font=font(46), fill='white', anchor='mm')
for i, name in enumerate(names):
    d = data[name]; k = W / land.width; l = land.resize((W, round(land.height * k)), Image.LANCZOS); ground = row - 62; top = round(hz * k - (ground - 1.62 * ppm)); top = min(max(top, 0), l.height - row); s = l.crop((0, top, W, top + row)).convert('RGBA'); veil = Image.new('L', (W, row), 0); v = np.zeros((row, W), np.uint8); v[:] = (np.clip((130 - np.arange(row)) / 60, 0, 1) * 170).astype(np.uint8)[:, None]; s.paste(Image.new('RGB', (W, row), (238, 241, 242)), (0, 0), Image.fromarray(v)); q = ImageDraw.Draw(s, 'RGBA')
    for m in range(1, 6):
        y = ground - m * ppm
        if y > 100: q.line((30, y, W - 30, y), fill=(20, 26, 30, 75)); q.text((W - 34, y - 2), '%d m' % m, font=font(17), fill=(25, 30, 34, 220), anchor='rb')
    b = Image.open('cut/%s_%s.png' % (name, d['seed'])); bw = round(d['length'] * d['straight'] * ppm); b = b.resize((bw, round(bw * b.height / b.width)), Image.LANCZOS); h = man.resize((round(mw * ppm), round(1.75 * ppm)), Image.LANCZOS); x = 45
    for pic, px in ((b, x), (h, W - 75 - h.width)):
        sh = Image.new('L', (W, row), 0); f0, f1 = feet(pic); ImageDraw.Draw(sh).ellipse((px + f0 - .1 * pic.width - 6, ground - 8, px + f1 + .1 * pic.width + 6, ground + 24), fill=150); s.paste(Image.new('RGB', (W, row), (28, 22, 18)), (0, 0), sh.filter(ImageFilter.GaussianBlur(10))); s.alpha_composite(pic, (px, ground - pic.height + 6))
    q = ImageDraw.Draw(s, 'RGBA'); q.text((40, 34), d['name'].upper(), font=font(36), fill=(14, 16, 18), anchor='lm'); q.text((40, 76), d['short'], font=font(23), fill=(14, 16, 18), anchor='lm'); im.paste(s.convert('RGB'), (0, head + i * row)); print('%s: %.2f m long, highest point %.2f m' % (name, bw / ppm, b.height / ppm))
    ImageDraw.Draw(im).line((0, head + i * row, W, head + i * row), fill=(24, 28, 30), width=6)
dr = ImageDraw.Draw(im); dr.text((W / 2, H - 30), 'All at the same scale. The man is 1.75 m tall. Colors are our choice.', font=font(22), fill='white', anchor='mm'); im.convert('RGB').save(out); print(out, '%.1f pixels per metre' % ppm)
