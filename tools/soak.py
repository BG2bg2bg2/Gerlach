"""Runs many automatic walk-and-dig tests side by side to catch bugs that only appear sometimes.
usage: soak.py RUNS [PROJECT_FOLDER] [flat|round|both]
Logs go to $TMPDIR/soak/."""
import json, os, re, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

runs = int(sys.argv[1])
root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
project = sys.argv[2] if len(sys.argv) > 2 else os.path.join(root, "engine/godot")
kinds = sys.argv[3] if len(sys.argv) > 3 else "round"
godot = os.environ.get("GODOT", os.path.expanduser("~/games/tools/godot.linuxbsd.editor.x86_64"))
logs = os.path.join(os.environ.get("TMPDIR", "/tmp"), "soak")
os.makedirs(logs, exist_ok=True)


def one(n):
    kind = kinds if kinds != "both" else ("flat", "round")[n % 2]
    path = os.path.join(logs, "%02d.txt" % n)
    with open(path, "w") as f:
        try:
            subprocess.run([godot, "--headless", "--path", project, "--", "--walk=" + kind, "--shot=x"],
                           stdout=f, stderr=subprocess.STDOUT, timeout=200)
        except subprocess.TimeoutExpired:
            pass
    m = re.search(r"^WALK (.*)$", open(path).read(), re.M)
    r = json.loads(m.group(1)) if m else {}
    good = bool(r) and r["landed"] and not r["fell_through"] and (r["tunnelled_m"] > 10 or r["hit_a_rock_or_tree"]) and r["digs_in_10s_held"] in range(2, 10)
    print(n, kind, "ok " if good else "BAD", {k: r.get(k) for k in ("tunnelled_m", "digs", "digs_in_10s_held", "dug_down_m", "walked_m", "fell_through", "landed", "hit_a_rock_or_tree")}, flush=True)
    return good


with ThreadPoolExecutor(int(os.environ.get("JOBS", "14"))) as pool:
    results = list(pool.map(one, range(1, runs + 1)))
print("SOAK: %d of %d good" % (sum(results), runs))
sys.exit(0 if all(results) else 1)
