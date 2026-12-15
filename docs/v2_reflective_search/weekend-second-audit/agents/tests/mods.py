import sys, collections
NEW = "abstraction agenda bindings context coordinates demand forest function-space obligations observations positions productions required retries schemes sections separators transfer transport uniform validation witness".split()
head = set(l.split('\t')[1] for l in open('percheck_head.tsv') if not l.startswith('TOTAL'))
def load(fn, skip):
    d = collections.OrderedDict()
    for l in open(fn):
        p = l.rstrip('\n').split('\t')
        d[p[1]] = (p[0], {x.rsplit(':',1)[0]: int(x.rsplit(':',1)[1]) for x in p[skip:] if x})
    return d
st = load('deps_static.tsv', 2); dy = load('deps_dynamic.tsv', 4)
tests = list(st.keys())
print("tests", len(tests), "new", sum(1 for t in tests if t not in head))
print("\n== per new module: tests with static reference / tests that execute it (new tests | pre-existing tests)")
for m in NEW:
    s_new = [t for t in tests if m in st[t][1] and t not in head]
    s_old = [t for t in tests if m in st[t][1] and t in head]
    d_new = [t for t in tests if m in dy[t][1] and t not in head]
    d_old = [t for t in tests if m in dy[t][1] and t in head]
    print(f"{m:15s} static new={len(s_new):3d} old={len(s_old):3d} | dynamic new={len(d_new):3d} old={len(d_old):3d}")
# independence
def newmods(t, d): return sorted(m for m in d[t][1] if m in NEW)
ind_static = [t for t in tests if t not in head and not newmods(t, st)]
ind_dyn = [t for t in tests if t not in head and not newmods(t, dy)]
print("\nnew tests with no static reference to any new module:", len(ind_static))
for t in ind_static: print("   ", st[t][0], t, "dyn:", newmods(t, dy))
print("\nnew tests that execute no function of any new module:", len(ind_dyn))
for t in ind_dyn: print("   ", st[t][0], t)
old_dyn = [t for t in tests if t in head and newmods(t, dy)]
print("\npre-existing tests that execute functions of new modules:", len(old_dyn), "of", len(head))
c = collections.Counter()
for t in old_dyn:
    for m in newmods(t, dy): c[m]+=1
print(c.most_common())
old_st = [t for t in tests if t in head and newmods(t, st)]
print("pre-existing tests with static refs to new modules:", len(old_st), [(t, newmods(t, st)) for t in old_st])
# write full table
with open('deps_table.tsv','w') as f:
    for t in tests:
        f.write("\t".join([st[t][0], t, "new" if t not in head else "old", ",".join(newmods(t, st)) or "-", ",".join(f"{m}:{dy[t][1][m]}" for m in newmods(t, dy)) or "-"])+"\n")
