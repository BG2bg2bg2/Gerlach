"""Makes a video with sound, a title and an end card from the pictures of film.sh.
usage: film_cut.py FOLDER OUT.mp4 "TITLE" "SUBTITLE" "END LINE 1|END LINE 2|..."
Sounds: only CC0, public-domain and our own ones, see docs/LICENSES.md."""
import glob, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image, ImageDraw, ImageFont
RATE, FPS = 48000, 24; HOME = os.path.expanduser('~/games/tools/sounds/'); ROOT = os.path.dirname(os.path.abspath(__file__)) + '/../'; rng = np.random.default_rng(3)


def sound(path, speed=1.0, filters=''):
    """A recording as numbers, mono. speed below 1 is slower and deeper."""
    f = 'asetrate=%d*%f,aresample=%d' % (RATE, speed, RATE) + (',' + filters if filters else ''); raw = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', path, '-ac', '1', '-ar', str(RATE), '-af', f, '-f', 'f32le', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).copy()


def level(a, peak): return a * peak / max(np.abs(a).max(), 1e-6)


def soft_ends(a, t=.02):
    n = min(int(t * RATE), len(a) // 2); a[:n] *= np.linspace(0, 1, n); a[-n:] *= np.linspace(1, 0, n); return a


def mix(events, seconds):
    out = np.zeros(int(seconds * RATE) + RATE); n = len(out)
    def put(a, at):
        i = int(at * RATE); k = min(len(a), n - i)
        if k > 0: out[i:i + k] += a[:k]
    def bed(path, loud, **k):
        a = sound(path, **k); a = a[int(.5 * RATE):-int(.5 * RATE)] if len(a) > 3 * RATE else a; a = a / max(np.sqrt((a ** 2).mean()), 1e-6) * loud; cross = RATE // 2; loop = a.copy(); loop[:cross] = a[:cross] * np.linspace(0, 1, cross) + a[-cross:] * np.linspace(1, 0, cross); loop = loop[:-cross]; out[:] += np.tile(loop, n // len(loop) + 1)[:n]
    wind = sorted(glob.glob(HOME + 'oga_wind/**/*.*', recursive=True)); wind = [w for w in wind if w.endswith(('.ogg', '.wav', '.mp3', '.flac'))]; bed(wind[0], .030); bed(HOME + 'oga_forest-ambience/Forest_Ambience.mp3', .022, filters='highpass=f=250')
    grass = [level(a, 1) for a in np.array_split(sound(HOME + 'oga_fantozzis-footsteps-grasssand-stone/fallfantozi.ogg', .9), 6)]
    def step(strong):  # a soft low thud and the rustle of grass
        t = np.arange(int(.30 * RATE)) / RATE; f = rng.uniform(44, 54); thud = np.sin(2 * np.pi * f * t * (1 - .25 * t)) * np.exp(-t * 17); g = soft_ends(grass[rng.integers(len(grass))][:int(.35 * RATE)].copy()); a = np.zeros(max(len(thud), len(g))); a[:len(thud)] += thud * strong; a[:len(g)] += g * strong * .30; return a * rng.uniform(.85, 1.1)
    for frame, what in events:
        at = frame / FPS
        if what == 'step': put(step(.20), at)
        elif what == 'stomp': put(step(.46), at)
        elif what == 'whoosh':
            t = np.arange(int(.75 * RATE)) / RATE; noise = rng.normal(size=len(t)); k = np.fft.rfft(noise); fr = np.fft.rfftfreq(len(t), 1 / RATE); k *= np.exp(-((np.log(np.maximum(fr, 1)) - np.log(420)) ** 2) / .9); a = np.fft.irfft(k, len(t)); a = level(a, 1) * np.exp(-((t - .34) / .15) ** 2); put(a * .55, at - .08)
        elif what == 'call':  # a short low bellow: crocodilians are the closest living voices
            a = sound(HOME + 'animals/Alligatorbellow1.ogg', 1.25, 'highpass=f=45,lowpass=f=1800'); e = np.convolve(np.abs(a), np.ones(4800) / 4800, 'same'); i = max(0, int(e.argmax()) - int(.7 * RATE)); a = a[i:i + int(1.9 * RATE)]; t = np.linspace(0, 1, len(a)); put(level(a * np.sin(np.pi * t ** .7), .42), max(0, at - .9))
        elif what == 'answer':  # a raptor: a short closed-mouth boom, higher than that of the big animals, and then a hiss. Both are alligators (public domain)
            a = sound(HOME + 'animals/Alligatorbellow1.ogg', 1.9, 'highpass=f=90,lowpass=f=2400'); e = np.convolve(np.abs(a), np.ones(4800) / 4800, 'same'); i = max(0, int(e.argmax()) - int(.35 * RATE)); a = a[i:i + int(.9 * RATE)]; t = np.linspace(0, 1, len(a)); a = level(a * np.sin(np.pi * t ** .6), .34)
            h = sound(HOME + 'animals/Alligatorhiss.ogg', 1.3, 'highpass=f=500,lowpass=f=7000'); e = np.convolve(np.abs(h), np.ones(4800) / 4800, 'same'); i = max(0, int(e.argmax()) - int(.3 * RATE)); h = h[i:i + int(.8 * RATE)]; t = np.linspace(0, 1, len(h)); put(a, at); put(level(h * np.sin(np.pi * t ** .8), .10), at + .55)
    out = np.tanh(out * 1.15); return soft_ends(out[:int(seconds * RATE)], .5)


def font(size, bold=True): return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf' % ('-Bold' if bold else ''), size)


def fitting(d, text, size, wide, bold=True):
    while d.textlength(text, font=font(size, bold)) > wide: size -= 2
    return font(size, bold)


def main():
    folder, out, title, sub, end = sys.argv[1:6]; pics = sorted(glob.glob(folder + '/f*.jpg')); W, H = Image.open(pics[0]).size; u = min(W, H) / 1080; tall = H > W; events = [(int(l.split()[0]), l.split()[1]) for l in open(folder + '/events.txt').read().split('\n') if l]; T = tempfile.mkdtemp(); n = len(pics)
    def words(lines, y, back=0):
        im = Image.new('RGBA', (W, H), (10, 14, 16, back)); d = ImageDraw.Draw(im)
        for text, size, color, bold in lines:
            f = fitting(d, text, round(size * u), W * .88, bold); d.text((W / 2, y), text, font=f, fill=color, anchor='ma', stroke_width=max(2, round(4 * u)) if back < 100 else 0, stroke_fill=(12, 16, 18, 255)); y += f.size * 1.45
        return im
    name = words([(title, 92, 'white', True), (sub, 42, (255, 222, 150, 255), False)], H * (.13 if tall else .07)); last = Image.open(pics[-1]).convert('RGBA'); lines = end.split('|'); card_len = round(3.2 * FPS)
    card = words([(t, 84 if i == 0 else 46, 'white' if i == 0 else (255, 222, 150, 255) if i == 1 else (225, 230, 232, 255), i == 0) for i, t in enumerate(lines)], H * (.38 if tall else .33), 185)
    mix(events, (n + card_len) / FPS).astype(np.float32).tofile(T + '/a.raw')
    p = subprocess.Popen(['ffmpeg', '-loglevel', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', '%dx%d' % (W, H), '-r', str(FPS), '-i', '-', '-f', 'f32le', '-ar', str(RATE), '-ac', '1', '-i', T + '/a.raw', '-c:v', 'libx264', '-preset', 'slow', '-crf', '18', '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-ac', '2', '-shortest', '-movflags', '+faststart', out], stdin=subprocess.PIPE)
    for i in range(n + card_len):
        if i < n:
            im = Image.open(pics[i]).convert('RGB'); show = np.clip(min(i / 8, (62 - i) / 12), 0, 1)
            if show > 0: o = name.copy(); o.putalpha(o.getchannel('A').point(lambda v: int(v * show))); im.paste(o, (0, 0), o)
        else:
            k = min(1, (i - n) / 10); o = card.copy(); o.putalpha(o.getchannel('A').point(lambda v: int(v * k))); im = last.copy(); im.alpha_composite(o); im = im.convert('RGB')
        p.stdin.write(im.tobytes())
    p.stdin.close(); p.wait(); print(out, '%d x %d, %.1f s, %.1f MB' % (W, H, (n + card_len) / FPS, os.path.getsize(out) / 1e6))


if __name__ == '__main__': main()
