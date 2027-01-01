"""Puts our labels and first issues on GitHub. Safe to run twice: whatever exists already is skipped. Needs the gh program, logged in.
usage: fill.py OWNER/REPOSITORY"""
import json, os, subprocess, sys, tempfile
repo = sys.argv[1]; d = json.load(open(os.path.dirname(os.path.abspath(__file__)) + '/start.json', encoding='utf8'))
def gh(*a):
    r = subprocess.run(['gh', *a, '-R', repo], capture_output=True, text=True)
    if r.returncode: print('  problem:', r.stderr.strip()[:200])
    return r.stdout
have = {x['name'] for x in json.loads(gh('label', 'list', '--limit', '100', '--json', 'name') or '[]')}
for n, color, text in d['labels']:
    if n not in have: gh('label', 'create', n, '--color', color, '--description', text)
there = {x['title'] for x in json.loads(gh('issue', 'list', '--state', 'all', '--limit', '300', '--json', 'title') or '[]')}
for title, labels, body in d['issues']:
    if title in there: continue
    f = tempfile.NamedTemporaryFile('w', suffix='.md', delete=False, encoding='utf8'); f.write(body); f.close(); print(gh('issue', 'create', '--title', title, '--body-file', f.name, *sum((['--label', l] for l in labels), [])).strip()); os.unlink(f.name)
print('labels:', len(json.loads(gh('label', 'list', '--limit', '100', '--json', 'name') or '[]')), ' issues:', len(json.loads(gh('issue', 'list', '--state', 'all', '--limit', '300', '--json', 'title') or '[]')))
