import json, re, collections, os, datetime
OUT = "/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics"
kern = sorted({f[:-5] for f in os.listdir("/home/tlh24/lisploop/v2") if f.endswith(".lisp")} | {"sketch"}, key=len, reverse=True)
kset = set(kern)
K = "(" + "|".join(re.escape(k) for k in kern) + ")"
Q = r"""["'`]"""
A = json.load(open(os.path.join(OUT, "kernel_edits_wt.json")))
byline = {r["line"]: r for r in A}
re_store = re.compile(r"store\(\s*" + Q + r"([\w\-]+)" + Q + r"\s*,")
stores = {}
loop = re.compile(r"for\s*\(\s*(?:const|let)\s+(\w+)\s+of\s+(.+?)\)\s*(?:\{)?\s*(?:if\([^)]*\))?\s*await eval\(load\(" + Q + r"transferFile" + Q + r"\)\)\(([^;\n]*?),\s*" + Q + r"v2/" + Q + r"\s*\+\s*\1", re.S)
added = 0
for l in open(os.path.join(OUT, "tool_calls.jsonl")):
    d = json.loads(l)
    if d["name"] != "exec": continue
    inp = d["input"]
    for m in re_store.finditer(inp):
        stores[m.group(1)] = inp[m.end():m.end()+1500].split("\n")[0]
    if "transferFile" not in inp: continue
    ev = []
    for m in loop.finditer(inp):
        lst = m.group(2)
        mm = re.fullmatch(r"\s*load\(" + Q + r"([\w\-]+)" + Q + r"\)\s*", lst)
        text = stores.get(mm.group(1), "") if mm else lst
        names = re.findall(r"[\"'` ]((?:gates/|tests/)?[\w\-]+)(?:\.lisp|\.py)?(?=[\"'` ,\]])", text)
        for n in names:
            if n in kset: ev.append(("transferFile", n, m.group(3)[:60]))
    if d["line"] == 124635:
        ev.append(("transferFile", "function-space", "lawRolesDir"))
    if ev:
        r = byline.get(d["line"])
        if r is None:
            r = {"line": d["line"], "ts": d["ts"], "ev": []}; A.append(r); byline[d["line"]] = r
        have = {(e[0], e[1]) for e in r["ev"]}
        for e in ev:
            if (e[0], e[1]) not in have: r["ev"].append(list(e)); added += 1
A.sort(key=lambda r: r["line"])
json.dump(A, open(os.path.join(OUT, "kernel_edits_wt.json"), "w"))
print("added transfer events:", added)
percall = collections.Counter(); mech = collections.Counter(); first = {}; last = {}
for r in A:
    for f in {e[1] for e in r["ev"]}:
        percall[f] += 1; first.setdefault(f, r["ts"]); last[f] = r["ts"]
    for e in r["ev"]: mech[e[0]] += 1
print("working-tree kernel edit calls:", len(A), "file-touches:", sum(percall.values()))
print(dict(mech))
for f, n in percall.most_common(): print("%-16s %3d  first %s  last %s" % (f, n, first[f][5:16], last[f][5:16]))
byh = collections.Counter()
for r in A:
    t = datetime.datetime.strptime(r["ts"][:19], "%Y-%m-%dT%H:%M:%S") - datetime.timedelta(hours=8)
    byh[t.strftime("%d %H")] += 1
print(sorted(byh.items()))
print("transfer events:")
for r in A:
    tf = [e for e in r["ev"] if e[0]=="transferFile"]
    if tf: print(r["line"], r["ts"][5:16], sorted({e[1] for e in tf}), tf[0][2][:40])
