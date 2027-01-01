"""Checks the project without the engine: files that must exist, broken JSON, doubles between worlds, huge files, and what a pull request touches.
usage: check_project.py [BASE]      BASE is a commit or branch to compare with, for example origin/main"""
import glob, json, os, subprocess, sys
os.chdir(os.path.dirname(os.path.abspath(__file__)) + '/..'); bad, notes = [], []
def load(p):
    try: return json.load(open(p, encoding='utf8'))
    except Exception as e: bad.append('%s is broken: %s' % (p, e)); return {}
files = subprocess.run(['git', 'ls-files', '-z'], capture_output=True, text=True).stdout.split('\0')
for p in files:
    if p.endswith('.json') and os.path.exists(p): load(p)
    if p and os.path.exists(p) and os.path.getsize(p) > 50e6: bad.append('%s is over 50 MB' % p)
worlds = {os.path.basename(os.path.dirname(p)): load(p) for p in glob.glob('worlds/*/world.json')}; orders, beasts, models = {}, {}, {os.path.basename(p): 'art/models' for p in glob.glob('art/models/*.glb')}
for w, info in sorted(worlds.items()):
    for f in ('DESIGN.md', 'ROADMAP.md', 'ENGINE.md', 'DINOSAURS.md', 'PROGRESS.md'):
        if not os.path.exists('worlds/%s/%s' % (w, f)): bad.append('worlds/%s has no %s' % (w, f))
    for k in ('name', 'order', 'years', 'boss', 'owner', 'status'):
        if k not in info: bad.append('worlds/%s/world.json has no "%s"' % (w, k))
    if info.get('order') in orders: bad.append('%s and %s have the same order' % (w, orders[info.get('order')]))
    orders[info.get('order')] = w; p = 'worlds/%s/data/creatures.json' % w
    for b in load(p) if os.path.exists(p) else {}:
        if b in beasts: bad.append('Creature "%s" is in %s and %s. Every animal needs its own name' % (b, beasts[b], w))
        beasts[b] = w
    for p in glob.glob('worlds/%s/art/models/*.glb' % w):
        n = os.path.basename(p)
        if n in models: bad.append('Model %s is in worlds/%s and %s' % (n, w, models[n]))
        models[n] = 'worlds/' + w
if len(sys.argv) > 1:
    r = subprocess.run(['git', 'diff', '--name-only', sys.argv[1] + '...HEAD'], capture_output=True, text=True); changed = [x for x in r.stdout.split('\n') if x]; areas = {}
    if r.returncode: bad.append('Cannot compare with %s: %s' % (sys.argv[1], r.stderr.strip()[:200]))
    for p in changed: a = '/'.join(p.split('/')[:2]) if p.startswith('worlds/') else 'shared'; areas.setdefault(a, []).append(p)
    notes.append('## What this changes'); [notes.append('- **%s**: %d files' % (a, len(v))) for a, v in sorted(areas.items())]
    own = [a for a in areas if a != 'shared']
    if len(own) > 1: notes.append('\n**Careful:** this touches more than one world. Is that on purpose? Both owners should look.')
    if 'shared' in areas: notes.append('\n**Shared parts are changed.** The other one should look and play for a few minutes before this is merged.')
    if own and 'shared' in areas: notes.append('\n**Better in two steps:** shared changes and world content are mixed here.')
    diff = subprocess.run(['git', 'diff', sys.argv[1] + '...HEAD', '--', 'engine/godot'], capture_output=True, text=True).stdout
    if '+const TERRAIN_VERSION' in diff: notes.append('\n**OLD SAVED WORLDS WILL STOP WORKING** with this change. Both must agree first.')
    if '+const VERSION' in diff: notes.append('\nBoth players need the new version to play together after this.')
text = '\n'.join(notes + (['\n## Problems'] + ['- ' + b for b in bad] if bad else ['\nProject files: all good (%d worlds, %d kinds of creatures).' % (len(worlds), len(beasts))])); print(text)
if os.environ.get('GITHUB_STEP_SUMMARY'): open(os.environ['GITHUB_STEP_SUMMARY'], 'a').write(text + '\n')
sys.exit(1 if bad else 0)
