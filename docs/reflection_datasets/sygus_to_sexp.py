#!/usr/bin/env python3
"""Convert the SyGuS PBE-Strings / FlashFill benchmark (.sl files from ellisk42/ec/data/sygus)
into a v2 task file (sygus-strings.sexp), representing strings as ASCII (:seq :int) sequences
with ZERO string-specific primitives or constant-string hints ("without cheating" protocol).

    python3 -I sygus_to_sexp.py SYGUS-DIR OUT.sexp
"""
import os
import re
import sys

sygus_dir, out_path = sys.argv[1], sys.argv[2]

TOKEN_RE = re.compile(r'"(?:\\.|[^"\\])*"|\(|\)|;[^\n]*|[^\s()";]+')


def parse_sl(text):
    tokens = [t for t in TOKEN_RE.findall(text) if not t.startswith(";")]
    pos = 0
    forms = []

    def walk():
        nonlocal pos
        tok = tokens[pos]
        pos += 1
        if tok == "(":
            items = []
            while pos < len(tokens) and tokens[pos] != ")":
                items.append(walk())
            if pos < len(tokens):
                pos += 1
            return items
        if tok.startswith('"') and tok.endswith('"'):
            # Unescape basic SyGuS string escapes
            inner = tok[1:-1].replace('\\"', '"').replace("\\\\", "\\")
            return ("STR", inner)
        return ("SYM", tok)

    while pos < len(tokens):
        forms.append(walk())
    return forms


def val_to_lisp(kind_val):
    kind, val = kind_val
    if kind == "STR":
        return "(" + " ".join(str(ord(ch)) for ch in val) + ")", "(:seq :int)"
    if val in ("true", "false"):
        return ("t" if val == "true" else "nil"), ":bool"
    return str(int(val)), ":int"


written = 0
skipped_few = 0
with open(out_path, "w") as out:
    for fname in sorted(os.listdir(sygus_dir)):
        if not fname.endswith(".sl"):
            continue
        forms = parse_sl(open(os.path.join(sygus_dir, fname), errors="replace").read())
        declarative = False
        raw_examples = []
        seen = set()
        for e in forms:
            if not isinstance(e, list) or not e:
                continue
            if e[0] == ("SYM", "synth-fun"):
                if len(e) > 1 and e[1] != ("SYM", "f"):
                    declarative = True
                    break
            elif e[0] == ("SYM", "constraint") and len(e) >= 2 and isinstance(e[1], list):
                eq = e[1]
                if len(eq) == 3 and eq[0] == ("SYM", "=") and isinstance(eq[1], list) and eq[1]:
                    lhs, rhs = eq[1], eq[2]
                    # Function name is lhs[0]
                    args = tuple(lhs[1:])
                    if any(isinstance(a, list) for a in args) or isinstance(rhs, list):
                        declarative = True
                        break
                    key = (args, rhs)
                    if key not in seen:
                        seen.add(key)
                        raw_examples.append(key)
        if declarative or len(raw_examples) < 4:
            skipped_few += 1
            continue

        # Convert examples and verify uniform parameter/return types
        try:
            conv_rows = []
            param_types = None
            ret_type = None
            for args, rhs in raw_examples:
                ins_l, in_tys = [], []
                for a in args:
                    lv, lt = val_to_lisp(a)
                    ins_l.append(lv)
                    in_tys.append(lt)
                ov, ot = val_to_lisp(rhs)
                if param_types is None:
                    param_types = in_tys
                    ret_type = ot
                elif param_types != in_tys or ret_type != ot:
                    raise ValueError("inhomogeneous types")
                conv_rows.append(f"(({' '.join(ins_l)}) {ov})")
        except Exception:
            skipped_few += 1
            continue

        n = len(conv_rows)
        n_given = max(3, min(8, (2 * n) // 3))
        if n - n_given < 1:
            n_given = n - 1
        tname = re.sub(r"[^a-z0-9-]+", "-", os.path.splitext(fname)[0].lower()).strip("-")
        pdecl = " ".join(f"(x{i} {ty})" for i, ty in enumerate(param_types))
        out.write(f"(:name {tname} :family sygus-pbe\n  :params ({pdecl})\n  :returns {ret_type}\n")
        out.write("  :rows (%s)\n  :held-out (%s))\n" % (
            "\n     ".join(conv_rows[:n_given]),
            "\n     ".join(conv_rows[n_given:]),
        ))
        written += 1

print(f"SyGuS PBE-Strings written: {written} tasks (skipped {skipped_few} declarative/<4-row files) -> {out_path}")
