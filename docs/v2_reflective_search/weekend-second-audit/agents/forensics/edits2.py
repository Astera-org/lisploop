import json, re, collections, os
OUT = "/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics"
kern = sorted({f[:-5] for f in os.listdir("/home/tlh24/lisploop/v2") if f.endswith(".lisp")} | {"sketch","cache"}, key=len, reverse=True)
K = "(" + "|".join(re.escape(k) for k in kern) + ")"
WT = r"(?:/home/tlh24/lisploop/)?"
Q = r"""["'`]"""
helpers = r"(write|append|replacements|range|patchtext|bulkPatch|rawPatch|changeRange|appendBefore|replaceLines)"
reA_patch = re.compile(r"\*\*\* (Update|Add|Delete) File: " + WT + r"v2/" + K + r"\.lisp")
reA_help = re.compile(r"load\(\s*" + Q + helpers + Q + r"\s*\)\s*\)\s*\(\s*" + Q + WT + r"v2/" + K + r"\.lisp" + Q)
reA_tf_loop = re.compile(r"for\s*\(\s*(?:const|let)\s+(\w+)\s+of\s+\[([^\]]+)\]\s*\)\s*(?:\{)?\s*await eval\(load\(" + Q + r"transferFile" + Q + r"\)\)\([^;]*?" + Q + r"v2/" + Q + r"\s*\+\s*\1")
reA_tf = re.compile(r"load\(" + Q + r"transferFile" + Q + r"\)\)\([^;]*?," + r"\s*" + Q + WT + r"v2/" + K + r"\.lisp" + Q)
reA_cp = re.compile(r"\bcp\s+(?:-\w+\s+)*([^\s;&|\"'`]+)\s+" + WT + r"v2/" + K + r"\.lisp(?=[\s;&|\"'`]|$)")
reA_cp2 = re.compile(r"\bcp\s+(?:-\w+\s+)*((?:[^\s;&|\"'`]+\s+)+)" + WT + r"v2/?(?=[\s;&|\"'`]|$)")
reA_redir = re.compile(r">{1,2}\s*" + WT + r"v2/" + K + r"\.lisp")
# trial trees
reB_patch = re.compile(r"\*\*\* (Update|Add|Delete) File: ([^\n]*?)" + K + r"\.lisp")
reB_help = re.compile(r"load\(\s*" + Q + helpers + Q + r"\s*\)\s*\)\s*\(([^,\n]{0,160}?)" + K + r"\.lisp")
reB_keys = re.compile(Q + K + r"\.lisp" + Q + r"\s*:\s*\[")
A = []; B = []
for l in open(os.path.join(OUT, "tool_calls.jsonl")):
    d = json.loads(l)
    if d["name"] != "exec": continue
    inp = d["input"]
    if ".lisp" not in inp: continue
    a = []; b = []
    for m in reA_patch.finditer(inp): a.append(("patch", m.group(2)))
    for m in reA_help.finditer(inp): a.append((m.group(1), m.group(2)))
    for m in reA_tf_loop.finditer(inp):
        for f in re.findall(K + r"\.lisp", m.group(2)): a.append(("transferFile", f))
    for m in reA_tf.finditer(inp): a.append(("transferFile", m.group(1)))
    for m in reA_cp.finditer(inp): a.append(("cp", m.group(2)))
    for m in reA_cp2.finditer(inp):
        for f in re.findall(r"v2/" + K + r"\.lisp", m.group(1)): a.append(("cp", f))
    for m in reA_redir.finditer(inp): a.append(("redir", m.group(1)))
    if re.search(r"load\(" + Q + r"finalEdit" + Q + r"\)\)\(\s*\)", inp): a += [("finalEdit", "demand"), ("finalEdit", "synth")]
    for m in reB_patch.finditer(inp):
        pre = m.group(2)
        if re.fullmatch(WT + r"v2/", pre): continue
        if "docs/" in pre or "tests/" in pre or "gates/" in pre: continue
        b.append(("patch", m.group(3)))
    for m in reB_help.finditer(inp):
        pre = m.group(2)
        if re.fullmatch(r"\s*" + Q + WT + r"v2/", pre): continue
        if "docs/" in pre or "tests/" in pre or "gates/" in pre or "reportroot" in pre or "/tmp/r" in pre and "v2" not in pre: continue
        if "v2" not in pre and "dir" not in pre.lower() and "tree" not in pre.lower() and "d+" not in pre and "dst" not in pre: continue
        b.append((m.group(1), m.group(3)))
    for m in reB_keys.finditer(inp): b.append(("keys", m.group(1)))
    if a: A.append({"line": d["line"], "ts": d["ts"], "ev": a})
    if b: B.append({"line": d["line"], "ts": d["ts"], "ev": b})
json.dump({"A": A, "B": B}, open(os.path.join(OUT, "kernel_edits2.json"), "w"))
def summarize(X, name):
    calls = len(X)
    perfile = collections.Counter(); mech = collections.Counter(); percall = collections.Counter()
    for r in X:
        for f in {e[1] for e in r["ev"]}: percall[f] += 1
        for e in r["ev"]:
            perfile[e[1]] += 1; mech[e[0]] += 1
    print("==", name, "calls:", calls, "events:", sum(perfile.values()), dict(mech))
    print("  calls touching each file:", ", ".join("%s %d" % kv for kv in percall.most_common()))
summarize(A, "A working tree"); summarize(B, "B trial trees / edit specs")
