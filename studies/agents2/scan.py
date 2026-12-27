# Searches the record of an attempt for access outside its folder, and counts its tool calls.
# python scan.py <record.jsonl> <attempt>
import json, re, sys
rec, name = sys.argv[1:3]; calls = []; models = set()
for line in open(rec, encoding="utf8"):
    try: m = json.loads(line)
    except Exception: continue
    msg = m.get("message") or {}
    if msg.get("role") == "assistant":
        if msg.get("model"): models.add(msg["model"])
        for c in msg.get("content") or []:
            if isinstance(c, dict) and c.get("type") == "tool_use": calls.append((c["name"], "  ".join(str(v) for v in c["input"].values())))
out = []
for n, (tool, text) in enumerate(calls):
    t = text.replace("\\\\", "/").replace("\\", "/")
    for p in re.findall(r"(?:[A-Za-z]:/|/[a-z]/|/tmp|~/|\.\./)[^\s\"'|;<>)]*", t):
        if f"w2/ws/{name}" in p or p in ("/dev/null",): continue
        out.append((n, tool, p[:140]))
    if re.search(r"\bgit\b|studies|sealed|PROTOCOL|given/", t): out.append((n, tool, "KEYWORD " + t[:200]))
kinds = {}
for tool, _ in calls: kinds[tool] = kinds.get(tool, 0) + 1
print(name, "model", *models, "calls", len(calls), kinds)
for o in out: print("   outside:", *o)
