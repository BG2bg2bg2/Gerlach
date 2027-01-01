"""Send one task card to a local model and save the single file it returns.
usage: ask_local.py CARD.md OUTPUT_FILE [model]"""
import json, os, re, sys, time, urllib.request

KEY = "HERMES_CUSTOM_127_0_0_1_4000_842E5AD0_API_KEY"

def key():
    if os.environ.get(KEY):
        return os.environ[KEY]
    for line in open(os.path.expanduser("~/.hermes/profiles/game-coding-agent/.env")):
        if line.strip().startswith(KEY + "="):
            return line.strip().split("=", 1)[1].strip("\"'")
    sys.exit("no local model key configured for this profile")

card, out = sys.argv[1], sys.argv[2]
model = sys.argv[3] if len(sys.argv) > 3 else "qwen4-abl"
body = {"model": model, "temperature": 0.2, "max_tokens": 16000, "messages": [
    {"role": "system", "content": "You write one file exactly as the task card says. Reply with one fenced code block holding the complete file and nothing else."},
    {"role": "user", "content": open(card).read()}]}
req = urllib.request.Request("http://127.0.0.1:4000/v1/chat/completions", data=json.dumps(body).encode(),
    headers={"Authorization": "Bearer " + key(), "Content-Type": "application/json"})
t = time.time()
d = json.load(urllib.request.urlopen(req, timeout=600))
c = d["choices"][0]
text = c["message"].get("content") or ""
blocks = re.findall(r"```[\w]*\n(.*?)```", text, re.S)
if c["finish_reason"] != "stop" or not blocks:
    sys.exit("bad answer: finish=%s blocks=%d\n%s" % (c["finish_reason"], len(blocks), text[:500]))
open(out, "w").write(max(blocks, key=len))
print("%s wrote %s: %s tokens in %.1f s" % (d.get("model"), out, d["usage"]["completion_tokens"], time.time() - t))
