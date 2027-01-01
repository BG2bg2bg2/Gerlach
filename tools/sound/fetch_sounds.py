"""Downloads sound recordings that are free for everything (CC0 or public domain) into ~/games/tools/sounds, with a list of where each came from.
usage: fetch_sounds.py packs|animals"""
import json, os, re, sys, time, urllib.parse as q, urllib.request as u, zipfile, io
OUT = os.path.expanduser('~/games/tools/sounds/'); H = {'User-Agent': 'DinoSpaceGame-asset-check/1.0 (hobby game; public domain sound lookup)'}
PACKS = {'kenney_impact': 'https://kenney.nl/media/pages/assets/impact-sounds/87b4ddecda-1677589768/kenney_impact-sounds.zip', 'kenney_interface': 'https://kenney.nl/media/pages/assets/interface-sounds/fa43c1dd4d-1677589452/kenney_interface-sounds.zip'}
PAGES = ['different-steps-on-wood-stone-leaves-gravel-and-mud', 'water-splash-and-sand-footsteps', '50-rpg-sound-effects', 'fantozzis-footsteps-grasssand-stone', 'nature-sounds-pack', 'swish-bamboo-stick-weapon-swhoshes', '37-hitspunches', 'beach-ocean-waves', 'wind', 'wind-whoosh-loop', 'forest-ambience', 'ambient-bird-sounds', 'sound-effects-pack', 'man-hurt-sounds', '100-cc0-sfx-2', '30-cc0-sfx-loops', '40-cc0-water-splash-slime-sfx', '100-cc0-metal-and-wood-sfx']

# Listed as public domain, but its own page says the edit is CC-BY-SA 2.5.
NOT_FREE = {'Alligatorbellowedit.ogg'}


def get(url):
    """Asks politely: a pause before every Wikimedia request, and a longer one when the server says it is too much."""
    for go in range(5):
        if 'wikimedia.org' in url: time.sleep(3)
        try: return u.urlopen(u.Request(url, headers=H), timeout=120).read()
        except u.HTTPError as e:
            if e.code != 429 or go == 4: raise
            wait = e.headers.get('Retry-After', ''); time.sleep(min(int(wait), 300) if wait.isdigit() else 30 * (go + 1))


def packs():
    os.makedirs(OUT, exist_ok=True); log = []
    for n, url in PACKS.items():
        try: zipfile.ZipFile(io.BytesIO(get(url))).extractall(OUT + n); log.append((n, url, 'CC0')); print(n, 'ok')
        except Exception as e: print(n, 'FAILED', str(e)[:100])
    for p in PAGES:
        url = 'https://opengameart.org/content/' + p
        try: html = get(url).decode('utf8', 'replace')
        except Exception as e: print(p, 'no page', str(e)[:60]); continue
        part = html[html.find('License(s)'):][:1800]; lic = sorted(set(re.findall(r"license-name'?\"?>([^<]+)<", part))); files = sorted(set(re.findall(r'https://opengameart\.org/sites/default/files/[^"\'<> ]+\.(?:zip|7z|wav|ogg|mp3|flac)', html))); print(p, '| license', lic, '| files', [f.split('/')[-1] for f in files][:8])
        if lic != ['CC0']: continue
        d = OUT + 'oga_' + p + '/'; os.makedirs(d, exist_ok=True)
        for f in files[:12]:
            if '/audio_preview/' in f: continue
            try:
                b = get(f); name = q.unquote(f.split('/')[-1])
                if name.endswith('.zip'): zipfile.ZipFile(io.BytesIO(b)).extractall(d)
                else: open(d + name, 'wb').write(b)
                log.append(('oga_' + p, url, 'CC0'))
            except Exception as e: print('   ', f[-40:], 'FAILED', str(e)[:80])
    json.dump(sorted(set(map(tuple, log))), open(OUT + 'packs.json', 'w'), indent=1)


def animals():
    d = OUT + 'animals/'; os.makedirs(d, exist_ok=True); log = {}; api = 'https://commons.wikimedia.org/w/api.php?format=json&action=query&'
    for word in ('alligator bellow', 'alligator hiss', 'crocodile', 'cassowary', 'ostrich', 'emu', 'bittern boom', 'swan hiss', 'goose hiss', 'sandhill crane', 'turkey vulture hiss', 'barn owl hiss', 'great horned owl', 'raven', 'komodo dragon', 'snake hiss', 'elephant seal', 'ocean waves', 'surf beach', 'wind trees', 'forest birds', 'crickets', 'sea waves'):
        try: r = json.loads(get(api + 'generator=search&gsrnamespace=6&gsrlimit=25&gsrsearch=' + q.quote(word + ' filetype:audio') + '&prop=imageinfo&iiprop=url|extmetadata|size'))
        except Exception as e: print(word, 'ERR', str(e)[:80]); continue
        for p in r.get('query', {}).get('pages', {}).values():
            i = p['imageinfo'][0]; m = i.get('extmetadata', {}); lic = m.get('LicenseShortName', {}).get('value', '?')
            if not re.match(r'(?i)(cc0|public domain|pd)', lic) or i.get('duration', 0) > 400 or i.get('size', 0) > 60e6: continue
            name = re.sub(r'[^\w.-]+', '_', p['title'][5:])[:90]
            if name in log or name in NOT_FREE: continue
            try: open(d + name, 'wb').write(get(i['url'])); log[name] = dict(page=i['descriptionurl'], license=lic, by=re.sub('<[^>]+>', '', m.get('Artist', {}).get('value', ''))[:80], seconds=round(i.get('duration', 0), 1), word=word); print(word, '|', name, '|', lic, '|', log[name]['seconds'], 's |', log[name]['by'][:40].strip())
            except Exception as e: print(name, 'FAILED', str(e)[:60])
    json.dump(log, open(OUT + 'animals.json', 'w'), indent=1)


if __name__ == '__main__': (packs if sys.argv[1] == 'packs' else animals)()
