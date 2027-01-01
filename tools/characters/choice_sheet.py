import sys
from PIL import Image, ImageDraw, ImageFont
O, out = sys.argv[1:3]; names = [('1_teal', '1  Teal alien'), ('2_hawk', '2  Hawk'), ('3_tropical', '3  Tropical'), ('4_raven', '4  Night raven')]
try: font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 34)
except OSError: font = ImageFont.load_default(34)
all_ = Image.new('RGB', (1920, 1080))
for i, (f, label) in enumerate(names):
    a = Image.open('%s/%s_body.png' % (O, f)).convert('RGB'); b = Image.open('%s/%s_head.png' % (O, f)).convert('RGB'); s = Image.new('RGB', (1280, 1440)); s.paste(a, (0, 0)); s.paste(b, (0, 720))
    for im in (s, a): d = ImageDraw.Draw(im); d.rectangle((0, 0, 30 + d.textlength(label, font=font), 58), fill=(15, 20, 22)); d.text((14, 8), label, fill='white', font=font)
    s.save('%s/raptor-choice-%s.png' % (out, f)); all_.paste(a.resize((960, 540), Image.LANCZOS), (i % 2 * 960, i // 2 * 540))
all_.save(out + '/raptor-choice-all.png')
