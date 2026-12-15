import json, sys, os
LOG = "/home/tlh24/.codex/sessions/2026/12/12/rollout-2026-12-12T08-40-36-01a26b20-bb6b-7ce3-b71f-7f7e132fe2e4.jsonl"
OUT = "/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics"
def shape(x, depth=0):
    if isinstance(x, dict):
        return {k: shape(v, depth+1) for k, v in x.items()} if depth < 4 else "{..}"
    if isinstance(x, list):
        return [shape(x[0], depth+1), "len=%d" % len(x)] if x else []
    if isinstance(x, str):
        return "str%d:%s" % (len(x), x[:60])
    return x
n = 0; k = 0
out = open(os.path.join(OUT, "compacted_full.jsonl"), "w")
with open(LOG, "r", encoding="utf-8", errors="replace") as f:
    for line in f:
        n += 1
        if line.startswith('{"timestamp"') and '"type":"compacted"' in line[:120]:
            d = json.loads(line)
            k += 1
            p = d["payload"]
            rec = {"line": n, "ts": d["timestamp"], "message": p.get("message"), "retained_context": p.get("retained_context"), "resume_metadata": p.get("resume_metadata"), "window_number": p.get("window_number"), "rh": []}
            for it in p.get("replacement_history") or []:
                if it.get("type") == "additional_tools":
                    rec["rh"].append({"type": "additional_tools"})
                else:
                    rec["rh"].append(it)
            out.write(json.dumps(rec) + "\n")
            if k in (1, 40):
                print(json.dumps(shape({kk: vv for kk, vv in p.items()}), indent=1)[:6000])
print(k)
