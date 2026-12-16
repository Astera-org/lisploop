"""Generate the Exact Discrete Physics, Dynamical Invariants & Reversible/Spectral Lattice suite.

    python3 gates/make-physics-tasks.py OUTPUT-DIRECTORY

Writes two pure I/O benchmark files (zero ASTs or hints shown to the solver):
  - physics-stage0.sexp : 11 elementary 1D field/lattice basis tasks (for closed-loop Pass 1 -> Pass 2
                          autonomous operator & symmetry discovery from *LIBRARY* = '()).
  - physics.sexp        : 140 tasks across 9 physical families (12 given rows, 100 held-out rows each),
                          testing Noether/scalar conservation laws, symplectic & Fredkin-Takesue
                          time-reversal, 1D continuity flux dual charts (div_flux <-> cum_flux),
                          4-site Walsh-Hadamard spectral scattering (wht4 <-> iwht4), separable
                          two-field quotient decoupling, and dissipative symmetry-broken controls.
"""
import os
import random
import sys

sys.dont_write_bytecode = True
ROWS, HELD_OUT = 12, 100


def lisp(val):
    if isinstance(val, (tuple, list)):
        return "(" + " ".join(lisp(v) for v in val) + ")"
    return str(int(val))


def cl_div(a, b):
    """Floor division matching v2's TEST-DIVISION-ROUNDS-DOWN-AS-MOD-DOES (Common Lisp FLOOR)."""
    return a // b


def cl_mod(a, b):
    return a % b


# --- Exact 1D lattice operators matching gates/physics-lib.sexp ---
def vec_add(a, b):
    n = min(len(a), len(b))
    return tuple(a[i] + b[i] for i in range(n))


def vec_sub(a, b):
    n = min(len(a), len(b))
    return tuple(a[i] - b[i] for i in range(n))


def vec_hadamard(a, b):
    n = min(len(a), len(b))
    return tuple(a[i] * b[i] for i in range(n))


def vec_neg(a):
    return tuple(-x for x in a)


def vec_scale2(a):
    return tuple(2 * x for x in a)


def spatial_rev(a):
    return tuple(reversed(a))


def ring_shift_r(a):
    n = len(a)
    return () if n == 0 else tuple(a[(i - 1) % n] for i in range(n))


def ring_shift_l(a):
    n = len(a)
    return () if n == 0 else tuple(a[(i + 1) % n] for i in range(n))


def cum_flux(a):
    acc, out = 0, []
    for x in a:
        acc += x
        out.append(acc)
    return tuple(out)


def div_flux(a):
    return tuple(a[0] if i == 0 else a[i] - a[i - 1] for i in range(len(a)))


def concat_fields(a, b):
    return tuple(a) + tuple(b)


def wht4(a):
    if len(a) < 4:
        return tuple(a)
    a0, a1, a2, a3 = a[0], a[1], a[2], a[3]
    head = (a0 + a1 + a2 + a3,
            a0 - a1 + a2 - a3,
            a0 + a1 - a2 - a3,
            a0 - a1 - a2 + a3)
    return head + tuple(a[4:])


def iwht4(a):
    if len(a) < 4:
        return tuple(a)
    a0, a1, a2, a3 = a[0], a[1], a[2], a[3]
    head = (cl_div(a0 + a1 + a2 + a3, 4),
            cl_div(a0 - a1 + a2 - a3, 4),
            cl_div(a0 + a1 - a2 - a3, 4),
            cl_div(a0 - a1 - a2 + a3, 4))
    return head + tuple(a[4:])


def write_rows(out, key, rows):
    out.write("  %s (" % key)
    out.write("\n     ".join("((%s) %s)" % (" ".join(lisp(a) for a in args), lisp(y))
                             for args, y in rows))
    out.write(")\n")


def write_task(out, name, family, scope, desc, params, returns, rows, held):
    assert len(set(y for _, y in rows)) >= 4, f"degenerate training outputs in {name}"
    out.write('(:name %s :family %s :scope %s\n  :made-from "%s"\n' % (
        name, family, scope, desc))
    out.write("  :params (%s)\n  :returns %s\n" % (
        " ".join("(%s %s)" % (p, t) for p, t in params), returns))
    write_rows(out, ":rows", rows)
    write_rows(out, ":held-out", held)
    out.write(")\n")


def draw_rows(rng, n_train, n_held, sampler):
    rows, seen = [], set()
    total = n_train + n_held
    tries = 0
    while len(rows) < total:
        tries += 1
        assert tries < 200000, "sampler stalled"
        item = sampler(rng)
        if item is None:
            continue
        args, y = item
        if args in seen and len(rows) < n_train:
            continue
        seen.add(args)
        rows.append((args, y))
        if len(rows) == n_train and len(set(v for _, v in rows)) < 4:
            rows, seen = [], set()
    return rows[:n_train], rows[n_train:]


def rand_vec(rng, lo_len=3, hi_len=7, span=6):
    n = rng.randint(lo_len, hi_len)
    return tuple(rng.randint(-span, span) for _ in range(n))


def nz_int(rng, lo=1, hi=8, signed=False):
    v = rng.randint(lo, hi)
    return -v if (signed and rng.random() < 0.5) else v


# ===========================================================================
# Stage 0: 11 Elementary 1D Field/Lattice Basis Tasks (*LIBRARY* = '())
# ===========================================================================
def build_stage0():
    specs = [
        ("vec_add", [("x0", "(:seq :int)"), ("x1", "(:seq :int)")],
         "1D field superposition a + b",
         lambda r: (lambda a, b: ((a, b), vec_add(a, b)))(
             rand_vec(r, 1, 6, 7), rand_vec(r, 1, 6, 7))),
        ("vec_sub", [("x0", "(:seq :int)"), ("x1", "(:seq :int)")],
         "1D field difference a - b",
         lambda r: (lambda a, b: ((a, b), vec_sub(a, b)))(
             rand_vec(r, 1, 6, 7), rand_vec(r, 1, 6, 7))),
        ("vec_hadamard", [("x0", "(:seq :int)"), ("x1", "(:seq :int)")],
         "pointwise field product a * b",
         lambda r: (lambda a, b: ((a, b), vec_hadamard(a, b)))(
             rand_vec(r, 1, 6, 6), rand_vec(r, 1, 6, 6))),
        ("vec_neg", [("x0", "(:seq :int)")],
         "field sign inversion -a",
         lambda r: (lambda a: ((a,), vec_neg(a)))(rand_vec(r, 2, 6, 8))),
        ("vec_scale2", [("x0", "(:seq :int)")],
         "field amplitude doubling 2a",
         lambda r: (lambda a: ((a,), vec_scale2(a)))(rand_vec(r, 2, 6, 8))),
        ("spatial_rev", [("x0", "(:seq :int)")],
         "1D spatial parity inversion",
         lambda r: (lambda a: ((a,), spatial_rev(a)))(rand_vec(r, 2, 6, 8))),
        ("ring_shift_r", [("x0", "(:seq :int)")],
         "periodic 1D ring right shift",
         lambda r: (lambda a: ((a,), ring_shift_r(a)))(rand_vec(r, 3, 6, 8))),
        ("ring_shift_l", [("x0", "(:seq :int)")],
         "periodic 1D ring left shift",
         lambda r: (lambda a: ((a,), ring_shift_l(a)))(rand_vec(r, 3, 6, 8))),
        ("cum_flux", [("x0", "(:seq :int)")],
         "discrete 1D spatial integral",
         lambda r: (lambda a: ((a,), cum_flux(a)))(rand_vec(r, 2, 6, 6))),
        ("div_flux", [("x0", "(:seq :int)")],
         "discrete 1D lattice divergence",
         lambda r: (lambda a: ((a,), div_flux(a)))(rand_vec(r, 2, 6, 6))),
        ("concat_fields", [("x0", "(:seq :int)"), ("x1", "(:seq :int)")],
         "1D interface concatenation",
         lambda r: (lambda a, b: ((a, b), concat_fields(a, b)))(
             rand_vec(r, 1, 4, 7), rand_vec(r, 1, 4, 7))),
    ]
    tasks = []
    for i, (nm, params, desc, fn) in enumerate(specs):
        rng = random.Random(f"phys-stage0-{nm}-{i}")
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, fn)
        tasks.append((nm, "stage0-basis", ":none", desc, params, "(:seq :int)", tr, ho))
    return tasks


# ===========================================================================
# Family 1: Elastic & Multi-Body Linear Momentum Conservation (20 tasks, :none)
# ===========================================================================
def fam_elastic_momentum():
    tasks = []
    rng = random.Random("phys-fam1-elastic-momentum")

    def sample_2body(r):
        m1, m2 = r.randint(1, 6), r.randint(1, 6)
        v1, u1 = r.randint(-8, 8), r.randint(-8, 8)
        u2_base = r.randint(-8, 8)
        # Ensure m1*(v1 - u1) is divisible by m2: set v1 = u1 + k*m2, u2 = v2 + k*m1
        k = nz_int(r, 1, 4, signed=True)
        v1 = u1 + k * m2
        v2 = u2_base - k * m1
        u2 = u2_base
        assert m1 * v1 + m2 * v2 == m1 * u1 + m2 * u2
        return m1, v1, m2, v2, u1, u2

    # 1-4: 2-body momentum balance m1*v1 + m2*v2 = m1*u1 + m2*u2 solved for u2, u1, v1, m2
    for tag, desc, pick in [
        ("u2", "m1*v1 + m2*v2 = m1*u1 + m2*u2 -> u2",
         lambda m1, v1, m2, v2, u1, u2: ((m1, v1, m2, v2, u1), u2)),
        ("u1", "m1*v1 + m2*v2 = m1*u1 + m2*u2 -> u1",
         lambda m1, v1, m2, v2, u1, u2: ((m1, v1, m2, v2, u2), u1)),
        ("v1", "m1*v1 + m2*v2 = m1*u1 + m2*u2 -> v1",
         lambda m1, v1, m2, v2, u1, u2: ((m1, m2, v2, u1, u2), v1)),
        ("m2", "m1*v1 + m2*v2 = m1*u1 + m2*u2 -> m2",
         lambda m1, v1, m2, v2, u1, u2: None if v2 == u2 else ((m1, v1, v2, u1, u2), m2)),
    ]:
        pnames = [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int"), ("x4", ":int")]
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, lambda r, p=pick: p(*sample_2body(r)))
        tasks.append((f"phys-mom-2body-{tag}", "elastic-momentum", ":none", desc, pnames, ":int", tr, ho))

    # 5-8: Hidden conserved total momentum m1*v1 + m2*v2 = P0 (for P0 in {12, -18, 24, 0})
    for idx, p0 in enumerate((12, -18, 24, 0)):
        def sp_const(r, p0=p0, solve_m2=(idx % 2 == 1)):
            m1, m2 = r.randint(1, 6), r.randint(1, 6)
            v2 = nz_int(r, 1, 7, signed=True)
            rem = p0 - m2 * v2
            if rem % m1 != 0:
                return None
            v1 = rem // m1
            return ((m1, v1, v2), m2) if solve_m2 else ((m1, v1, m2), v2)
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_const)
        pnames = [("x0", ":int"), ("x1", ":int"), ("x2", ":int")]
        tasks.append((f"phys-mom-const-{idx}", "elastic-momentum", ":none",
                      f"conserved total momentum m1*v1 + m2*v2 = {p0}", pnames, ":int", tr, ho))

    # 9-12: Impulse-momentum m*v0 + F*dt = m*v1 solved for v1, v0, F, m
    for tag, desc, pick in [
        ("v1", "m*v0 + F*dt = m*v1 -> v1", lambda m, v0, f, dt, v1: ((m, v0, f, dt), v1)),
        ("v0", "m*v0 + F*dt = m*v1 -> v0", lambda m, v0, f, dt, v1: ((m, v1, f, dt), v0)),
        ("force", "m*v0 + F*dt = m*v1 -> F", lambda m, v0, f, dt, v1: ((m, v0, v1, dt), f)),
        ("mass", "m*v0 + F*dt = m*v1 -> m", lambda m, v0, f, dt, v1: ((v0, v1, f, dt), m)),
    ]:
        def sp_imp(r, p=pick):
            m, dt = r.randint(1, 6), r.randint(1, 6)
            k = nz_int(r, 1, 5, signed=True)
            # F*dt = m*(v1 - v0): choose dv = k*dt, F = k*m
            v0 = r.randint(-8, 8)
            v1 = v0 + k * dt
            f = k * m
            return p(m, v0, f, dt, v1)
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_imp)
        pnames = [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int")]
        tasks.append((f"phys-impulse-{tag}", "elastic-momentum", ":none", desc, pnames, ":int", tr, ho))

    # 13-16: Perfectly inelastic coalescence (m1 + m2)*u = m1*v1 + m2*v2 solved for u, v1, v2, m2
    for tag, desc, pick in [
        ("u", "(m1+m2)*u = m1*v1 + m2*v2 -> u", lambda m1, v1, m2, v2, u: ((m1, v1, m2, v2), u)),
        ("v1", "(m1+m2)*u = m1*v1 + m2*v2 -> v1", lambda m1, v1, m2, v2, u: ((m1, m2, v2, u), v1)),
        ("v2", "(m1+m2)*u = m1*v1 + m2*v2 -> v2", lambda m1, v1, m2, v2, u: ((m1, v1, m2, u), v2)),
        ("m2", "(m1+m2)*u = m1*v1 + m2*v2 -> m2",
         lambda m1, v1, m2, v2, u: None if v2 == u else ((m1, v1, v2, u), m2)),
    ]:
        def sp_inel(r, p=pick):
            m1, m2 = r.randint(1, 6), r.randint(1, 6)
            u = r.randint(-7, 7)
            k = nz_int(r, 1, 4, signed=True)
            v1 = u + k * m2
            v2 = u - k * m1
            return p(m1, v1, m2, v2, u)
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_inel)
        pnames = [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int")]
        tasks.append((f"phys-coalesce-{tag}", "elastic-momentum", ":none", desc, pnames, ":int", tr, ho))

    # 17-18: 3-body zero-momentum decay m1*v1 + m2*v2 + m3*v3 = 0 -> v3, m3
    for tag, solve_m3 in [("v3", False), ("m3", True)]:
        def sp_decay(r, sm=solve_m3):
            m1, m2, m3 = r.randint(1, 7), r.randint(1, 7), r.randint(1, 8)
            v1, v2 = nz_int(r, 1, 7, signed=True), nz_int(r, 1, 7, signed=True)
            tot = -(m1 * v1 + m2 * v2)
            if tot == 0 or tot % m3 != 0:
                return None
            v3 = tot // m3
            return ((m1, v1, m2, v2, v3), m3) if sm else ((m1, v1, m2, v2, m3), v3)
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_decay)
        pnames = [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int"), ("x4", ":int")]
        tasks.append((f"phys-decay3-{tag}", "elastic-momentum", ":none",
                      f"3-body rest decay m1*v1 + m2*v2 + m3*v3 = 0 -> {tag}", pnames, ":int", tr, ho))

    # 19: Elastic relative velocity reversal u2 - u1 = v1 - v2 -> u2
    tr, ho = draw_rows(rng, ROWS, HELD_OUT,
                       lambda r: (lambda v1, v2, u1: ((v1, v2, u1), v1 - v2 + u1))(
                           r.randint(-9, 9), r.randint(-9, 9), r.randint(-9, 9)))
    tasks.append(("phys-elastic-relvel", "elastic-momentum", ":none",
                  "1D elastic relative velocity reversal u2 - u1 = v1 - v2",
                  [("x0", ":int"), ("x1", ":int"), ("x2", ":int")], ":int", tr, ho))

    # 20: Exact 1D elastic collision final velocity u1 = ((m1 - m2)*v1 + 2*m2*v2) / (m1 + m2)
    def sp_headon(r):
        m1, m2 = r.randint(1, 5), r.randint(1, 5)
        k = r.randint(-5, 5)
        v2 = r.randint(-7, 7)
        v1 = v2 + k * (m1 + m2)
        num = (m1 - m2) * v1 + 2 * m2 * v2
        assert num % (m1 + m2) == 0
        return ((m1, m2, v1, v2), num // (m1 + m2))
    tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_headon)
    tasks.append(("phys-elastic-headon-u1", "elastic-momentum", ":none",
                  "1D elastic head-on collision final velocity u1",
                  [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int")], ":int", tr, ho))
    return tasks


# ===========================================================================
# Family 2: Work-Energy, Rotational Torque & Orbital Angular Momentum (20 tasks)
# ===========================================================================
def fam_work_energy_torque():
    tasks = []
    rng = random.Random("phys-fam2-energy-torque")

    # 1-5: Rotational static torque balance F1*r1 + F2*r2 = F3*r3 (and constant net torque)
    for tag, desc, pick in [
        ("f3", "torque equilibrium F1*r1 + F2*r2 = F3*r3 -> F3",
         lambda f1, r1, f2, r2, f3, r3: ((f1, r1, f2, r2, r3), f3)),
        ("r3", "torque equilibrium F1*r1 + F2*r2 = F3*r3 -> r3",
         lambda f1, r1, f2, r2, f3, r3: ((f1, r1, f2, r2, f3), r3)),
        ("f1", "torque equilibrium F1*r1 + F2*r2 = F3*r3 -> F1",
         lambda f1, r1, f2, r2, f3, r3: ((r1, f2, r2, f3, r3), f1)),
        ("r1", "torque equilibrium F1*r1 + F2*r2 = F3*r3 -> r1",
         lambda f1, r1, f2, r2, f3, r3: ((f1, f2, r2, f3, r3), r1)),
    ]:
        def sp_trq(r, p=pick):
            f1, r1 = nz_int(r, 1, 7, signed=True), r.randint(1, 7)
            f2, r2 = nz_int(r, 1, 7, signed=True), r.randint(1, 7)
            r3 = r.randint(1, 7)
            tot = f1 * r1 + f2 * r2
            if tot == 0 or tot % r3 != 0:
                return None
            return p(f1, r1, f2, r2, tot // r3, r3)
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_trq)
        pnames = [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int"), ("x4", ":int")]
        tasks.append((f"phys-torque-{tag}", "work-energy-torque", ":none", desc, pnames, ":int", tr, ho))

    # 5: Center-of-mass / pivot fulcrum x_cm = (m1*x1 + m2*x2) / (m1 + m2)
    def sp_cm(r):
        m1, m2 = r.randint(1, 6), r.randint(1, 6)
        xcm = r.randint(-7, 7)
        k = nz_int(r, 1, 4, signed=True)
        return ((m1, xcm + k * m2, m2, xcm - k * m1), xcm)
    tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_cm)
    tasks.append(("phys-center-of-mass", "work-energy-torque", ":none",
                  "barycenter coordinate (m1*x1 + m2*x2)/(m1 + m2)",
                  [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int")], ":int", tr, ho))

    # 6-10: Work-potential-kinetic energy balance E0 + F*d = E1 and m*g*h0 + W = m*g*h1
    for tag, desc, pick in [
        ("force", "work-energy E0 + F*d = E1 -> F",
         lambda e0, f, d, e1: ((e0, d, e1), f)),
        ("disp", "work-energy E0 + F*d = E1 -> d",
         lambda e0, f, d, e1: ((e0, f, e1), d)),
        ("e0", "work-energy E0 + F*d = E1 -> E0",
         lambda e0, f, d, e1: ((f, d, e1), e0)),
    ]:
        def sp_we(r, p=pick):
            e0 = r.randint(-20, 20)
            f, d = nz_int(r, 1, 8, signed=True), nz_int(r, 1, 8, signed=True)
            return p(e0, f, d, e0 + f * d)
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_we)
        tasks.append((f"phys-work-energy-{tag}", "work-energy-torque", ":none", desc,
                      [("x0", ":int"), ("x1", ":int"), ("x2", ":int")], ":int", tr, ho))

    # Gravitational potential + work m*g*h0 + F*d = m*g*h1 -> h1 and F (g_eff absorbed into weight w = m*g)
    for tag, solve_f in [("h1", False), ("f", True)]:
        def sp_grav(r, sf=solve_f):
            w, d = r.randint(1, 7), r.randint(1, 7)
            h0 = r.randint(-6, 8)
            k = nz_int(r, 1, 5, signed=True)
            h1 = h0 + k * d
            f = k * w
            return ((w, h0, h1, d), f) if sf else ((w, h0, f, d), h1)
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_grav)
        tasks.append((f"phys-grav-work-{tag}", "work-energy-torque", ":none",
                      f"gravitational work-potential balance w*h0 + F*d = w*h1 -> {tag}",
                      [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int")], ":int", tr, ho))

    # 11-15: Galilean / mechanical energy v0^2 + 2*g*h0 = v1^2 + 2*g*h1 and conserved Hamiltonian
    def sp_gal_v1sq(r):
        v0 = r.randint(0, 8)
        g = r.randint(1, 5)
        h0, h1 = r.randint(0, 8), r.randint(0, 8)
        v1sq = v0 * v0 + 2 * g * (h0 - h1)
        return None if v1sq < 0 else ((v0, g, h0, h1), v1sq)
    tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_gal_v1sq)
    tasks.append(("phys-galilean-v1sq", "work-energy-torque", ":none",
                  "energy conservation v1^2 = v0^2 + 2*g*(h0 - h1)",
                  [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int")], ":int", tr, ho))

    def sp_gal_h1(r):
        g = r.randint(1, 5)
        v0, v1 = r.randint(1, 9), r.randint(1, 9)
        dv2 = v0 * v0 - v1 * v1
        if dv2 == 0 or dv2 % (2 * g) != 0:
            return None
        h0 = r.randint(1, 10)
        return ((v0, v1, g, h0), h0 + dv2 // (2 * g))
    tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_gal_h1)
    tasks.append(("phys-galilean-h1", "work-energy-torque", ":none",
                  "energy conservation v0^2 + 2*g*h0 = v1^2 + 2*g*h1 -> h1",
                  [("x0", ":int"), ("x1", ":int"), ("x2", ":int"), ("x3", ":int")], ":int", tr, ho))

    # Conserved oscillator energy K + k*x^2 = E0 (hidden constant E0 in {36, 50, 64})
    for idx, e0 in enumerate((36, 50, 64)):
        def sp_osc_e(r, e0=e0, solve_k=(idx == 2)):
            x = nz_int(r, 1, 5, signed=True)
            k = r.randint(1, 6)
            kin = e0 - k * x * x
            return ((kin, x), k) if solve_k else ((k, x), kin)
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_osc_e)
        tasks.append((f"phys-conserved-energy-{idx}", "work-energy-torque", ":none",
                      f"conserved mechanical energy K + k*x^2 = {e0}",
                      [("x0", ":int"), ("x1", ":int")], ":int", tr, ho))

    # 16-20: 2D orbital angular momentum conservation Lz = x0*py0 - y0*px0 = x1*py1 - y1*px1
    for tag, desc, pick in [
        ("py1", "angular momentum x0*py0 - y0*px0 = x1*py1 - y1*px1 -> py1",
         lambda x0, y0, px0, py0, x1, y1, px1, py1: ((x0, y0, px0, py0, x1, y1, px1), py1)),
        ("px1", "angular momentum x0*py0 - y0*px0 = x1*py1 - y1*px1 -> px1",
         lambda x0, y0, px0, py0, x1, y1, px1, py1: ((x0, y0, px0, py0, x1, y1, py1), px1)),
        ("lz-const1", "central-force conserved Lz = x*py - y*px = 18 -> py",
         None),
        ("lz-const2", "central-force conserved Lz = x*py - y*px = -24 -> px",
         None),
        ("virial", "2D virial / dot-product invariant x0*px0 + y0*py0 = x1*px1 + y1*py1 -> py1",
         None),
    ]:
        if tag in ("py1", "px1"):
            def sp_lz(r, p=pick):
                x0, y0 = nz_int(r, 1, 6, signed=True), nz_int(r, 1, 6, signed=True)
                px0, py0 = r.randint(-6, 6), r.randint(-6, 6)
                lz = x0 * py0 - y0 * px0
                x1, y1 = nz_int(r, 1, 6, signed=True), nz_int(r, 1, 6, signed=True)
                px1 = r.randint(-6, 6)
                num = lz + y1 * px1
                if num % x1 != 0:
                    return None
                return p(x0, y0, px0, py0, x1, y1, px1, num // x1)
            pnames = [(f"x{i}", ":int") for i in range(7)]
            tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_lz)
        elif tag == "lz-const1":
            def sp_lzc1(r):
                x, y = nz_int(r, 1, 6, signed=True), nz_int(r, 1, 6, signed=True)
                px = r.randint(-6, 6)
                if (18 + y * px) % x != 0:
                    return None
                return ((x, y, px), (18 + y * px) // x)
            pnames = [("x0", ":int"), ("x1", ":int"), ("x2", ":int")]
            tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_lzc1)
        elif tag == "lz-const2":
            def sp_lzc2(r):
                x, y = nz_int(r, 1, 6, signed=True), nz_int(r, 1, 6, signed=True)
                py = r.randint(-6, 6)
                if (x * py + 24) % y != 0:
                    return None
                return ((x, y, py), (x * py + 24) // y)
            pnames = [("x0", ":int"), ("x1", ":int"), ("x2", ":int")]
            tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_lzc2)
        else:
            def sp_vir(r):
                x0, px0 = r.randint(-6, 6), r.randint(-6, 6)
                y0, py0 = r.randint(-6, 6), r.randint(-6, 6)
                x1, px1 = r.randint(-6, 6), r.randint(-6, 6)
                y1 = nz_int(r, 1, 6, signed=True)
                rem = x0 * px0 + y0 * py0 - x1 * px1
                if rem % y1 != 0:
                    return None
                return ((x0, px0, y0, py0, x1, px1, y1), rem // y1)
            pnames = [(f"x{i}", ":int") for i in range(7)]
            tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_vir)
        tasks.append((f"phys-angmom-{tag}", "work-energy-torque", ":none", desc, pnames, ":int", tr, ho))
    return tasks


# ===========================================================================
# Family 3: Circuits (Kirchhoff/Wheatstone), Ideal Gas & Thin-Lens Optics (18 tasks)
# ===========================================================================
def fam_circuits_gas_optics():
    tasks = []
    rng = random.Random("phys-fam3-circuits-gas-optics")

    # 1-4: Kirchhoff voltage loop V = I1*R1 + I2*R2 (and hidden source V0 = 30)
    for tag, desc, fn in [
        ("kvl-i2", "Kirchhoff voltage loop V = I1*R1 + I2*R2 -> I2",
         lambda r: (lambda i1, r1, i2, r2: ((i1 * r1 + i2 * r2, i1, r1, r2), i2))(
             r.randint(-6, 6), r.randint(1, 7), nz_int(r, 1, 7, signed=True), r.randint(1, 7))),
        ("kvl-r2", "Kirchhoff voltage loop V = I1*R1 + I2*R2 -> R2",
         lambda r: (lambda i1, r1, i2, r2: ((i1 * r1 + i2 * r2, i1, r1, i2), r2))(
             r.randint(-6, 6), r.randint(1, 7), nz_int(r, 1, 7, signed=True), r.randint(1, 7))),
        ("kvl-const-v", "constant-battery Kirchhoff loop I1*R1 + I2*R2 = 30 -> I2",
         lambda r: (lambda i1, r1, r2: None if (30 - i1 * r1) % r2 != 0 else ((i1, r1, r2), (30 - i1 * r1) // r2))(
             r.randint(-5, 6), r.randint(1, 6), r.randint(1, 6))),
        ("kcl-4branch", "Kirchhoff node current sum I1 + I2 = I3 + I4 -> I4",
         lambda r: (lambda i1, i2, i3: ((i1, i2, i3), i1 + i2 - i3))(
             r.randint(-12, 12), r.randint(-12, 12), r.randint(-12, 12))),
    ]:
        nargs = 3 if tag in ("kvl-const-v", "kcl-4branch") else 4
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, fn)
        tasks.append((f"phys-circuit-{tag}", "circuits-gas-optics", ":none", desc,
                      [(f"x{i}", ":int") for i in range(nargs)], ":int", tr, ho))

    # 5-8: Wheatstone bridge R1*R4 = R2*R3, transformer N1*I1 = N2*I2, charge sharing C1*V1 + C2*V2 = (C1+C2)*Vf
    for tag, desc, nargs, fn in [
        ("wheatstone-r4", "Wheatstone bridge null balance R1*R4 = R2*R3 -> R4", 3,
         lambda r: (lambda r1, k, r3: ((r1, k * r1, r3), k * r3) if (r1 * k * r3) % r1 == 0 else None)(
             r.randint(1, 7), r.randint(1, 6), r.randint(1, 7))),
        ("wheatstone-r2", "Wheatstone bridge null balance R1*R4 = R2*R3 -> R2", 3,
         lambda r: (lambda r3, k, r4: ((k * r3, r3, r4), k * r4))(
             r.randint(1, 7), r.randint(1, 6), r.randint(1, 7))),
        ("cap-share-vf", "capacitor charge conservation (C1+C2)*Vf = C1*V1 + C2*V2 -> Vf", 4,
         lambda r: (lambda c1, c2, vf, k: ((c1, vf + k * c2, c2, vf - k * c1), vf))(
             r.randint(1, 6), r.randint(1, 6), r.randint(-8, 8), nz_int(r, 1, 4, signed=True))),
        ("cap-share-v2", "capacitor charge conservation C1*V1 + C2*V2 = (C1+C2)*Vf -> V2", 4,
         lambda r: (lambda c1, c2, vf, k: ((c1, vf + k * c2, c2, vf), vf - k * c1))(
             r.randint(1, 6), r.randint(1, 6), r.randint(-8, 8), nz_int(r, 1, 4, signed=True))),
    ]:
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, fn)
        tasks.append((f"phys-circuit-{tag}", "circuits-gas-optics", ":none", desc,
                      [(f"x{i}", ":int") for i in range(nargs)], ":int", tr, ho))

    # 9-13: Boyle-Charles ideal gas P1*V1 = P2*V2, isothermal P*V = C0, & combined P1*V1*T2 = P2*V2*T1
    for tag, desc, nargs, fn in [
        ("boyle-p2", "isothermal Boyle law P1*V1 = P2*V2 -> P2", 3,
         lambda r: (lambda v2, k, v1: ((k * v2, v1, v2), k * v1))(
             r.randint(1, 7), r.randint(1, 6), r.randint(1, 7))),
        ("boyle-const", "isothermal conserved P*V = 72 -> P", 1,
         lambda r: (lambda v: ((v,), 72 // v))(r.choice([1, 2, 3, 4, 6, 8, 9, 12, 18, 24, 36, 72]))),
        ("gas-combined-p2", "combined ideal gas law P1*V1*T2 = P2*V2*T1 -> P2", 5,
         lambda r: (lambda v2, t1, k, v1, t2: ((k * v2 * t1, v1, t1, v2, t2), k * v1 * t2))(
             r.randint(1, 4), r.randint(1, 4), r.randint(1, 4), r.randint(1, 5), r.randint(1, 5))),
        ("continuity-pipe-v3", "branched pipe continuity A1*v1 + A2*v2 = A3*v3 -> v3", 5,
         lambda r: (lambda a1, v1, a2, v2, a3: None if (a1 * v1 + a2 * v2) % a3 != 0 else
                    ((a1, v1, a2, v2, a3), (a1 * v1 + a2 * v2) // a3))(
             r.randint(1, 6), r.randint(1, 8), r.randint(1, 6), r.randint(1, 8), r.randint(1, 6))),
        ("hydrostatic-h2", "U-tube hydrostatic balance P1 + rho1*h1 = P2 + rho2*h2 -> h2", 5,
         lambda r: (lambda p2, rho1, h1, rho2, h2: ((p2 + rho2 * h2 - rho1 * h1, rho1, h1, p2, rho2), h2))(
             r.randint(1, 10), r.randint(1, 6), r.randint(1, 8), r.randint(1, 6), r.randint(1, 8))),
    ]:
        # boyle-const has 12 divisors of 72; add signed divisors if needed for 12+100 rows!
        if tag == "boyle-const":
            divs = [d for d in range(-72, 73) if d != 0 and 72 % d == 0]
            r2 = random.Random("boyle-const-72")
            r2.shuffle(divs)
            tr = [((d,), 72 // d) for d in divs[:12]]
            ho = [((divs[i % len(divs)],), 72 // divs[i % len(divs)]) for i in range(12, 112)]
        else:
            tr, ho = draw_rows(rng, ROWS, HELD_OUT, fn)
        tasks.append((f"phys-thermo-{tag}", "circuits-gas-optics", ":none", desc,
                      [(f"x{i}", ":int") for i in range(nargs)], ":int", tr, ho))

    # 14-18: Thin-lens Newtonian optics (do - f)*(di - f) = f^2 & Snell/acoustic invariants
    for tag, desc, nargs, fn in [
        ("newton-lens-xi", "Newtonian thin-lens conjugate xo * xi = f^2 -> xi", 2,
         lambda r: (lambda m, k: ((m, m * k), m * k * k))(r.randint(1, 6), r.randint(1, 6))),
        ("thin-lens-di", "Gaussian thin-lens (do - f)*(di - f) = f^2 -> di", 2,
         lambda r: (lambda m, k: ((m + m * k, m * k), m * k + m * k * k))(r.randint(1, 5), r.randint(1, 5))),
        ("doppler-diff", "beat / interferometric frequency conservation f1 + f2 = f3 + f4 -> f4", 3,
         lambda r: (lambda a, b, c: ((a, b, c), a + b - c))(
             r.randint(1, 20), r.randint(1, 20), r.randint(1, 20))),
        ("snell-index", "discrete Snell momentum n1 * s1 = n2 * s2 -> s2", 3,
         lambda r: (lambda n2, k, s1: ((k * n2, s1, n2), k * s1))(
             r.randint(1, 6), r.randint(1, 6), nz_int(r, 1, 7, signed=True))),
        ("calorimetry-tf", "calorimetry thermal equilibrium (c1 + c2)*Tf = c1*T1 + c2*T2 -> Tf", 4,
         lambda r: (lambda c1, c2, tf, k: ((c1, tf + k * c2, c2, tf - k * c1), tf))(
             r.randint(1, 6), r.randint(1, 6), r.randint(-5, 15), nz_int(r, 1, 4, signed=True))),
    ]:
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, fn)
        tasks.append((f"phys-optics-{tag}", "circuits-gas-optics", ":none", desc,
                      [(f"x{i}", ":int") for i in range(nargs)], ":int", tr, ho))
    return tasks


# ===========================================================================
# Family 4: Symplectic Leapfrog / Stormer-Verlet & Time-Reversal (14 tasks)
# ===========================================================================
def fam_symplectic_dynamics():
    tasks = []
    rng = random.Random("phys-fam4-symplectic")

    # Stormer-Verlet map: p1 = p0 - k*q0, q1 = q0 + p1 = (1-k)*q0 + p0
    # Exact inverse (det J = 1): q0 = q1 - p1, p0 = p1 + k*(q1 - p1)
    # Exact conserved discrete Hamiltonian: H(q, p) = p^2 + k*q^2 - k*q*p
    scalar_specs = [
        ("verlet-fwd-q1", "Stormer-Verlet forward position q_{t+1} = q_t + p_t - k*q_t", 3,
         lambda r: (lambda q, p, k: ((q, p, k), q + p - k * q))(
             r.randint(-8, 8), r.randint(-8, 8), r.randint(1, 5))),
        ("verlet-fwd-p1", "Stormer-Verlet forward momentum p_{t+1} = p_t - k*q_t", 3,
         lambda r: (lambda q, p, k: ((q, p, k), p - k * q))(
             r.randint(-8, 8), r.randint(-8, 8), r.randint(1, 5))),
        ("verlet-rev-q0", "Time-reversed Stormer-Verlet past position q_{t-1} = q_t - p_t", 2,
         lambda r: (lambda q1, p1: ((q1, p1), q1 - p1))(r.randint(-10, 10), r.randint(-10, 10))),
        ("verlet-rev-p0-k1", "Time-reversed Stormer-Verlet past momentum (k=1): p_{t-1} = q_t", 2,
         lambda r: (lambda q1, p1: ((q1, p1), p1 + (q1 - p1)))(r.randint(-10, 10), r.randint(-10, 10))),
        ("verlet-rev-p0", "Time-reversed Stormer-Verlet past momentum p_{t-1} = p_t + k*(q_t - p_t)", 3,
         lambda r: (lambda q1, p1, k: ((q1, p1, k), p1 + k * (q1 - p1)))(
             r.randint(-8, 8), r.randint(-8, 8), r.randint(1, 5))),
        ("verlet-hamiltonian-k1", "Symplectic conserved shadow Hamiltonian H = p^2 + q^2 - q*p", 2,
         lambda r: (lambda q, p: ((q, p), p * p + q * q - q * p))(r.randint(-8, 8), r.randint(-8, 8))),
        ("verlet-hamiltonian", "Symplectic shadow Hamiltonian H = p^2 + k*q^2 - k*q*p", 3,
         lambda r: (lambda q, p, k: ((q, p, k), p * p + k * q * q - k * q * p))(
             r.randint(-6, 6), r.randint(-6, 6), r.randint(1, 4))),
        ("verlet-2step-q2-k1", "2-step Stormer-Verlet position (k=1): q_{t+2} = p_t - q_t", 2,
         lambda r: (lambda q0, p0: ((q0, p0), (q0 + p0 - q0) + ((p0 - q0) - (q0 + p0 - q0))))(
             r.randint(-9, 9), r.randint(-9, 9))),
    ]
    for nm, desc, nargs, fn in scalar_specs:
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, fn)
        tasks.append((f"phys-{nm}", "symplectic-dynamics", ":none", desc,
                      [(f"x{i}", ":int") for i in range(nargs)], ":int", tr, ho))

    # Trajectory sequence recurrences (:scope :none, returns (:seq :int))
    def ballistic_traj(r):
        q0, v, n = r.randint(-6, 6), nz_int(r, 1, 5, signed=True), r.randint(2, 7)
        return ((q0, v, n), tuple(q0 + i * v for i in range(n)))

    def damped_alt_traj(r):
        a0, d, n = nz_int(r, 1, 7, signed=True), r.randint(-4, 4), r.randint(2, 7)
        out = [a0]
        for _ in range(n - 1):
            out.append(-out[-1] + d)
        return ((a0, d, n), tuple(out))

    def forced_accum_traj(r):
        q0 = r.randint(-5, 5)
        forces = rand_vec(r, 2, 6, 6)
        out, cur = [], q0
        for f in forces:
            cur = cur + f
            out.append(cur)
        return ((q0, forces), tuple(out))

    tr, ho = draw_rows(rng, ROWS, HELD_OUT, ballistic_traj)
    tasks.append(("phys-traj-ballistic", "symplectic-dynamics", ":none",
                  "1D inertial trajectory q_i = q_0 + i*v",
                  [("x0", ":int"), ("x1", ":int"), ("x2", ":int")], "(:seq :int)", tr, ho))

    tr, ho = draw_rows(rng, ROWS, HELD_OUT, damped_alt_traj)
    tasks.append(("phys-traj-driven-flip", "symplectic-dynamics", ":none",
                  "driven sign-reversing oscillator recurrence q_i = -q_{i-1} + d",
                  [("x0", ":int"), ("x1", ":int"), ("x2", ":int")], "(:seq :int)", tr, ho))

    tr, ho = draw_rows(rng, ROWS, HELD_OUT, forced_accum_traj)
    tasks.append(("phys-traj-impulse-integrator", "symplectic-dynamics", ":none",
                  "discrete momentum trajectory p_i = p_{i-1} + F_i",
                  [("x0", ":int"), ("x1", "(:seq :int)")], "(:seq :int)", tr, ho))

    # 1D lattice symplectic leapfrog steps (:scope :library)
    for nm, desc, fn in [
        ("lattice-leapfrog-p1", "1D ring lattice momentum kick p1 = p0 + (T_+ q0 - q0)",
         lambda q0, p0: vec_add(p0, vec_sub(ring_shift_r(q0), q0))),
        ("lattice-leapfrog-rev-p0", "Time-reversed 1D ring momentum recovery p0 = p1 - (T_+ q0 - q0)",
         lambda q0, p1: vec_sub(p1, vec_sub(ring_shift_r(q0), q0))),
        ("lattice-leapfrog-rev-q0", "Time-reversed 1D drift position recovery q0 = q1 - p1",
         lambda q1, p1: vec_sub(q1, p1)),
    ]:
        def sp_lat(r, f=fn):
            n = r.randint(3, 6)
            a, b = rand_vec(r, n, n, 6), rand_vec(r, n, n, 6)
            return ((a, b), f(a, b))
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_lat)
        tasks.append((f"phys-{nm}", "symplectic-dynamics", ":library", desc,
                      [("x0", "(:seq :int)"), ("x1", "(:seq :int)")], "(:seq :int)", tr, ho))
    return tasks


# ===========================================================================
# Family 5: 1D Lattice Continuity & Flux Conservation d_t rho + div J = 0 (16 tasks)
# ===========================================================================
def fam_continuity_flux():
    tasks = []
    rng = random.Random("phys-fam5-continuity-flux")
    # Every task here involves the discrete continuity equation rho1 = rho0 - div_flux(J)
    # or equivalently M1 = M0 - J where M = cum_flux(rho).
    two_arg_specs = [
        ("cont-fwd-rho1", "continuity forward density rho1 = rho0 - div(J)",
         lambda a, b: vec_sub(a, div_flux(b))),
        ("cont-rev-rho0", "continuity backward density rho0 = rho1 + div(J)",
         lambda a, b: vec_add(a, div_flux(b))),
        ("cont-infer-flux", "inverse continuity flux inference J = cum_flux(rho0 - rho1)",
         lambda r0, r1: cum_flux(vec_sub(r0, r1))),
        ("cont-infer-negflux", "reverse-oriented flux inference -J = cum_flux(rho1 - rho0)",
         lambda r0, r1: cum_flux(vec_sub(r1, r0))),
        ("cont-source-flux", "continuity with doubled source J = cum_flux(2*rho0 - rho1)",
         lambda r0, r1: cum_flux(vec_sub(vec_scale2(r0), r1))),
        ("cont-parity-flux", "parity-reflected continuity flux P(J) = spatial_rev(cum_flux(rho0 - rho1))",
         lambda r0, r1: spatial_rev(cum_flux(vec_sub(r0, r1)))),
        ("cont-shifted-flux", "ring-advected continuity flux T_+(J) = ring_shift_r(cum_flux(rho0 - rho1))",
         lambda r0, r1: ring_shift_r(cum_flux(vec_sub(r0, r1)))),
        ("cont-dual-mass-diff", "local flux from cumulative mass charts div_flux(M0) - div_flux(M1)",
         lambda m0, m1: vec_sub(div_flux(m0), div_flux(m1))),
        ("cont-dual-charge-prod", "dual mass-chart nonlinear coupling div_flux(cum_flux(a) * cum_flux(b))",
         lambda a, b: div_flux(vec_hadamard(cum_flux(a), cum_flux(b)))),
        ("cont-dual-flux-prod", "density product transported to mass chart cum_flux(div_flux(a) * div_flux(b))",
         lambda a, b: cum_flux(vec_hadamard(div_flux(a), div_flux(b)))),
        ("cont-advect-div", "upwind ring advection rho1 = rho0 - (rho0 - T_+ rho0) + div(J) -> infer J",
         lambda r1, adv: cum_flux(vec_sub(r1, ring_shift_r(adv)))),
        ("cont-mirror-balance", "mirror-antisymmetric charge balance cum_flux(rho + spatial_rev(src))",
         lambda rho, src: cum_flux(vec_add(rho, spatial_rev(src)))),
    ]
    for nm, desc, fn in two_arg_specs:
        def sp2(r, f=fn):
            n = r.randint(3, 6)
            a, b = rand_vec(r, n, n, 4), rand_vec(r, n, n, 4)
            return ((a, b), f(a, b))
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp2)
        tasks.append((f"phys-{nm}", "continuity-flux", ":library", desc,
                      [("x0", "(:seq :int)"), ("x1", "(:seq :int)")], "(:seq :int)", tr, ho))

    one_arg_specs = [
        ("cont-self-potential", "quadratic mass-chart self-interaction div_flux(cum_flux(rho)^2)",
         lambda a: div_flux(vec_hadamard(cum_flux(a), cum_flux(a)))),
        ("cont-right-cumflux", "right-to-left cumulative charge spatial_rev(cum_flux(spatial_rev(rho)))",
         lambda a: spatial_rev(cum_flux(spatial_rev(a)))),
        ("cont-right-divflux", "right-to-left discrete divergence spatial_rev(div_flux(spatial_rev(J)))",
         lambda a: spatial_rev(div_flux(spatial_rev(a)))),
        ("cont-laplacian-ring", "1D discrete ring Laplacian (T_- u - u) - (u - T_+ u)",
         lambda a: vec_sub(vec_add(ring_shift_l(a), ring_shift_r(a)), vec_scale2(a))),
    ]
    for nm, desc, fn in one_arg_specs:
        def sp1(r, f=fn):
            a = rand_vec(r, 3, 6, 4)
            return ((a,), f(a))
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp1)
        tasks.append((f"phys-{nm}", "continuity-flux", ":library", desc,
                      [("x0", "(:seq :int)")], "(:seq :int)", tr, ho))
    return tasks


# ===========================================================================
# Family 6: Reversible 2nd-Order Fredkin-Takesue Cellular Automata (14 tasks)
# ===========================================================================
def fam_reversible_ca():
    tasks = []
    rng = random.Random("phys-fam6-reversible-ca")
    # Second-order reversible lattice rules: s_{t+1} = F(s_t) - s_{t-1}
    # Time-reversal: s_{t-1} = F(s_t) - s_{t+1} (identical or sign-flipped operator algebra!)
    specs = [
        ("rca-wave-fwd", "reversible 1D wave CA forward s2 = (T_+ s1 + T_- s1) - s0",
         lambda s0, s1: vec_sub(vec_add(ring_shift_r(s1), ring_shift_l(s1)), s0)),
        ("rca-wave-rev", "reversible 1D wave CA time-reversed past s0 = (T_+ s1 + T_- s1) - s2",
         lambda s1, s2: vec_sub(vec_add(ring_shift_r(s1), ring_shift_l(s1)), s2)),
        ("rca-chiral-fwd", "chiral reversible CA forward s2 = (T_+ s1 - T_- s1) + s0",
         lambda s0, s1: vec_add(vec_sub(ring_shift_r(s1), ring_shift_l(s1)), s0)),
        ("rca-chiral-rev", "chiral reversible CA time-reversed past s0 = s2 - (T_+ s1 - T_- s1)",
         lambda s1, s2: vec_sub(s2, vec_sub(ring_shift_r(s1), ring_shift_l(s1)))),
        ("rca-kerr-fwd", "nonlinear Takesue Kerr CA forward s2 = (T_+ s1 * T_- s1) - s0",
         lambda s0, s1: vec_sub(vec_hadamard(ring_shift_r(s1), ring_shift_l(s1)), s0)),
        ("rca-kerr-rev", "nonlinear Takesue Kerr CA time-reversed past s0 = (T_+ s1 * T_- s1) - s2",
         lambda s1, s2: vec_sub(vec_hadamard(ring_shift_r(s1), ring_shift_l(s1)), s2)),
        ("rca-onsite-quad-fwd", "anharmonic onsite reversible CA forward s2 = s1^2 - s0",
         lambda s0, s1: vec_sub(vec_hadamard(s1, s1), s0)),
        ("rca-onsite-quad-rev", "anharmonic onsite reversible CA past recovery s0 = s1^2 - s2",
         lambda s1, s2: vec_sub(vec_hadamard(s1, s1), s2)),
        ("rca-advect-r-fwd", "reversible right-shift CA forward s2 = 2*(T_+ s1) - s0",
         lambda s0, s1: vec_sub(vec_scale2(ring_shift_r(s1)), s0)),
        ("rca-advect-r-rev", "reversible right-shift CA past recovery s0 = 2*(T_+ s1) - s2",
         lambda s1, s2: vec_sub(vec_scale2(ring_shift_r(s1)), s2)),
        ("rca-pt-mirror-fwd", "PT-symmetric nonlocal reversible CA s2 = spatial_rev(s1) + s0",
         lambda s0, s1: vec_add(spatial_rev(s1), s0)),
        ("rca-pt-mirror-rev", "PT-symmetric nonlocal reversible CA past s0 = s2 - spatial_rev(s1)",
         lambda s1, s2: vec_sub(s2, spatial_rev(s1))),
        ("rca-shift2-inv", "2-step periodic translation recovery T_-^2(y)",
         lambda s2, _: ring_shift_l(ring_shift_l(s2))),
        ("rca-parity-shift-comm", "PT group commutator P(T_+(P(s))) = T_-(s)",
         lambda s, _: spatial_rev(ring_shift_r(spatial_rev(s)))),
    ]
    for nm, desc, fn in specs:
        unary_p = nm in ("rca-shift2-inv", "rca-parity-shift-comm")
        if unary_p:
            tr, ho = draw_rows(rng, ROWS, HELD_OUT,
                               lambda r, f=fn: (lambda a: ((a,), f(a, a)))(rand_vec(r, 3, 6, 6)))
            pnames = [("x0", "(:seq :int)")]
        else:
            tr, ho = draw_rows(rng, ROWS, HELD_OUT,
                               lambda r, f=fn: (lambda n: (lambda a, b: ((a, b), f(a, b)))(
                                   rand_vec(r, n, n, 5), rand_vec(r, n, n, 5)))(r.randint(3, 6)))
            pnames = [("x0", "(:seq :int)"), ("x1", "(:seq :int)")]
        tasks.append((f"phys-{nm}", "reversible-ca", ":library", desc, pnames, "(:seq :int)", tr, ho))
    return tasks


# ===========================================================================
# Family 7: 4-Site Dyadic Walsh-Hadamard Spectral Lattice (14 tasks)
# ===========================================================================
def fam_spectral_lattice():
    tasks = []
    rng = random.Random("phys-fam7-spectral-walsh")
    # Length-4 dyadic spin configurations drawn from [-2..2]^4 so 12 rows = 48 spectral mode samples
    # exhibit rich fiber collisions in dual Walsh-Hadamard space!
    two_specs = [
        ("wht-xor-conv", "dyadic XOR spin convolution iwht4(wht4(a) * wht4(b))",
         lambda a, b: iwht4(vec_hadamard(wht4(a), wht4(b))), 2),
        ("wht-unnorm-conv", "unnormalized XOR correlation wht4(a) * wht4(b) -> primal 4*(a *_xor b)",
         lambda a, b: wht4(vec_hadamard(wht4(a), wht4(b))), 2),
        ("wht-spectral-diff", "mixed primal/spectral filter iwht4(wht4(a) * b_hat) with scaled b_hat",
         lambda a, b: iwht4(vec_hadamard(wht4(a), vec_scale2(vec_scale2(b)))), 2),
        ("wht-cross-energy", "spectral cross-difference iwht4(wht4(a)^2 - wht4(b)^2)",
         lambda a, b: iwht4(vec_sub(vec_hadamard(wht4(a), wht4(a)), vec_hadamard(wht4(b), wht4(b)))), 2),
        ("wht-infer-spectrum", "inverse Walsh mode recovery: given a and c = iwht4(wht4(a) + b_hat), find b_hat",
         lambda a, c: vec_sub(wht4(c), wht4(a)), 3),
        ("wht-green-response", "given source s and Green spectrum g, field u = iwht4(wht4(s) * wht4(g))",
         lambda s, g: iwht4(vec_hadamard(wht4(s), wht4(g))), 2),
        ("wht-parity-conv", "parity-reflected XOR correlation spatial_rev(iwht4(wht4(a) * wht4(b)))",
         lambda a, b: spatial_rev(iwht4(vec_hadamard(wht4(a), wht4(b)))), 2),
        ("wht-sum-plus-conv", "superposition + XOR interaction a + iwht4(wht4(a) * wht4(b))",
         lambda a, b: vec_add(a, iwht4(vec_hadamard(wht4(a), wht4(b)))), 2),
    ]
    for nm, desc, fn, span in two_specs:
        def sp_w2(r, f=fn, sp=span):
            a = rand_vec(r, 4, 4, sp)
            b = rand_vec(r, 4, 4, sp)
            return ((a, b), f(a, b))
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_w2)
        tasks.append((f"phys-{nm}", "spectral-lattice", ":library", desc,
                      [("x0", "(:seq :int)"), ("x1", "(:seq :int)")], "(:seq :int)", tr, ho))

    one_specs = [
        ("wht-autocorr", "dyadic spin autocorrelation iwht4(wht4(a)^2)",
         lambda a: iwht4(vec_hadamard(wht4(a), wht4(a))), 3),
        ("wht-cubic-mode", "cubic dyadic self-coupling iwht4(wht4(a) * iwht4(wht4(a)^2))",
         lambda a: iwht4(vec_hadamard(wht4(a), wht4(iwht4(vec_hadamard(wht4(a), wht4(a)))))), 2),
        ("wht-parity-spectrum", "Walsh spectrum of parity-inverted spin chain wht4(spatial_rev(a))",
         lambda a: wht4(spatial_rev(a)), 4),
        ("wht-ring-spectrum", "Walsh spectrum of ring-shifted spin chain wht4(ring_shift_r(a))",
         lambda a: wht4(ring_shift_r(a)), 4),
        ("wht-inv-check", "scaled Walsh involution recovery iwht4(vec_scale2(wht4(a))) = 2*a",
         lambda a: iwht4(vec_scale2(wht4(a))), 4),
        ("wht-flux-spectrum", "Walsh spectrum of cumulative charge wht4(cum_flux(a))",
         lambda a: wht4(cum_flux(a)), 3),
    ]
    for nm, desc, fn, span in one_specs:
        tr, ho = draw_rows(rng, ROWS, HELD_OUT,
                           lambda r, f=fn, sp=span: (lambda a: ((a,), f(a)))(rand_vec(r, 4, 4, sp)))
        tasks.append((f"phys-{nm}", "spectral-lattice", ":library", desc,
                      [("x0", "(:seq :int)")], "(:seq :int)", tr, ho))
    return tasks


# ===========================================================================
# Family 8: Coupled Two-Field Superposition & Interface Splicing (12 tasks)
# ===========================================================================
def fam_coupled_two_field():
    tasks = []
    rng = random.Random("phys-fam8-coupled-two-field")
    specs = [
        ("2field-counterprop", "counter-propagating ring waves T_+(x) + T_-(y)",
         lambda x, y: vec_add(ring_shift_r(x), ring_shift_l(y)), True),
        ("2field-interferometer", "Mach-Zehnder parity/shift interference P(T_+(x)) - T_-(2*y)",
         lambda x, y: vec_sub(spatial_rev(ring_shift_r(x)), ring_shift_l(vec_scale2(y))), True),
        ("2field-flux-grad-sum", "coupled mass + divergence detector cum_flux(T_+(x)) + div_flux(P(y))",
         lambda x, y: vec_add(cum_flux(ring_shift_r(x)), div_flux(spatial_rev(y))), True),
        ("2field-flux-grad-diff", "coupled mass - divergence residual cum_flux(P(x)) - div_flux(T_-(y))",
         lambda x, y: vec_sub(cum_flux(spatial_rev(x)), div_flux(ring_shift_l(y))), True),
        ("2field-quad-superpos", "nonlinear wave superposition (x * T_+(x)) + (y * T_-(y))",
         lambda x, y: vec_add(vec_hadamard(x, ring_shift_r(x)), vec_hadamard(y, ring_shift_l(y))), True),
        ("2field-quad-diff", "nonlinear wave energy difference (T_+(x))^2 - (P(y))^2",
         lambda x, y: vec_sub(vec_hadamard(ring_shift_r(x), ring_shift_r(x)),
                              vec_hadamard(spatial_rev(y), spatial_rev(y))), True),
        ("2field-double-shift", "2-step counter-propagating sum T_+^2(x) + T_-^2(y)",
         lambda x, y: vec_add(ring_shift_r(ring_shift_r(x)), ring_shift_l(ring_shift_l(y))), True),
        ("2field-flux-double", "scaled cumulative charge difference 2*cum_flux(x) - cum_flux(P(y))",
         lambda x, y: vec_sub(vec_scale2(cum_flux(x)), cum_flux(spatial_rev(y))), True),
        ("2field-junction-mirror", "1D domain junction concat(T_+(x), P(y))",
         lambda x, y: concat_fields(ring_shift_r(x), spatial_rev(y)), False),
        ("2field-junction-flux", "1D domain junction concat(cum_flux(x), div_flux(y))",
         lambda x, y: concat_fields(cum_flux(x), div_flux(y)), False),
        ("2field-junction-shift2", "1D domain junction concat(P(2*x), T_-(y))",
         lambda x, y: concat_fields(spatial_rev(vec_scale2(x)), ring_shift_l(y)), False),
        ("2field-junction-grad", "1D domain junction concat(div_flux(T_+(x)), cum_flux(P(y)))",
         lambda x, y: concat_fields(div_flux(ring_shift_r(x)), cum_flux(spatial_rev(y))), False),
    ]
    for nm, desc, fn, same_len in specs:
        def sp_cf(r, f=fn, sl=same_len):
            if sl:
                n = r.randint(3, 6)
                x, y = rand_vec(r, n, n, 5), rand_vec(r, n, n, 5)
            else:
                x, y = rand_vec(r, 2, 5, 5), rand_vec(r, 2, 5, 5)
            return ((x, y), f(x, y))
        tr, ho = draw_rows(rng, ROWS, HELD_OUT, sp_cf)
        tasks.append((f"phys-{nm}", "coupled-two-field", ":library", desc,
                      [("x0", "(:seq :int)"), ("x1", "(:seq :int)")], "(:seq :int)", tr, ho))
    return tasks


# ===========================================================================
# Family 9: Dissipative / Symmetry-Broken Negative Controls (12 tasks)
# ===========================================================================
def fam_dissipative_controls():
    tasks = []
    rng = random.Random("phys-fam9-dissipative-controls")
    # 6 scalar dissipative controls (:scope :none)
    scalar_ctrls = [
        ("ctrl-coulomb-stop", "irreversible Coulomb friction stop max(0, v0 - mu)", 2,
         lambda r: (lambda v0, mu: ((v0, mu), max(0, v0 - mu)))(r.randint(-4, 12), r.randint(1, 8))),
        ("ctrl-inelastic-floor", "inelastic floor arrest max(0, h0 - v_drop)", 2,
         lambda r: (lambda h0, vd: ((h0, vd), max(0, h0 - vd)))(r.randint(0, 12), r.randint(0, 12))),
        ("ctrl-diode-rectifier", "half-wave diode rectifier (if (> V Vth) (V - Vth) 0)", 2,
         lambda r: (lambda v, vth: ((v, vth), v - vth if v > vth else 0))(
             r.randint(-8, 12), r.randint(0, 6))),
        ("ctrl-plastic-yield", "elastoplastic stress saturation min(sigma_y, k*eps) for eps >= 0", 3,
         lambda r: (lambda k, eps, sy: ((k, eps, sy), min(sy, k * eps)))(
             r.randint(1, 5), r.randint(0, 8), r.randint(2, 20))),
        ("ctrl-overdamped-clip", "asymmetric thermal cutoff (if (< T 0) 0 (2*T))", 1,
         lambda r: (lambda t: ((t,), 0 if t < 0 else 2 * t))(r.randint(-15, 15))),
        ("ctrl-deadzone", "static friction deadzone (if (< f mu) 0 f) for f >= 0", 2,
         lambda r: (lambda f, mu: ((f, mu), 0 if f < mu else f))(r.randint(0, 14), r.randint(1, 10))),
    ]
    for nm, desc, nargs, fn in scalar_ctrls:
        if nm == "ctrl-overdamped-clip":
            vals = list(range(-15, 16))
            r2 = random.Random("ctrl-overdamped")
            r2.shuffle(vals)
            tr = [((v,), 0 if v < 0 else 2 * v) for v in vals[:12]]
            ho = [((vals[i % len(vals)],), 0 if vals[i % len(vals)] < 0 else 2 * vals[i % len(vals)])
                  for i in range(12, 112)]
        else:
            tr, ho = draw_rows(rng, ROWS, HELD_OUT, fn)
        tasks.append((f"phys-{nm}", "dissipative-controls", ":none", desc,
                      [(f"x{i}", ":int") for i in range(nargs)], ":int", tr, ho))

    # 6 lattice dissipative controls (:scope :library)
    lattice_ctrls = [
        ("ctrl-rectified-wave", "half-wave rectified 1D field max(0, a_i)",
         lambda a, _: tuple(max(0, x) for x in a), True),
        ("ctrl-dissipative-avg", "irreversible 2-site sum blur a + T_+(a) (singular at N even)",
         lambda a, _: vec_add(a, ring_shift_r(a)), True),
        ("ctrl-square-loss", "phase-destroying intensity detector a_i^2",
         lambda a, _: vec_hadamard(a, a), True),
        ("ctrl-clipped-diff", "positive-only difference max(0, a_i - b_i)",
         lambda a, b: tuple(max(0, a[i] - b[i]) for i in range(len(a))), False),
        ("ctrl-min-envelope", "lower envelope min(a_i, b_i)",
         lambda a, b: tuple(min(a[i], b[i]) for i in range(len(a))), False),
        ("ctrl-max-envelope", "upper envelope max(a_i, b_i)",
         lambda a, b: tuple(max(a[i], b[i]) for i in range(len(a))), False),
    ]
    for nm, desc, fn, unary_p in lattice_ctrls:
        if unary_p:
            tr, ho = draw_rows(rng, ROWS, HELD_OUT,
                               lambda r, f=fn: (lambda a: ((a,), f(a, a)))(rand_vec(r, 3, 6, 6)))
            pnames = [("x0", "(:seq :int)")]
        else:
            tr, ho = draw_rows(rng, ROWS, HELD_OUT,
                               lambda r, f=fn: (lambda n: (lambda a, b: ((a, b), f(a, b)))(
                                   rand_vec(r, n, n, 6), rand_vec(r, n, n, 6)))(r.randint(3, 6)))
            pnames = [("x0", "(:seq :int)"), ("x1", "(:seq :int)")]
        tasks.append((f"phys-{nm}", "dissipative-controls", ":library", desc,
                      pnames, "(:seq :int)", tr, ho))
    return tasks


def main():
    outdir = sys.argv[1]
    os.makedirs(outdir, exist_ok=True)

    s0_path = os.path.join(outdir, "physics-stage0.sexp")
    s0_tasks = build_stage0()
    with open(s0_path, "w") as out:
        for nm, fam, scope, desc, params, ret, tr, ho in s0_tasks:
            write_task(out, nm, fam, scope, desc, params, ret, tr, ho)

    all_tasks = (
        fam_elastic_momentum()
        + fam_work_energy_torque()
        + fam_circuits_gas_optics()
        + fam_symplectic_dynamics()
        + fam_continuity_flux()
        + fam_reversible_ca()
        + fam_spectral_lattice()
        + fam_coupled_two_field()
        + fam_dissipative_controls()
    )
    main_path = os.path.join(outdir, "physics.sexp")
    with open(main_path, "w") as out:
        for nm, fam, scope, desc, params, ret, tr, ho in all_tasks:
            write_task(out, nm, fam, scope, desc, params, ret, tr, ho)

    by_fam = {}
    for _, fam, _, _, _, _, _, _ in all_tasks:
        by_fam[fam] = by_fam.get(fam, 0) + 1
    print(f"Wrote {len(s0_tasks)} Stage-0 tasks -> {s0_path}")
    print(f"Wrote {len(all_tasks)} Physics tasks -> {main_path}")
    for fam, cnt in by_fam.items():
        print(f"  {fam:24s}: {cnt:3d} tasks")


if __name__ == "__main__":
    main()
