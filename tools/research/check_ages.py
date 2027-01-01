"""Looks up when dinosaurs lived (Wikipedia: temporal range, place, length) to choose ones that fit together in time. usage: check_ages.py > table"""
import json, re, time, urllib.parse as q, urllib.request as u
NAMES = '''Deinonychus Utahraptor Acrocanthosaurus Tenontosaurus Sauropelta Zephyrosaurus Microvenator Aquilops Sauroposeidon Tatankacephalus Rugocaudia Astrodon Priconodon Convolosaurus Brontomerus Abydosaurus Borealopelta Cedarpelta Planicoxa Pawpawsaurus Texasetes Arkansaurus Venenosaurus Dakotadon Siats
Ouranosaurus Nigersaurus Suchomimus Kryptops Eocarcharia Lurdusaurus Elrhazosaurus Irritator Santanaraptor Mirischia Tapuiasaurus Patagotitan Chubutisaurus Tyrannotitan Genyodectes Malawisaurus Aratasaurus
Psittacosaurus Altirhinus Harpymimus Shamosaurus Probactrosaurus Equijubus Microraptor Sinornithosaurus Zhenyuanlong Auroraceratops Xiongguanlong Beishanlong Suzhousaurus Fukuiraptor Fukuisaurus Fukuititan Fukuivenator Phuwiangosaurus Siamosaurus Jinzhousaurus Changyuraptor Tianyuraptor Gobisaurus Liaoningosaurus Yutyrannus Caudipteryx Sinocalliopteryx Archaeoceratops Koreaceratops Wulatelong Bolong Tambatitanis Xianshanosaurus Ruyangosaurus Huanghetitan Lanzhousaurus Jeholosaurus Haya Mei Sinovenator Shaochilong Nanyangosaurus Kelmayisaurus Chilantaisaurus Halszkaraptor
Muttaburrasaurus Minmi Kunbarrasaurus Leaellynasaura Timimus Qantassaurus Atlascopcosaurus Austrosaurus Galleonosaurus Diluvicursor
Europelta Proa Genusaurus Iguanodon Mantellisaurus Baryonyx Anoplosaurus Hungarosaurus'''.split()
api = 'https://en.wikipedia.org/w/api.php?format=json&action=query&prop=revisions|extracts&rvprop=content&rvslots=main&redirects=1&titles='
STAGE = {'berriasian': (145, 139.8), 'valanginian': (139.8, 132.6), 'hauterivian': (132.6, 125.8), 'barremian': (125.8, 121.4), 'aptian': (121.4, 113), 'albian': (113, 100.5), 'cenomanian': (100.5, 93.9), 'turonian': (93.9, 89.8)}


def text(names):
    for go in range(4):
        try: return json.load(u.urlopen(u.Request('https://en.wikipedia.org/w/api.php?format=json&action=query&prop=revisions&rvprop=content&rvslots=main&redirects=1&titles=' + q.quote('|'.join(names)), headers={'User-Agent': 'DinoSpaceGame/1.0 (hobby game; checking dinosaur ages)'}), timeout=60))
        except Exception as e: time.sleep(4)
    return {}


out = {}
for i in range(0, len(NAMES), 20):
    r = text(NAMES[i:i + 20]).get('query', {}); back = {x['to']: x['from'] for x in r.get('redirects', [])}
    for p in r.get('pages', {}).values():
        if 'revisions' in p: out[back.get(p['title'], p['title'])] = p['revisions'][0]['slots']['main']['*']
    time.sleep(1)
for n in NAMES:
    t = out.get(n, '')
    if not t: print(n, '| NO PAGE'); continue
    m = re.search(r'fossil[_ ]range\s*=\s*(.*?)\n\s*\|\s*(?:image|taxon|genus|name|authority|parent|display)', t, re.S | re.I); rng = re.sub(r'<ref.*?(?:/>|</ref>)|<!--.*?-->|<[^>]+>|\[\[|\]\]', ' ', m.group(1) if m else '?', flags=re.S); rng = re.sub(r'\s+', ' ', rng)[:170]
    body = re.sub(r'<ref[^>]*/>|<ref.*?</ref>|<!--.*?-->', '', t, flags=re.S); intro = re.search(r"'''''.*?(?=\n==)", body, re.S); intro = intro.group(0) if intro else body[-1500:]; intro = re.sub(r'\{\{(?:cvt|convert)\|([\d.–\-]+)\|(?:-\|([\d.]+)\|)?(\w+)[^}]*\}\}', r'\1-\2 \3', intro); intro = re.sub(r'\{\{.*?\}\}|\[\[(?:[^|\]]*\|)?|\]\]|\'\'+', '', intro, flags=re.S); size = re.findall(r'[^.]*?\d[\d.–\-]* ?(?:m|metres|meters|ft|kg|t)\b[^.]*\.', intro)
    print('%s | %s | %s | SIZE: %s' % (n, rng, re.sub(r'\s+', ' ', intro)[:330], re.sub(r'\s+', ' ', size[0])[:200].strip() if size else '-'))
