import json, sys, os, collections
LOG = "/home/tlh24/.codex/sessions/2026/12/12/rollout-2026-12-12T08-40-36-01a26b20-bb6b-7ce3-b71f-7f7e132fe2e4.jsonl"
OUT = "/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics"
msgs = open(os.path.join(OUT, "assistant_msgs.jsonl"), "w")
users = open(os.path.join(OUT, "user_msgs.jsonl"), "w")
calls = open(os.path.join(OUT, "tool_calls.jsonl"), "w")
outs = open(os.path.join(OUT, "tool_outputs_head.jsonl"), "w")
comp = open(os.path.join(OUT, "compactions.jsonl"), "w")
other = collections.Counter()
n = 0
with open(LOG, "r", encoding="utf-8", errors="replace") as f:
    for line in f:
        n += 1
        # cheap prefilter: skip the giant event_msg item_completed
        head = line[:200]
        if '"type":"event_msg"' in head:
            # record type only
            try:
                i = line.find('"payload":{"type":"')
                pt = line[i+19:i+60].split('"')[0] if i >= 0 else "?"
            except Exception:
                pt = "?"
            other[("event_msg", pt)] += 1
            if pt not in ("item_completed",):
                # small ones: keep task_complete / errors etc
                if pt in ("task_complete", "error", "turn_aborted", "task_started", "context_compacted", "stream_error"):
                    try:
                        d = json.loads(line)
                        s = json.dumps(d)[:3000]
                        comp.write(json.dumps({"line": n, "kind": "event", "ptype": pt, "ts": d.get("timestamp"), "raw": s}) + "\n")
                    except Exception as e:
                        pass
            continue
        try:
            d = json.loads(line)
        except Exception as e:
            other[("badjson", "")] += 1
            continue
        t = d.get("type"); p = d.get("payload") or {}
        ts = d.get("timestamp")
        pt = p.get("type") if isinstance(p, dict) else None
        other[(t, pt)] += 1
        if t == "response_item":
            if pt == "message":
                role = p.get("role")
                txt = "\n".join((c.get("text") or "") for c in (p.get("content") or []) if isinstance(c, dict))
                rec = {"line": n, "ts": ts, "role": role, "text": txt}
                if role == "assistant":
                    msgs.write(json.dumps(rec) + "\n")
                else:
                    rec["text"] = txt[:20000]
                    users.write(json.dumps(rec) + "\n")
            elif pt in ("custom_tool_call", "function_call", "local_shell_call"):
                inp = p.get("input")
                if inp is None:
                    inp = p.get("arguments")
                if not isinstance(inp, str):
                    inp = json.dumps(inp)
                calls.write(json.dumps({"line": n, "ts": ts, "ptype": pt, "name": p.get("name"), "call_id": p.get("call_id"), "input": inp}) + "\n")
            elif pt in ("custom_tool_call_output", "function_call_output"):
                o = p.get("output")
                if not isinstance(o, str):
                    o = json.dumps(o)
                outs.write(json.dumps({"line": n, "ts": ts, "call_id": p.get("call_id"), "len": len(o), "head": o[:1500], "tail": o[-1500:] if len(o) > 1500 else ""}) + "\n")
        elif t == "compacted":
            rh = p.get("replacement_history") or []
            items = []
            for it in rh:
                if not isinstance(it, dict): continue
                ity = it.get("type")
                if ity == "message":
                    txt = "\n".join((c.get("text") or "") for c in (it.get("content") or []) if isinstance(c, dict))
                    items.append({"type": "message", "role": it.get("role"), "len": len(txt), "text": txt})
                else:
                    items.append({"type": ity, "len": len(json.dumps(it))})
            comp.write(json.dumps({"line": n, "kind": "compacted", "ts": ts, "keys": list(p.keys()), "message": (p.get("message") or "")[:200000] if isinstance(p.get("message"), str) else None, "items": items}) + "\n")
        elif t in ("session_meta", "turn_context"):
            pass
for k, v in sorted(other.items(), key=lambda x: -x[1]):
    print(k, v)
print("lines", n)
