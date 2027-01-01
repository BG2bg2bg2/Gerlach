"""Many automatic players at once, on different planets and places. usage: marathon.py PLAYERS SECONDS"""
import json, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
godot = os.environ.get("GODOT", os.path.expanduser("~/games/tools/godot.linuxbsd.editor.x86_64"))
players, seconds = int(sys.argv[1]), int(sys.argv[2])
places = ["0,1,0.1", "0.3,0,1", "0,-1,0", "-0.3,0.5,-1", "0.2,-0.4,1"]

def one(n):
    at = places[n % len(places)]
    r = subprocess.run([godot, "--headless", "--path", root + "/engine/godot", "--", "--marathon=%d" % seconds, "--seed=%d" % (n + 1), "--at=" + at],
                       capture_output=True, text=True, timeout=seconds + 200)
    m = re.search(r"^MARATHON (.*)$", r.stdout, re.M)
    errors = len(re.findall(r"^(?:SCRIPT )?ERROR", r.stdout + r.stderr, re.M))
    d = json.loads(m.group(1)) if m else {}
    for line in re.findall(r"^RESCUE.*$", r.stdout, re.M): print(n + 1, line)
    print(n + 1, at, m.group(1) if m else "NO RESULT", "errors=%d" % errors, flush=True)
    return d, errors

with ThreadPoolExecutor(14) as pool:
    all_ = list(pool.map(one, range(players)))
bad = [i + 1 for i, (d, e) in enumerate(all_) if not d or d["rescues"] or e]
print("MARATHON: %d players, %.0f minutes of play, %.1f km, %d digs, %d problems %s" % (players, players * seconds / 60, sum(d.get("travelled_m", 0) for d, _ in all_) / 1000, sum(d.get("digs", 0) for d, _ in all_), len(bad), bad))
sys.exit(len(bad))
