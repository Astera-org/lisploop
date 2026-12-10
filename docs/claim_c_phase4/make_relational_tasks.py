#!/usr/bin/env python3
"""Deterministic generator for Phase 4 (Full X9) keyless multi-space relational port-matching tasks.

Each task consists of 16 training instances and 100 held-out test instances.
In every instance, an input signal vector `a_vals` lives on a relational graph G = (V, E_G), while
a partner signal vector `b_vals` is observed on an unlabeled, node- and edge-permuted copy
H = pi(G) = (V, E_H) with NO node IDs and WITH degree ties (so unary degree or value sorting cannot
align V_G to V_H; 1-WL colour refinement + individualization on the relational store spaces recovers
the unique correspondence pi : V_G -> V_H).

Once aligned onto V_G via store `reindex`, the target node signal `y_vals` on V_G is a clean scalar
law f(a_v, b_{pi(v)}, deg_out(v)) synthesized by `v2/synth.lisp` (`solve-task`) with `*library* = '()`.
Zero domain rules or task ASTs are written into the output file.
"""
import random
import sys
from pathlib import Path


def make_asymmetric_digraph_with_degree_ties(n, rng):
    """Build an n-node digraph whose nodes all have out-degree in {1, 2} (heavy degree ties so
    1-step degree sorting is ambiguous), yet whose multi-hop 1-WL structure is asymmetric
    (trivial automorphism group: unique bijection pi)."""
    # Backbone directed path 0 -> 1 -> ... -> n-1 plus a deterministic-chord pattern broken at ends
    # with random extra chords, verified to have unique multi-hop 1-WL colours!
    for _ in range(200):
        edges = set()
        for i in range(n - 1):
            edges.add((i, i + 1))
        # Close cycle with chord (n-1 -> 0) and add ~n//2 chords creating out-degree 2 ties
        edges.add((n - 1, 0))
        extra_sources = rng.sample(range(n), k=max(3, n // 2))
        for u in extra_sources:
            candidates = [v for v in range(n) if v != u and (u, v) not in edges]
            if candidates:
                edges.add((u, rng.choice(candidates)))
        edge_list = sorted(edges)
        # Check 1-WL discreteness (every node gets a unique colour after <= n rounds, while round-1
        # out-degree has max class size >= 3 so degree alone NEVER keys the nodes!)
        out_deg = [0] * n
        in_deg = [0] * n
        out_nbrs = [[] for _ in range(n)]
        in_nbrs = [[] for _ in range(n)]
        for u, v in edge_list:
            out_deg[u] += 1
            in_deg[v] += 1
            out_nbrs[u].append(v)
            in_nbrs[v].append(u)
        deg_pairs = [(out_deg[i], in_deg[i]) for i in range(n)]
        if len(set(deg_pairs)) > n - 3:
            continue  # insist on genuine degree collisions!
        cols = [0] * n
        for _ in range(n + 1):
            keys = [
                (cols[i], tuple(sorted(cols[j] for j in out_nbrs[i])), tuple(sorted(cols[j] for j in in_nbrs[i])))
                for i in range(n)
            ]
            uniq = sorted(set(keys))
            new_cols = [uniq.index(k) for k in keys]
            if new_cols == cols:
                break
            cols = new_cols
        if len(set(cols)) == n:
            return edge_list, out_deg
    raise RuntimeError("Failed to generate asymmetric degree-tied digraph")


def run_1wl_digraph(n, edge_list):
    out_deg = [0] * n
    in_deg = [0] * n
    out_nbrs = [[] for _ in range(n)]
    in_nbrs = [[] for _ in range(n)]
    for u, v in edge_list:
        out_deg[u] += 1
        in_deg[v] += 1
        out_nbrs[u].append(v)
        in_nbrs[v].append(u)
    cols = [0] * n
    for _ in range(n + 1):
        keys = [
            (cols[i], tuple(sorted(cols[j] for j in out_nbrs[i])), tuple(sorted(cols[j] for j in in_nbrs[i])))
            for i in range(n)
        ]
        uniq = sorted(set(keys))
        new_cols = [uniq.index(k) for k in keys]
        if new_cols == cols:
            break
        cols = new_cols
    return cols, out_deg, in_deg


def make_symmetric_orbit_digraph_with_degree_ties(n, rng):
    """Build an n-node digraph (n >= 7) with non-trivial automorphism group Z_2 x Z_2 swapping
    disjoint twin pairs (0, 1) and (2, 3), plus cross-orbit degree ties (audit section 2.2 S3).
    1-WL stabilizes at n - 2 colour classes, requiring FIND-SPACE-MAP orbit individualization."""
    assert n >= 7
    for _ in range(300):
        edges = set()
        # Twin pair A = {0, 1}, twin pair B = {2, 3}, asymmetric backbone = {4..n-1}
        edges.update([(4, 0), (4, 1), (0, 5), (1, 5)])
        edges.update([(5, 2), (5, 3), (2, 6), (3, 6)])
        # Optional symmetric cross-edges so twin pairs have out-degree in {1, 2}
        if rng.random() < 0.6:
            tgt_a = rng.choice(range(4, n))
            if tgt_a != 5:
                edges.update([(0, tgt_a), (1, tgt_a)])
        if rng.random() < 0.6:
            tgt_b = rng.choice(range(4, n))
            if tgt_b != 6:
                edges.update([(2, tgt_b), (3, tgt_b)])
        # Directed cycle + random chords on backbone 4..n-1
        for i in range(4, n - 1):
            edges.add((i, i + 1))
        edges.add((n - 1, 4))
        for u in rng.sample(range(4, n), k=max(1, (n - 4) // 2)):
            cands = [v for v in range(4, n) if v != u and (u, v) not in edges]
            if cands:
                edges.add((u, rng.choice(cands)))
        edge_list = sorted(edges)
        cols, out_deg, in_deg = run_1wl_digraph(n, edge_list)
        deg_pairs = [(out_deg[i], in_deg[i]) for i in range(n)]
        # Require: (0,1) form an exact 2-orbit, (2,3) form a distinct 2-orbit, backbone nodes are
        # discrete, and cross-orbit degree collisions exist beyond the two twin pairs!
        if (
            cols[0] == cols[1]
            and cols[2] == cols[3]
            and cols[0] != cols[2]
            and len(set(cols)) == n - 2
            and len(set(deg_pairs)) <= n - 3
        ):
            return edge_list, out_deg, [(0, 1), (2, 3)]
    raise RuntimeError("Failed to generate symmetric-orbit degree-tied digraph")


FAMILIES = [
    # (family_name, task_specs: list of (task_name, fn(a, b, deg)))
    (
        "rel-linear",
        [
            ("rel-add", lambda a, b, d: a + b),
            ("rel-sub", lambda a, b, d: a - b),
            ("rel-2a-plus-b", lambda a, b, d: 2 * a + b),
            ("rel-a-minus-2b", lambda a, b, d: a - 2 * b),
            ("rel-sum-plus-deg", lambda a, b, d: a + b + d),
            ("rel-diff-minus-deg", lambda a, b, d: (a - b) - d),
        ],
    ),
    (
        "rel-Ring",
        [
            ("rel-prod", lambda a, b, d: a * b),
            ("rel-prod-plus-a", lambda a, b, d: a * b + a),
            ("rel-prod-minus-b", lambda a, b, d: a * b - b),
            ("rel-deg-scaled", lambda a, b, d: d * (a + b)),
            ("rel-sq-diff", lambda a, b, d: a * a - b),
            ("rel-affine-prod", lambda a, b, d: a * b + 1),
        ],
    ),
    (
        "rel-order",
        [
            ("rel-max", lambda a, b, d: a if a > b else b),
            ("rel-min", lambda a, b, d: a if a < b else b),
            ("rel-abs-gate", lambda a, b, d: a if 0 < b else 0),
            ("rel-clamp-pos", lambda a, b, d: b if a < b else 0),
            ("rel-eq-pick", lambda a, b, d: a + b if a == b else a - b),
            ("rel-deg-branch", lambda a, b, d: a + b if 1 < d else a),
        ],
    ),
    (
        "rel-sym-orbit",
        # Symmetric graphs WITH non-trivial automorphism orbits (e.g. twin leaves sharing identical
        # b-values on orbits, or asymmetric colored ports requiring individualization/1-WL!)
        [
            ("rel-port-diff", lambda a, b, d: b - a),
            ("rel-port-2b-a", lambda a, b, d: 2 * b - a),
            ("rel-port-prod-deg", lambda a, b, d: (a * d) + b),
            ("rel-port-zero-neg", lambda a, b, d: b if 0 < a else -b),
            ("rel-port-branch-inc", lambda a, b, d: a + 1 if a < b else b),
            ("rel-port-sum-sq", lambda a, b, d: b * b + a),
        ],
    ),
]


def make_instance(fn, rng, n_nodes=8, symmetric_orbits=False):
    if symmetric_orbits:
        edges_g, out_deg, twin_orbits = make_symmetric_orbit_digraph_with_degree_ties(n_nodes, rng)
    else:
        edges_g, out_deg = make_asymmetric_digraph_with_degree_ties(n_nodes, rng)
        twin_orbits = []
    perm = list(range(n_nodes))
    # Ensure non-identity permutation
    while perm == list(range(n_nodes)):
        rng.shuffle(perm)
    edges_h = [(perm[u], perm[v]) for (u, v) in edges_g]
    rng.shuffle(edges_h)

    a_vals = [rng.randint(-6, 6) for _ in range(n_nodes)]
    b_true_on_g = [rng.randint(-6, 6) for _ in range(n_nodes)]
    # Ensure at least 2 nodes test equality a == b != 0 so equality branches are well-supported
    eq_nodes = [4, 5] if symmetric_orbits and n_nodes >= 6 else ([0, 1] if n_nodes >= 4 else [])
    if len(eq_nodes) == 2:
        a_vals[eq_nodes[0]] = b_true_on_g[eq_nodes[0]] = rng.choice([-5, -3, 2, 4, 6])
        a_vals[eq_nodes[1]] = b_true_on_g[eq_nodes[1]] = rng.choice([-4, -2, 3, 5])
    # On graphs with non-trivial Aut(G), partner signal b must be Aut(G)-invariant on each orbit
    # so y_v = f(a_v, b_{pi(v)}, deg(v)) is gauge-invariant across all valid isomorphisms pi: G -> H.
    for u, v in twin_orbits:
        b_true_on_g[v] = b_true_on_g[u]
    b_on_h = [0] * n_nodes
    for u in range(n_nodes):
        b_on_h[perm[u]] = b_true_on_g[u]
    y_on_g = [fn(a_vals[u], b_true_on_g[u], out_deg[u]) for u in range(n_nodes)]

    g_src = [u for u, _ in edges_g]
    g_dst = [v for _, v in edges_g]
    h_src = [u for u, _ in edges_h]
    h_dst = [v for _, v in edges_h]
    return {
        "n": n_nodes,
        "g_src": g_src,
        "g_dst": g_dst,
        "h_src": h_src,
        "h_dst": h_dst,
        "a": a_vals,
        "b_h": b_on_h,
        "deg": out_deg,
        "y": y_on_g,
    }


def fmt_list(xs):
    return "(" + " ".join(str(x) for x in xs) + ")"


def fmt_inst(inst):
    return (
        f"(:n {inst['n']} :g-src {fmt_list(inst['g_src'])} :g-dst {fmt_list(inst['g_dst'])} "
        f":h-src {fmt_list(inst['h_src'])} :h-dst {fmt_list(inst['h_dst'])} "
        f":a {fmt_list(inst['a'])} :b-h {fmt_list(inst['b_h'])} "
        f":deg {fmt_list(inst['deg'])} :y {fmt_list(inst['y'])})"
    )


def main():
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent / "data"
    out_dir.mkdir(parents=True, exist_ok=True)
    rng = random.Random(20261211)
    lines = []
    total = 0
    for fam_Raw, specs in FAMILIES:
        fam = fam_Raw.lower()
        sym_p = fam == "rel-sym-orbit"
        for tname, fn in specs:
            train = [make_instance(fn, rng, n_nodes=7, symmetric_orbits=sym_p) for _ in range(6)]
            held = [make_instance(fn, rng, n_nodes=8, symmetric_orbits=sym_p) for _ in range(30)]
            tr_str = " ".join(fmt_inst(x) for x in train)
            he_str = " ".join(fmt_inst(x) for x in held)
            lines.append(f"(:name {tname} :family {fam} :train ({tr_str}) :held-out ({he_str}))")
            total += 1
    out_path = out_dir / "relational-ports.sexp"
    out_path.write_text("\n".join(lines) + "\n")
    print(f"Wrote {total} keyless relational port-alignment tasks (6x7=42 train nodes, 30x8=240 held-out nodes) to {out_path}")


if __name__ == "__main__":
    main()
