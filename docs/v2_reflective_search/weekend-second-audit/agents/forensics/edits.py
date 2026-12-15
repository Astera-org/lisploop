import json, re, collections, os, datetime
OUT = "/tmp/claude-1000/s/059147338321/scratchpad/agents/forensics"
kern = [f[:-5] for f in os.listdir("/home/tlh24/lisploop/v2") if f.endswith(".lisp")]
kern += ["cache", "repair", "policy"]  # possibly removed files; adjust later
kre = "|".join(sorted(set(kern), key=len, reverse=True))
# path token ending in v2/NAME.lisp (not tests/ or gates/)
path_re = re.compile(r'([\w\-\.\$\{\}/~"\'\+\(\) ]{0,80}?)\bv2/(' + kre + r')\.lisp')
patch_re = re.compile(r'\*\*\* (Update|Add|Delete) File: ([^\s\\`"\']*?)v2/(' + kre + r')\.lisp')
helper_re = re.compile(r'''load\(\s*["'`](write|append|replacements|docfile|sub|edit|rewrite|replace|splice|insert|patchfile|srcWrite|kwrite)["'`]\s*\)\s*\)\s*\(([^,]{0,200}?v2/(''' + kre + r''')\.lisp[^,]{0,40}?),''')
cp_re = re.compile(r'''\b(cp|mv|install)\s+(?:-\w+\s+)*([^\s;&|"'`]+(?:\s+[^\s;&|"'`]+)*?)\s+([^\s;&|"'`]*v2/(?:(''' + kre + r''')\.lisp)?)(?=[\s;&|"'`]|$)''')
redir_re = re.compile(r'''>{1,2}\s*([^\s;&|"'`]*v2/(''' + kre + r''')\.lisp)''')
sedi_re = re.compile(r'''\b(sed\s+-i[^;|&]*?|perl\s+-[0-9a-z]*i[^;|&]*?)\s([^\s;&|"'`]*v2/(''' + kre + r''')\.lisp)''')
rows = []
for l in open(os.path.join(OUT, "tool_calls.jsonl")):
    d = json.loads(l)
    if d["name"] != "exec": continue
    inp = d["input"]
    if "v2/" not in inp and "*** Begin Patch" not in inp: continue
    ev = []
    for m in patch_re.finditer(inp):
        ev.append(("patch:" + m.group(1), m.group(2), m.group(3)))
    for m in helper_re.finditer(inp):
        ev.append(("helper:" + m.group(1), m.group(2)[:120], m.group(3)))
    for m in redir_re.finditer(inp):
        ev.append(("redir", m.group(1), m.group(2)))
    for m in sedi_re.finditer(inp):
        ev.append(("sed-i", m.group(2), m.group(3)))
    for m in cp_re.finditer(inp):
        ev.append(("cp", (m.group(2) + " -> " + m.group(3))[:200], m.group(4) or "*"))
    if ev:
        rows.append({"line": d["line"], "ts": d["ts"], "ev": ev})
json.dump(rows, open(os.path.join(OUT, "kernel_edits.json"), "w"))
c = collections.Counter()
for r in rows:
    for e in r["ev"]:
        c[e[0]] += 1
print(c)
print(len(rows), "calls with candidate kernel writes")
