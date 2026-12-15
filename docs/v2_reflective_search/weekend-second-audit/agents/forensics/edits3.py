import json, re, collections, os
OUT = "/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics"
kern = sorted({f[:-5] for f in os.listdir("/home/tlh24/lisploop/v2") if f.endswith(".lisp")} | {"sketch"}, key=len, reverse=True)
K = "(" + "|".join(re.escape(k) for k in kern) + ")"
WT = r"(?:/home/tlh24/lisploop/)?"
Q = r"""["'`]"""
helpers = r"(write|append|replacements|range|patchtext|bulkPatch|rawPatch|changeRange|appendBefore|replaceLines)"
reA_patch = re.compile(r"\*\*\* (Update|Add|Delete) File: " + WT + r"v2/" + K + r"\.lisp")
reA_help = re.compile(r"load\(\s*" + Q + helpers + Q + r"\s*\)\s*\)\s*\(\s*" + Q + WT + r"v2/" + K + r"\.lisp" + Q)
reA_tf_any = re.compile(r"for\s*\(\s*(?:const|let)\s+(\w+)\s+of\s+([^)]{1,400}?)\)\s*\{?\s*await eval\(load\(" + Q + r"transferFile" + Q + r"\)\)\(([^;\n]{0,200}?)," + r"\s*" + Q + WT + r"v2/" + Q + r"\s*\+\s*\1\s*\)")
reA_tf = re.compile(r"load\(" + Q + r"transferFile" + Q + r"\)\)\(([^;\n]{0,200}?)," + r"\s*" + Q + WT + r"v2/" + K + r"\.lisp" + Q)
reA_cp = re.compile(r"\bcp\s+(?:-\w+\s+)*([^\s;&|\"'`]+)\s+" + WT + r"v2/" + K + r"\.lisp(?=[\s;&|\"'`]|$)")
reA_cp2 = re.compile(r"\bcp\s+(?:-\w+\s+)*((?:[^\s;&|\"'`]+\s+)+)" + WT + r"v2/?(?=[\s;&|\"'`]|$)")
reA_redir = re.compile(r">{1,2}\s*" + WT + r"v2/" + K + r"\.lisp")
reA_pt = re.compile(r"load\(" + Q + r"patchTrial" + Q + r"\)\)\(\s*" + Q + r"\." + Q + r"\s*,")
re_store = re.compile(r"store\(\s*" + Q + r"([\w\-]+)" + Q + r"\s*,")
stores = {}
A = []
tf_sources = collections.Counter()
for l in open(os.path.join(OUT, "tool_calls.jsonl")):
    d = json.loads(l)
    if d["name"] != "exec": continue
    inp = d["input"]
    for m in re_store.finditer(inp):
        stores[m.group(1)] = inp[m.end():m.end()+1500]
    if ".lisp" not in inp and "transferFile" not in inp: continue
    a = []
    for m in reA_patch.finditer(inp): a.append(("patch", m.group(2), ""))
    for m in reA_help.finditer(inp): a.append((m.group(1), m.group(2), ""))
    for m in reA_tf_any.finditer(inp):
        lst = m.group(2); src = m.group(3)
        mm = re.search(r"load\(" + Q + r"([\w\-]+)" + Q + r"\)", lst)
        text = stores.get(mm.group(1), "")[:1500] if mm and "[" not in lst else lst
        if mm and "[" not in lst:
            # cut at end of the store statement
            text = text.split("\n")[0]
        for f in re.findall(r"(?<![\w/\-])" + K + r"\.lisp", text): a.append(("transferFile", f, src[:80]))
        tf_sources[src[:60]] += 1
    for m in reA_tf.finditer(inp): a.append(("transferFile", m.group(2), m.group(1)[:80]))
    for m in reA_cp.finditer(inp): a.append(("cp", m.group(2), m.group(1)[:80]))
    for m in reA_cp2.finditer(inp):
        for f in re.findall(r"v2/" + K + r"\.lisp", m.group(1)): a.append(("cp", f, m.group(1)[:80]))
    for m in reA_redir.finditer(inp): a.append(("redir", m.group(1), ""))
    if reA_pt.search(inp):
        seg = inp[reA_pt.search(inp).end():][:6000]
        for f in re.findall(Q + K + r"\.lisp" + Q + r"\s*:\s*\[", seg): a.append(("patchTrial.", f, ""))
    if re.search(r"load\(" + Q + r"finalEdit" + Q + r"\)\)\(\s*\)", inp): a += [("finalEdit", "demand", ""), ("finalEdit", "synth", "")]
    if a: A.append({"line": d["line"], "ts": d["ts"], "ev": a})
json.dump(A, open(os.path.join(OUT, "kernel_edits_wt.json"), "w"))
percall = collections.Counter(); mech = collections.Counter(); first = {}; last = {}
for r in A:
    for f in {e[1] for e in r["ev"]}:
        percall[f] += 1; first.setdefault(f, r["ts"]); last[f] = r["ts"]
    for e in r["ev"]: mech[e[0]] += 1
print("working-tree kernel edit calls:", len(A), "file-touches:", sum(percall.values()))
print(dict(mech))
for f, n in percall.most_common(): print("%-16s %3d  first %s  last %s" % (f, n, first[f][5:16], last[f][5:16]))
print("transfer sources:", tf_sources.most_common(40))
# by hour (PST)
import datetime
byh = collections.Counter()
for r in A:
    t = datetime.datetime.strptime(r["ts"][:19], "%Y-%m-%dT%H:%M:%S") - datetime.timedelta(hours=8)
    byh[t.strftime("%d %H")] += 1
print(sorted(byh.items()))
