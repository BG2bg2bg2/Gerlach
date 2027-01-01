"""Ask the server's local model about pictures, without using James's PC.
usage: ask_picture.py "QUESTION" PICTURE..."""
import base64, io, json, os, sys, urllib.request
from PIL import Image
NAME = "HERMES_CUSTOM_127_0_0_1_4000_842E5AD0_API_KEY"
key = os.environ.get(NAME) or next((l.split("=", 1)[1].strip().strip("\"'") for l in open(os.path.expanduser("~/.hermes/profiles/game-coding-agent/.env")) if l.startswith(NAME + "=")), None)
if not key: sys.exit("no local model key configured for this profile")
parts = [{"type": "text", "text": sys.argv[1]}]
for path in sys.argv[2:]:
    b = io.BytesIO(); Image.open(path).convert("RGB").save(b, "JPEG", quality=92)
    parts.append({"type": "image_url", "image_url": {"url": "data:image/jpeg;base64," + base64.b64encode(b.getvalue()).decode()}})
body = {"model": "qwen4-abl", "temperature": 0.1, "max_tokens": 6000, "messages": [{"role": "user", "content": parts}]}
req = urllib.request.Request("http://127.0.0.1:4000/v1/chat/completions", json.dumps(body).encode(), {"Authorization": "Bearer " + key, "Content-Type": "application/json"})
try: print(json.load(urllib.request.urlopen(req, timeout=400))["choices"][0]["message"]["content"])
except urllib.error.HTTPError as e: sys.exit("%s %s" % (e, e.read()[:300]))
