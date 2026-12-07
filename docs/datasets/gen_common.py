"""Shared by the generators: the v2 Python library, read-only, and the task-file writer."""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GATES = os.path.join(HERE, "..", "..", "v2", "gates")
sys.dont_write_bytecode = True
sys.path.insert(0, GATES)
import seqlib  # noqa: E402
from seqlib import L, I, OPSIG  # noqa: E402


def lisp(value):
    if isinstance(value, tuple):
        return "(" + " ".join(lisp(v) for v in value) + ")"
    return str(value)


def lisp_type(t):
    return "(:seq :int)" if t == L else ":int"


def names_in_scope():
    """The 51 functions of gates/library.sexp, in file order."""
    with open(os.path.join(GATES, "library.sexp")) as f:
        return re.findall(r"^\(:name (\S+)", f.read(), re.M)


def write_rows(out, key, rows):
    out.write("  %s (" % key)
    out.write("\n     ".join("((%s) %s)" % (" ".join(lisp(a) for a in args), lisp(y)) for args, y in rows))
    out.write(")\n")


def rows_of(term, env, leaves):
    column = seqlib.eval_term(term, env)
    return [(tuple(env[leaf][r] for leaf in leaves), column[r]) for r in range(len(column))]


def write_task(out, name, term, env, held_env, extra=""):
    leaves = sorted(set(seqlib.term_leaves(term)))
    out.write("(:name %s :operators %d :made-from \"%s\"%s\n  :uses (%s)\n  :params (%s)\n  :returns %s\n" % (
        name, len(seqlib.term_ops(term)), seqlib.term_str(term), extra,
        " ".join(seqlib.term_ops(term)),
        " ".join("(%s (:seq :int))" % leaf for leaf in leaves),
        lisp_type(seqlib.term_type(term))))
    write_rows(out, ":rows", rows_of(term, env, leaves))
    write_rows(out, ":held-out", rows_of(term, held_env, leaves))
    out.write(")\n")
