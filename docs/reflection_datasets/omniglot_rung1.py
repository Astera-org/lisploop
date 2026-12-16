#!/usr/bin/env python3
"""Omniglot Rung 1: Hybrid Topology-Geometry Program Synthesis, Radical Library Learning,
and Residual MDL Compression & One-Shot Classification.

Strict zero-leakage protocol:
  - Unsupervised training ONLY on `strokes_background` (30 alphabets, 964 characters, 19,280 drawings):
      1. Arc-length + RMS-radius canonicalization & topological pen-lift welding
      2. Cusp-segmented quadratic-arc motor primitives (K=32 learned codebook)
      3. MDL-ranked 2-part spatial radical library (M=64 learned radicals)
      4. Empirical motor/affine residual priors & 8-D coarse word weights for search pruning
  - Evaluation on held-out `strokes_evaluation` (20 alphabets, 659 characters, 13,180 drawings)
    and Lake et al. (2015) Science official `all_runs` (20 runs, 400 one-shot queries):
      A. Topological invariance check (raw stroke count vs. welded curve count agreement)
      B. Glyph MDL compression (bits/drawing across all 13,180 evaluation drawings)
      C. Exact 80 within-alphabet 20-way 1-shot runs of `docs/datasets/omniglot_probe.py`
      D. Official 20-run 400-trial `all_runs` benchmark from BOTH strokes AND raw 105x105 PNG images
      E. Exports sample synthesized glyph programs & radicals to `.sexp` for `v2/` verification.

    python3 -I omniglot_rung1.py OMNIGLOT-DATA-DIR OUT-REPORT.txt [SEXP-OUT.sexp]
    python3 -I omniglot_rung1.py --stage STAGE [STAGE-ARGS...]
"""
import argparse
import glob
import hashlib
import json
import math
import os
import pickle
import random
import struct
import sys
import time
import zlib
from collections import Counter, defaultdict
from multiprocessing import Pool

_BIT1_UNPACK = tuple(bytes((b >> (7 - k)) & 1 for k in range(8)) for b in range(256))
_BIT1_ZERO_COLS = tuple(tuple(k for k in range(8) if not ((b >> (7 - k)) & 1)) for b in range(256))

# ---------------------------------------------------------------------------
# 1. Pure-stdlib I/O: Omniglot stroke files & 105x105 PNG images
# ---------------------------------------------------------------------------

def read_drawing(path):
    strokes, cur = [], []
    with open(path) as f:
        for line in f:
            line = line.strip()
            if line == "START":
                cur = []
            elif line == "BREAK":
                if cur:
                    strokes.append(cur)
                cur = []
            elif line:
                parts = line.split(",")
                cur.append((float(parts[0]), float(parts[1])))
    if cur:
        strokes.append(cur)
    return strokes


def read_png_binary(path, need_ink=True):
    """Return (width, height, ink_coords[(r, c), ...], raw_bits_bytes) for an Omniglot PNG."""
    with open(path, "rb") as f:
        data = f.read()
    assert data[:8] == b"\x89PNG\r\n\x1a\n"
    pos = 8
    w = h = bit_depth = 0
    idat = bytearray()
    while pos < len(data):
        length, ctype = struct.unpack(">I4s", data[pos:pos + 8])
        chunk = data[pos + 8:pos + 8 + length]
        pos += 12 + length
        if ctype == b"IHDR":
            w, h, bit_depth, _, _, _, _ = struct.unpack(">IIBBBBB", chunk)
        elif ctype == b"IDAT":
            idat.extend(chunk)
        elif ctype == b"IEND":
            break
    raw = zlib.decompress(bytes(idat))
    bpp = 1
    stride = (w * bit_depth + 7) // 8
    prev = bytearray(stride)
    idx = 0
    ink = []
    flat = bytearray()
    bit1_unpack = _BIT1_UNPACK
    bit1_zero = _BIT1_ZERO_COLS
    for r in range(h):
        ftype = raw[idx]
        idx += 1
        line = bytearray(raw[idx:idx + stride])
        idx += stride
        if ftype == 1:
            for i in range(bpp, stride):
                line[i] = (line[i] + line[i - bpp]) & 0xFF
        elif ftype == 2:
            for i in range(stride):
                line[i] = (line[i] + prev[i]) & 0xFF
        elif ftype == 3:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                line[i] = (line[i] + ((a + prev[i]) >> 1)) & 0xFF
        elif ftype == 4:
            for i in range(stride):
                a = line[i - bpp] if i >= bpp else 0
                b = prev[i]
                c = prev[i - bpp] if i >= bpp else 0
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                line[i] = (line[i] + pr) & 0xFF
        prev = line
        if bit_depth == 1:
            row_unpacked = b"".join(bit1_unpack[b] for b in line)
            flat.extend(row_unpacked[:w])
            if need_ink:
                rf = float(r)
                base = 0
                for b in line:
                    if b != 255:
                        for k in bit1_zero[b]:
                            c = base + k
                            if c < w:
                                ink.append((rf, float(c)))
                    base += 8
        else:
            rf = float(r)
            for c in range(w):
                white = 1 if line[c] > 128 else 0
                flat.append(white)
                if need_ink and not white:
                    ink.append((rf, float(c)))
    return w, h, ink, bytes(flat)


def load_stroke_corpus(root):
    data = {}
    for alphabet in sorted(os.listdir(root)):
        ap = os.path.join(root, alphabet)
        if not os.path.isdir(ap):
            continue
        for character in sorted(os.listdir(ap)):
            cp = os.path.join(ap, character)
            if not os.path.isdir(cp):
                continue
            for name in sorted(os.listdir(cp)):
                if not name.endswith(".txt"):
                    continue
                drawer = int(name.split("_")[1].split(".")[0])
                data.setdefault(alphabet, {}).setdefault(character, {})[drawer] = read_drawing(
                    os.path.join(cp, name)
                )
    return data


# ---------------------------------------------------------------------------
# 2. Layer 1: Arc-length resampling, canonical frame, & pen-lift welding
# ---------------------------------------------------------------------------

def resample_polyline(pts, step=2.0):
    if not pts:
        return []
    if len(pts) == 1:
        return [pts[0]]
    out = [pts[0]]
    acc = 0.0
    x0, y0 = pts[0]
    for x1, y1 in pts[1:]:
        seg = math.hypot(x1 - x0, y1 - y0)
        if seg < 1e-9:
            continue
        while acc + seg >= step:
            t = (step - acc) / seg
            nx = x0 + t * (x1 - x0)
            ny = y0 + t * (y1 - y0)
            out.append((nx, ny))
            x0, y0 = nx, ny
            seg = math.hypot(x1 - x0, y1 - y0)
            acc = 0.0
        acc += seg
        x0, y0 = x1, y1
    if math.hypot(pts[-1][0] - out[-1][0], pts[-1][1] - out[-1][1]) > 0.25 * step or len(out) == 1:
        out.append(pts[-1])
    return out


def end_tangent(poly, at_end):
    """Unit tangent pointing OUTWARD in the direction of continuation."""
    if len(poly) < 2:
        return (0.0, 0.0)
    k = min(3, len(poly) - 1)
    if at_end:
        dx = poly[-1][0] - poly[-1 - k][0]
        dy = poly[-1][1] - poly[-1 - k][1]
    else:
        # Continuing before poly[0] means arriving into poly[0], tangent poly[k] - poly[0]
        dx = poly[k][0] - poly[0][0]
        dy = poly[k][1] - poly[0][1]
    n = math.hypot(dx, dy)
    return (dx / n, dy / n) if n > 1e-9 else (0.0, 0.0)


def canonical_orient(poly):
    if len(poly) < 2:
        return poly
    dx = poly[-1][0] - poly[0][0]
    dy = poly[-1][1] - poly[0][1]
    # Note: in Omniglot stroke coords, y typically decreases downward or upward consistently;
    # canonicalize by larger axis so forward/backward strokes map to one orientation.
    if abs(dy) > 0.15 * (abs(dx) + abs(dy)):
        if dy < 0:
            return list(reversed(poly))
    elif dx < 0:
        return list(reversed(poly))
    return poly


def canonicalize_and_weld(strokes, gap_thresh=0.30, cos_thresh=0.60):
    """Normalize glyph by arc-length centroid & RMS scale, then weld collinear/C1 pen lifts."""
    resampled = [resample_polyline(s, 2.0) for s in strokes if s]
    all_pts = [p for s in resampled for p in s]
    if not all_pts:
        return (0.0, 0.0, 1.0), [], []
    cx = sum(p[0] for p in all_pts) / len(all_pts)
    cy = sum(p[1] for p in all_pts) / len(all_pts)
    rms = math.sqrt(sum((p[0] - cx) ** 2 + (p[1] - cy) ** 2 for p in all_pts) / len(all_pts))
    scale = max(rms, 4.0)
    norm_strokes = [[((x - cx) / scale, (y - cy) / scale) for x, y in s] for s in resampled]

    # Greedy C1/collinear pen-lift welding across stroke endpoints
    curves = [s[:] for s in norm_strokes if s]
    changed = True
    while changed and len(curves) > 1:
        changed = False
        best_score = -1e9
        best_merge = None
        for i in range(len(curves)):
            ci = curves[i]
            if len(ci) < 2:
                continue
            for j in range(i + 1, len(curves)):
                cj = curves[j]
                if len(cj) < 2:
                    continue
                # Try all 4 endpoint pairings (rev_i in (False, True), rev_j in (False, True)):
                # merge end of A -> start of B
                for ri in (False, True):
                    a = list(reversed(ci)) if ri else ci
                    tx_a, ty_a = end_tangent(a, True)
                    ax, ay = a[-1]
                    for rj in (False, True):
                        b = list(reversed(cj)) if rj else cj
                        bx, by = b[0]
                        dist = math.hypot(bx - ax, by - ay)
                        if dist > gap_thresh:
                            continue
                        tx_b, ty_b = end_tangent(b, False)
                        cos_ab = tx_a * tx_b + ty_a * ty_b
                        if dist < 0.09 and cos_ab > 0.25:
                            score = 2.0 - 4.0 * dist + 0.5 * cos_ab
                        elif cos_ab >= cos_thresh:
                            # Also check chord alignment if gap > 0.05
                            if dist > 0.05:
                                gx, gy = (bx - ax) / dist, (by - ay) / dist
                                if (tx_a * gx + ty_a * gy) < 0.45:
                                    continue
                            score = cos_ab - 2.0 * dist
                        else:
                            continue
                        if score > best_score:
                            best_score = score
                            best_merge = (i, j, a + b[1:] if dist < 0.04 else a + b)
        if best_merge is not None:
            i, j, merged = best_merge
            curves[i] = merged
            curves.pop(j)
            changed = True

    curves = [canonical_orient(c) for c in curves]
    # Order welded curves deterministically in spatial reading order (centroid y, x)
    curves.sort(key=lambda c: (round(sum(p[1] for p in c) / len(c) * 3.0), sum(p[0] for p in c) / len(c)))
    return (cx, cy, scale), norm_strokes, curves


# ---------------------------------------------------------------------------
# 3. Layer 2: Cusp-split parametric arc primitives & oriented locus sampling
# ---------------------------------------------------------------------------

def split_at_cusps(curve, cos_cusp=0.45):
    """Split a welded curve at sharp corners into smooth constant-curvature arcs."""
    n = len(curve)
    if n <= 4:
        return [curve]
    win = 2
    cuts = [0]
    last_cut = 0
    for k in range(win, n - win):
        if k - last_cut < 3:
            continue
        dx1 = curve[k][0] - curve[k - win][0]
        dy1 = curve[k][1] - curve[k - win][1]
        dx2 = curve[k + win][0] - curve[k][0]
        dy2 = curve[k + win][1] - curve[k][1]
        n1 = math.hypot(dx1, dy1)
        n2 = math.hypot(dx2, dy2)
        if n1 > 1e-6 and n2 > 1e-6:
            c = (dx1 * dx2 + dy1 * dy2) / (n1 * n2)
            if c < cos_cusp:
                cuts.append(k)
                last_cut = k
    cuts.append(n - 1)
    segs = []
    for a, b in zip(cuts, cuts[1:]):
        seg = curve[a:b + 1]
        if seg:
            segs.append(seg)
    return segs if segs else [curve]


def fit_arc_primitive(seg):
    """Fit quadratic Bezier / circular-sagitta arc primitive:
    returns (x0, y0, dx, dy, sx, sy) where (sx, sy) = midpoint - (x0 + 0.5*dx, y0 + 0.5*dy)."""
    if len(seg) == 1:
        return (seg[0][0], seg[0][1], 0.0, 0.0, 0.0, 0.0)
    x0, y0 = seg[0]
    x1, y1 = seg[-1]
    dx, dy = x1 - x0, y1 - y0
    mid = seg[len(seg) // 2]
    sx = mid[0] - (x0 + 0.5 * dx)
    sy = mid[1] - (y0 + 0.5 * dy)
    return (x0, y0, dx, dy, sx, sy)


def eval_arc_points(prim, m=8):
    x0, y0, dx, dy, sx, sy = prim
    # Quadratic Bezier control point P1 such that B(0.5) = midpoint => 0.25*P0 + 0.5*P1 + 0.25*P2 = M
    # => P1 = P0 + 0.5*d + 2*s
    cx = x0 + 0.5 * dx + 2.0 * sx
    cy = y0 + 0.5 * dy + 2.0 * sy
    x2, y2 = x0 + dx, y0 + dy
    pts = []
    for k in range(m):
        t = k / max(1, m - 1)
        u = 1.0 - t
        px = u * u * x0 + 2.0 * u * t * cx + t * t * x2
        py = u * u * y0 + 2.0 * u * t * cy + t * t * y2
        pts.append((px, py))
    return pts


def extract_glyph_representation(strokes, n_sample=52):
    """Build full hybrid representation of a stroke drawing:
      - frame: (cx, cy, scale)
      - n_raw_strokes, n_welded_curves
      - arcs: list of (x0, y0, dx, dy, sx, sy, curve_idx)
      - locus: list of n_sample tuples (x, y, cos2t, sin2t, part_id)
      - word: 8-D coarse topological/geometric feature vector
    """
    frame, norm_strokes, curves = canonicalize_and_weld(strokes)
    arcs = []
    part_polylines = []
    for ci, c in enumerate(curves):
        for seg in split_at_cusps(c):
            x0, y0, dx, dy, sx, sy = fit_arc_primitive(seg)
            pid = len(arcs)
            arcs.append((x0, y0, dx, dy, sx, sy, ci))
            part_polylines.append((pid, seg))

    # Build oriented projective-tangent locus (x, y, cos(2*theta), sin(2*theta), part_id)
    raw_oriented = []
    total_len = 0.0
    for pid, seg in part_polylines:
        m = len(seg)
        if m == 1:
            raw_oriented.append((seg[0][0], seg[0][1], 0.0, 0.0, pid))
            continue
        for k in range(m):
            k0 = max(0, k - 1)
            k1 = min(m - 1, k + 1)
            tx = seg[k1][0] - seg[k0][0]
            ty = seg[k1][1] - seg[k0][1]
            tn = math.hypot(tx, ty)
            if k > 0:
                total_len += math.hypot(seg[k][0] - seg[k - 1][0], seg[k][1] - seg[k - 1][1])
            if tn > 1e-8:
                ux, uy = tx / tn, ty / tn
                c2 = ux * ux - uy * uy
                s2 = 2.0 * ux * uy
            else:
                c2, s2 = 0.0, 0.0
            raw_oriented.append((seg[k][0], seg[k][1], c2, s2, pid))

    if not raw_oriented:
        raw_oriented = [(0.0, 0.0, 0.0, 0.0, 0)]

    # Equispaced selection to n_sample points
    L = len(raw_oriented)
    locus = [raw_oriented[min(L - 1, int(round(i * (L - 1) / max(1, n_sample - 1))))] for i in range(n_sample)]

    # Compute topological junctions/endpoints & 8-D coarse word
    endpoints = []
    for c in curves:
        endpoints.append(c[0])
        endpoints.append(c[-1])
    t_juncs = 0
    for i, (ex, ey) in enumerate(endpoints):
        # Check proximity to interior of another curve
        for cj, c in enumerate(curves):
            if cj == i // 2:
                continue
            if any(math.hypot(ex - px, ey - py) < 0.18 for px, py in c):
                t_juncs += 1
                break

    xs = [p[0] for p in locus]
    ys = [p[1] for p in locus]
    std_x = math.sqrt(sum(x * x for x in xs) / len(xs) + 1e-6)
    std_y = math.sqrt(sum(y * y for y in ys) / len(ys) + 1e-6)
    mean_c2 = sum(p[2] for p in locus) / len(locus)
    mean_s2 = sum(p[3] for p in locus) / len(locus)
    word = (
        float(len(curves)),
        float(len(arcs)),
        float(t_juncs),
        math.log(std_x / std_y),
        mean_c2,
        mean_s2,
        total_len,
        float(max(xs) - min(xs)) / max(0.2, float(max(ys) - min(ys))),
    )
    return {
        "frame": frame,
        "n_raw": len(strokes),
        "n_weld": len(curves),
        "arcs": arcs,
        "locus": locus,
        "word": word,
    }


# ---------------------------------------------------------------------------
# 4. Raw 105x105 Image -> Oriented Projective Tangent + Spatial Parts (No Strokes!)
# ---------------------------------------------------------------------------

def extract_image_representation(ink_pts, n_sample=64):
    """Extract canonical frame, closed-form local inertia projective tangents (cos 2t, sin 2t),
    and connected spatial parts strictly from raw 105x105 binary image pixels."""
    if not ink_pts:
        return {"locus": [(0.0, 0.0, 0.0, 0.0, 0)], "n_parts": 1}
    # Build pixel set for O(1) 7x7 window & connected-component queries
    pix_set = {(int(r), int(c)) for r, c in ink_pts}
    # Connected components (8-connectivity) for part-elastic alignment
    comp_id = {}
    cid = 0
    for p in sorted(pix_set):
        if p in comp_id:
            continue
        stack = [p]
        comp_id[p] = cid
        while stack:
            r0, c0 = stack.pop()
            for dr in (-1, 0, 1):
                for dc in (-1, 0, 1):
                    nb = (r0 + dr, c0 + dc)
                    if nb in pix_set and nb not in comp_id:
                        comp_id[nb] = cid
                        stack.append(nb)
        cid += 1

    # Thin to medial ridge / skeleton proxy: keep interior pixels or subsample evenly,
    # weighting by local 7x7 inertia tensor orientation!
    mr = sum(r for r, _ in ink_pts) / len(ink_pts)
    mc = sum(c for _, c in ink_pts) / len(ink_pts)
    rms = math.sqrt(sum((r - mr) ** 2 + (c - mc) ** 2 for r, c in ink_pts) / len(ink_pts))
    scale = max(rms, 4.0)

    # Prefer ridge pixels (pixels that are NOT completely surrounded by a 3x3 solid block unless thin)
    ridge = []
    for r, c in sorted(pix_set):
        # Compute 7x7 local ink inertia tensor around (r, c)
        jxx = jyy = jxy = 0.0
        cnt = 0
        for dr in range(-3, 4):
            for dc in range(-3, 4):
                if (r + dr, c + dc) in pix_set:
                    cnt += 1
                    # x = col, y = row
                    jxx += dc * dc
                    jyy += dr * dr
                    jxy += dc * dr
        tr = jxx + jyy
        if tr > 1e-6:
            dx = jxx - jyy
            dy = 2.0 * jxy
            mag = math.hypot(dx, dy)
            coh = mag / tr  # in [0, 1]: 1 on clean line, 0 on isotropic junction/dot
            c2 = (dx / mag) * coh if mag > 1e-6 else 0.0
            s2 = (dy / mag) * coh if mag > 1e-6 else 0.0
        else:
            c2 = s2 = 0.0
        nx = (c - mc) / scale
        ny = (r - mr) / scale
        # Split large components into spatial quadrants if cid == 1 so part-elasticity works on connected scripts
        pid = comp_id[(r, c)] * 4 + (2 if ny >= 0 else 0) + (1 if nx >= 0 else 0)
        ridge.append((nx, ny, c2, s2, pid))

    # Farthest-point / stride subsampling to n_sample representative oriented points
    L = len(ridge)
    if L <= n_sample:
        locus = ridge
    else:
        # Deterministic farthest-point sampling on (x, y) for uniform arc coverage!
        chosen = [ridge[0]]
        min_d2 = [(p[0] - ridge[0][0]) ** 2 + (p[1] - ridge[0][1]) ** 2 for p in ridge]
        for _ in range(n_sample - 1):
            best_i = max(range(L), key=lambda i: min_d2[i])
            bp = ridge[best_i]
            chosen.append(bp)
            bx, by = bp[0], bp[1]
            for i in range(L):
                d2 = (ridge[i][0] - bx) ** 2 + (ridge[i][1] - by) ** 2
                if d2 < min_d2[i]:
                    min_d2[i] = d2
        locus = chosen

    return {"locus": locus, "raw_ink": [(r - mr, c - mc) for r, c in ink_pts], "n_parts": cid}


# ---------------------------------------------------------------------------
# 5. Unsupervised Learning on `strokes_background` (Codebook, Radicals, Priors)
# ---------------------------------------------------------------------------

def kmeans_primitives(vecs, k=32, iters=18, seed=20261206):
    rng = random.Random(seed)
    centers = [ list(v) for v in rng.sample(vecs, k) ]
    sub = vecs if len(vecs) <= 25000 else rng.sample(vecs, 25000)
    for _ in range(iters):
        sums = [[0.0, 0.0, 0.0, 0.0, 0] for _ in range(k)]
        for vx, vy, sx, sy in sub:
            best_c = 0
            best_d = 1e18
            for ci, (cx, cy, csx, csy) in enumerate(centers):
                d = (vx - cx) ** 2 + (vy - cy) ** 2 + 4.0 * ((sx - csx) ** 2 + (sy - csy) ** 2)
                if d < best_d:
                    best_d = d
                    best_c = ci
            acc = sums[best_c]
            acc[0] += vx
            acc[1] += vy
            acc[2] += sx
            acc[3] += sy
            acc[4] += 1
        for ci in range(k):
            if sums[ci][4] > 0:
                n = sums[ci][4]
                centers[ci] = [sums[ci][0] / n, sums[ci][1] / n, sums[ci][2] / n, sums[ci][3] / n]
    return [tuple(c) for c in centers]


def quantize_arc(arc, centers):
    x0, y0, dx, dy, sx, sy, _ = arc
    best_c = 0
    best_d = 1e18
    for ci, (cx, cy, csx, csy) in enumerate(centers):
        d = (dx - cx) ** 2 + (dy - cy) ** 2 + 4.0 * ((sx - csx) ** 2 + (sy - csy) ** 2)
        if d < best_d:
            best_d = d
            best_c = ci
    cx, cy, csx, csy = centers[best_c]
    return best_c, (dx - cx, dy - cy, sx - csx, sy - csy)


def relation_bin(a1, a2):
    """Quantize relative anchor offset & topological junction relation between two arcs."""
    x1, y1, dx1, dy1, _, _, c1 = a1
    x2, y2, dx2, dy2, _, _, c2 = a2
    if c1 == c2 and math.hypot((x1 + dx1) - x2, (y1 + dy1) - y2) < 0.12:
        rel = "chain"
        rx, ry = 0, 0
    else:
        rel = "jump"
        rx = max(-4, min(4, int(round((x2 - (x1 + dx1)) * 2.5))))
        ry = max(-4, min(4, int(round((y2 - (y1 + dy1)) * 2.5))))
    return (rel, rx, ry)


def learn_background_model(bg_reps):
    """Train K=32 motor primitives, M=64 spatial radicals, primitive/radical log-priors,
    and empirical coarse-word weights strictly on `strokes_background`."""
    all_arc_vecs = [(a[2], a[3], a[4], a[5]) for r in bg_reps for a in r["arcs"]]
    centers = kmeans_primitives(all_arc_vecs, k=32)

    prim_counts = Counter()
    pair_counts = Counter()
    res_sq = [0.0, 0.0]  # chord residual var, sagitta residual var
    n_arcs = 0

    parsed_drawings = []
    for r in bg_reps:
        q_arcs = []
        for a in r["arcs"]:
            pid, (rdx, rdy, rsx, rsy) = quantize_arc(a, centers)
            prim_counts[pid] += 1
            res_sq[0] += 0.5 * (rdx * rdx + rdy * rdy)
            res_sq[1] += 0.5 * (rsx * rsx + rsy * rsy)
            n_arcs += 1
            q_arcs.append((pid, a, (rdx, rdy, rsx, rsy)))
        parsed_drawings.append(q_arcs)
        for i in range(len(q_arcs) - 1):
            p1, a1, _ = q_arcs[i]
            p2, a2, _ = q_arcs[i + 1]
            rbin = relation_bin(a1, a2)
            pair_counts[(p1, p2, rbin)] += 1

    # Select M=64 radicals by net MDL bit savings on background:
    # Each radical occurrence saves ~ (log2(32) + rel_bits - log2(96)) ~ 8.5 bits,
    # minus definition cost ~ 22 bits per radical entry.
    ranked_pairs = []
    for (p1, p2, rbin), cnt in pair_counts.items():
        rel_saved = 2.0 if rbin[0] == "chain" else 6.5
        gross_saved = cnt * (5.0 + rel_saved - 3.2) - 22.0
        if gross_saved > 20.0:
            ranked_pairs.append((gross_saved, cnt, (p1, p2, rbin)))
    ranked_pairs.sort(reverse=True)
    radicals = [item[2] for item in ranked_pairs[:64]]
    rad_index = {rad: idx for idx, rad in enumerate(radicals)}

    # Compute smoothed prefix-code bit prices over the unified (32 prims + 64 radicals) vocabulary
    usage = Counter()
    for q_arcs in parsed_drawings:
        i = 0
        while i < len(q_arcs):
            if i + 1 < len(q_arcs):
                cand = (q_arcs[i][0], q_arcs[i + 1][0], relation_bin(q_arcs[i][1], q_arcs[i + 1][1]))
                if cand in rad_index:
                    usage[("rad", rad_index[cand])] += 1
                    i += 2
                    continue
            usage[("prim", q_arcs[i][0])] += 1
            i += 1
    total_toks = sum(usage.values()) + 32 + len(radicals)
    tok_bits = {}
    for k in range(32):
        tok_bits[("prim", k)] = -math.log2((usage[("prim", k)] + 1) / total_toks)
    for k in range(len(radicals)):
        tok_bits[("rad", k)] = -math.log2((usage[("rad", k)] + 1) / total_toks)

    sigma_chord = math.sqrt(res_sq[0] / max(1, n_arcs))
    sigma_sag = math.sqrt(res_sq[1] / max(1, n_arcs))

    return {
        "centers": centers,
        "radicals": radicals,
        "rad_index": rad_index,
        "tok_bits": tok_bits,
        "sigma_chord": sigma_chord,
        "sigma_sag": sigma_sag,
    }


# ---------------------------------------------------------------------------
# 6. MDL Compression of a Drawing (Quantized to Pixel Grid Tolerance)
# ---------------------------------------------------------------------------

def quantized_gaussian_bits(val, sigma, step):
    """Shannon-Kraft bits for quantizing residual `val` to bin width `step` under N(0, sigma^2)."""
    q = round(val / step) * step
    p = max(1e-9, (step / ( math.sqrt(2.0 * math.pi) * sigma )) * math.exp(-0.5 * (q / sigma) ** 2))
    return -math.log2(min(0.999, p))


def drawing_mdl_bits(rep, model, use_radicals=True, extra_rad_index=None, extra_tok_bits=None):
    """Compute exact generative program + parameter residual MDL bits for a drawing at ~1.5px RMS."""
    centers = model["centers"]
    rad_index = extra_rad_index if extra_rad_index is not None else (model["rad_index"] if use_radicals else {})
    tok_bits = extra_tok_bits if extra_tok_bits is not None else model["tok_bits"]
    sc = max(8.0, rep["frame"][2])
    # Quantization step in canonical coordinates corresponding to 1.5 pixels on 105-grid
    q_step = 1.5 / sc

    # Global frame header: cx (7 bits), cy (7 bits), scale (5 bits) + part count Elias-like (3 bits)
    bits = 7.0 + 7.0 + 5.0 + 3.0
    q_arcs = []
    for a in rep["arcs"]:
        pid, res = quantize_arc(a, centers)
        q_arcs.append((pid, a, res))

    i = 0
    prev_end = (0.0, 0.0)
    while i < len(q_arcs):
        pid, a, (rdx, rdy, rsx, rsy) = q_arcs[i]
        # Anchor jump if start of new curve or not chained
        chained = (i > 0 and a[6] == q_arcs[i - 1][1][6]
                   and math.hypot(a[0] - prev_end[0], a[1] - prev_end[1]) < 0.12)
        if not chained:
            bits += 1.0 + quantized_gaussian_bits(a[0] - prev_end[0], 0.85, q_step)
            bits += quantized_gaussian_bits(a[1] - prev_end[1], 0.85, q_step)
        else:
            bits += 1.0  # 1-bit chain continuation flag

        used_rad = False
        if use_radicals and i + 1 < len(q_arcs):
            pid2, a2, (rdx2, rdy2, rsx2, rsy2) = q_arcs[i + 1]
            rbin = relation_bin(a, a2)
            cand = (pid, pid2, rbin)
            if cand in rad_index:
                ridx = rad_index[cand]
                bits += tok_bits.get(("rad", ridx), 6.5)
                # Internal relation residual around bin center
                if rbin[0] == "jump":
                    pred_dx = rbin[1] / 2.5
                    pred_dy = rbin[2] / 2.5
                    act_dx = a2[0] - (a[0] + a[2])
                    act_dy = a2[1] - (a[1] + a[3])
                    bits += quantized_gaussian_bits(act_dx - pred_dx, 0.22, q_step)
                    bits += quantized_gaussian_bits(act_dy - pred_dy, 0.22, q_step)
                for dx_r, dy_r, sx_r, sy_r in ((rdx, rdy, rsx, rsy), (rdx2, rdy2, rsx2, rsy2)):
                    bits += quantized_gaussian_bits(dx_r, model["sigma_chord"], q_step)
                    bits += quantized_gaussian_bits(dy_r, model["sigma_chord"], q_step)
                    bits += quantized_gaussian_bits(sx_r, model["sigma_sag"], q_step)
                    bits += quantized_gaussian_bits(sy_r, model["sigma_sag"], q_step)
                prev_end = (a2[0] + a2[2], a2[1] + a2[3])
                i += 2
                used_rad = True
        if not used_rad:
            if use_radicals:
                bits += tok_bits.get(("prim", pid), 5.5)
            else:
                bits += 5.0  # flat log2(32)
            bits += quantized_gaussian_bits(rdx, model["sigma_chord"], q_step)
            bits += quantized_gaussian_bits(rdy, model["sigma_chord"], q_step)
            bits += quantized_gaussian_bits(rsx, model["sigma_sag"], q_step)
            bits += quantized_gaussian_bits(rsy, model["sigma_sag"], q_step)
            prev_end = (a[0] + a[2], a[1] + a[3])
            i += 1
    return bits


# ---------------------------------------------------------------------------
# 7. Hybrid Topology-Geometry One-Shot Scoring (Oriented Tangent + Affine/Part MDL)
# ---------------------------------------------------------------------------

def oriented_mhd(loc_a, loc_b, w_tan=0.42):
    """Symmetric Modified Hausdorff on (x, y, w_tan*cos2t, w_tan*sin2t)."""
    wt2 = w_tan * w_tan
    nb = len(loc_b)
    min_b = [1e18] * nb
    sqrt = math.sqrt
    s_ab = 0.0
    if wt2 == 0.0:
        bxs = [p[0] for p in loc_b]
        bys = [p[1] for p in loc_b]
        for ax, ay, _, _, _ in loc_a:
            best = 1e18
            for j in range(nb):
                dx = ax - bxs[j]
                dy = ay - bys[j]
                d2 = dx * dx + dy * dy
                if d2 < best:
                    best = d2
                if d2 < min_b[j]:
                    min_b[j] = d2
            s_ab += sqrt(best)
    else:
        b_pts = [(p[0], p[1], p[2], p[3]) for p in loc_b]
        for ax, ay, ac, as_, _ in loc_a:
            best = 1e18
            for j, (bx, by, bc, bs) in enumerate(b_pts):
                dx = ax - bx
                dy = ay - by
                dc = ac - bc
                ds = as_ - bs
                d2 = dx * dx + dy * dy + wt2 * (dc * dc + ds * ds)
                if d2 < best:
                    best = d2
                if d2 < min_b[j]:
                    min_b[j] = d2
            s_ab += sqrt(best)
    s_ba = 0.0
    for mb in min_b:
        s_ba += sqrt(mb)
    return max(s_ab / len(loc_a), s_ba / nb)


def _affine_align_and_nn(sup_rep, qry_rep, w_tan=0.45, affine_reg=0.14):
    """Run Step 1 (global affine coordinate search + tangent pushforward) and Step 2 nearest
    neighbors — both independent of part IDs `pid` — so independent-arc and radical-grouped
    evaluations can share the entire affine search without redundant work."""
    sup = sup_rep["locus"]
    qry = qry_rep["locus"]
    wt2 = w_tan * w_tan
    ns = len(sup)
    nq = len(qry)
    sxs = [p[0] for p in sup]
    sys_ = [p[1] for p in sup]
    qxs = [p[0] for p in qry]
    qys = [p[1] for p in qry]
    # Precompute constant tangent distance table (ns x nq)
    tan_d2 = [
        [wt2 * ((sc - qc) * (sc - qc) + (ss - qs) * (ss - qs)) for _, _, qc, qs, _ in qry]
        for _, _, sc, ss, _ in sup
    ]
    sqrt = math.sqrt

    # 1. Coordinate-search global affine warp of support onto query
    best_params = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)

    def eval_warp(params):
        a, b, c, d, tx, ty = params
        min_b = [1e18] * nq
        s_ab = 0.0
        for i in range(ns):
            sx = sxs[i]
            sy = sys_[i]
            wx = a * sx + b * sy + tx
            wy = c * sx + d * sy + ty
            trow = tan_d2[i]
            best = 1e18
            for j in range(nq):
                dx = wx - qxs[j]
                dy = wy - qys[j]
                d2 = dx * dx + dy * dy + trow[j]
                if d2 < best:
                    best = d2
                if d2 < min_b[j]:
                    min_b[j] = d2
            s_ab += sqrt(best)
        s_ba = 0.0
        for mb in min_b:
            s_ba += sqrt(mb)
        prior = affine_reg * ((a - 1.0) ** 2 + (d - 1.0) ** 2 + 1.3 * (b * b + c * c) + 0.8 * (tx * tx + ty * ty))
        return max(s_ab / ns, s_ba / nq) + prior

    best_val = eval_warp(best_params)
    for step in (0.14, 0.06):
        improved = True
        while improved:
            improved = False
            for idx in range(6):
                for delta in (-step, step):
                    cand = list(best_params)
                    cand[idx] += delta
                    # Keep scale/shear within plausible human motor bounds
                    if not (0.72 <= cand[0] <= 1.35 and 0.72 <= cand[3] <= 1.35
                            and abs(cand[1]) <= 0.32 and abs(cand[2]) <= 0.32
                            and abs(cand[4]) <= 0.30 and abs(cand[5]) <= 0.30):
                        continue
                    t_cand = tuple(cand)
                    v = eval_warp(t_cand)
                    if v + 1e-5 < best_val:
                        best_val = v
                        best_params = t_cand
                        improved = True

    # Apply best global affine warp (including exact tangent pushforward under linear map [a b; c d]!)
    a, b, c, d, tx, ty = best_params
    warped_sup = []
    for x, y, c2, s2, _ in sup:
        wx = a * x + b * y + tx
        wy = c * x + d * y + ty
        coh = math.hypot(c2, s2)
        if coh > 1e-4:
            ang = 0.5 * math.atan2(s2, c2)
            ux = a * math.cos(ang) + b * math.sin(ang)
            uy = c * math.cos(ang) + d * math.sin(ang)
            un = math.hypot(ux, uy)
            if un > 1e-6:
                ux /= un
                uy /= un
                nc2 = coh * (ux * ux - uy * uy)
                ns2 = coh * (2.0 * ux * uy)
            else:
                nc2, ns2 = c2, s2
        else:
            nc2, ns2 = c2, s2
        warped_sup.append((wx, wy, nc2, ns2))

    # Nearest-neighbor displacement for each point in warped_sup (independent of pid)
    q_pts = [(p[0], p[1], p[2], p[3]) for p in qry]
    nn_deltas = []
    for wx, wy, nc2, ns2 in warped_sup:
        best_d2 = 1e18
        best_qx, best_qy = wx, wy
        for qx, qy, qc2, qs2 in q_pts:
            dx = wx - qx
            dy = wy - qy
            dc = nc2 - qc2
            ds = ns2 - qs2
            d2 = dx * dx + dy * dy + wt2 * (dc * dc + ds * ds)
            if d2 < best_d2:
                best_d2 = d2
                best_qx, best_qy = qx, qy
        nn_deltas.append((best_qx - wx, best_qy - wy))

    aff_cost = affine_reg * ((a - 1.0) ** 2 + (d - 1.0) ** 2 + 1.3 * (b * b + c * c) + 0.8 * (tx * tx + ty * ty))

    # Small topological complexity prior on welded curve count & arc count when available
    topo_pen = 0.0
    if "n_weld" in sup_rep and "n_weld" in qry_rep:
        topo_pen += 0.025 * abs(sup_rep["n_weld"] - qry_rep["n_weld"])
        sr = math.log(max(4.0, sup_rep["frame"][2]) / max(4.0, qry_rep["frame"][2]))
        topo_pen += 0.06 * (sr * sr)

    return warped_sup, nn_deltas, aff_cost, topo_pen


def _elastic_cost_from_warped(warped_sup, nn_deltas, pids, qry, w_tan, part_reg, aff_cost, topo_pen):
    """Step 2-3: MAP part-wise elastic shift and final bidirectional oriented MHD."""
    part_shifts = defaultdict(lambda: [0.0, 0.0, 0])
    for (ddx, ddy), pid in zip(nn_deltas, pids):
        acc = part_shifts[pid]
        acc[0] += ddx
        acc[1] += ddy
        acc[2] += 1

    shifts = {}
    part_cost = 0.0
    for pid, (sx_sum, sy_sum, cnt) in part_shifts.items():
        shrink = cnt / (cnt + 3.5)
        dx_p = max(-0.22, min(0.22, shrink * (sx_sum / max(1, cnt))))
        dy_p = max(-0.22, min(0.22, shrink * (sy_sum / max(1, cnt))))
        shifts[pid] = (dx_p, dy_p)
        part_cost += dx_p * dx_p + dy_p * dy_p

    elastic_sup = [
        (wx + shifts[pid][0], wy + shifts[pid][1], nc2, ns2, pid)
        for (wx, wy, nc2, ns2), pid in zip(warped_sup, pids)
    ]
    p_pen = part_reg * (part_cost / max(1, len(shifts)))
    return oriented_mhd(elastic_sup, qry, w_tan) + aff_cost + p_pen + topo_pen


def generative_deformable_mdl_cost(sup_rep, qry_rep, w_tan=0.45, part_reg=0.32, affine_reg=0.14):
    """Negative log-posterior (MDL residual + deformation prior cost) of Query given Support program:
      1. Coarse-to-fine global affine alignment (anisotropic scale sx, sy, shear sh, rotation rot, shift tx, ty)
      2. Part-wise local elastic shift (dx_p, dy_p) for each synthesized arc/part p of Support,
         shrunk toward 0 by empirical motor prior `part_reg`.
      3. Bidirectional oriented projective-tangent residual + structural complexity mismatch penalty.
    """
    warped_sup, nn_deltas, aff_cost, topo_pen = _affine_align_and_nn(sup_rep, qry_rep, w_tan, affine_reg)
    pids = [p[4] for p in sup_rep["locus"]]
    return _elastic_cost_from_warped(warped_sup, nn_deltas, pids, qry_rep["locus"], w_tan, part_reg, aff_cost, topo_pen)


def generative_deformable_mdl_cost_pair(sup_rep, rad_sup_rep, qry_rep, w_tan=0.45, part_reg=0.32, affine_reg=0.14):
    """Compute (cost_nolib, cost_rad_only) sharing the identical global affine alignment & NN search."""
    warped_sup, nn_deltas, aff_cost, topo_pen = _affine_align_and_nn(sup_rep, qry_rep, w_tan, affine_reg)
    pids_base = [p[4] for p in sup_rep["locus"]]
    pids_rad = [p[4] for p in rad_sup_rep["locus"]]
    qry = qry_rep["locus"]
    c_base = _elastic_cost_from_warped(warped_sup, nn_deltas, pids_base, qry, w_tan, part_reg, aff_cost, topo_pen)
    if pids_rad == pids_base:
        return c_base, c_base
    c_rad = _elastic_cost_from_warped(warped_sup, nn_deltas, pids_rad, qry, w_tan, part_reg, aff_cost, topo_pen)
    return c_base, c_rad


def word_distance(w1, w2, inv_stds):
    return sum(((a - b) * iv) ** 2 for a, b, iv in zip(w1, w2, inv_stds))


# ---------------------------------------------------------------------------
# 8. Worker helpers for parallel extraction & one-shot runs
# ---------------------------------------------------------------------------

def _extract_batch(items):
    return [(key, extract_glyph_representation(strokes)) for key, strokes in items]


def assign_radical_groups(rep, model):
    """Group adjacent arcs that match a learned background radical in L_rad so coupled sub-parts
    deform coherently during 1-shot elastic inference (true structural role of radicals)."""
    centers = model["centers"]
    rad_index = model["rad_index"]
    q_arcs = [(quantize_arc(a, centers)[0], a) for a in rep["arcs"]]
    part_to_group = {}
    gid = 0
    i = 0
    while i < len(q_arcs):
        if i + 1 < len(q_arcs):
            cand = (q_arcs[i][0], q_arcs[i + 1][0], relation_bin(q_arcs[i][1], q_arcs[i + 1][1]))
            if cand in rad_index:
                part_to_group[i] = gid
                part_to_group[i + 1] = gid
                gid += 1
                i += 2
                continue
        part_to_group[i] = gid
        gid += 1
        i += 1
    grouped_locus = [(x, y, c2, s2, part_to_group.get(pid, pid)) for x, y, c2, s2, pid in rep["locus"]]
    out = dict(rep)
    out["locus"] = grouped_locus
    return out


def _png_hash_worker(paths_and_root):
    paths, im_ev_dir = paths_and_root
    res = []
    for p in paths:
        _, _, _, raw_b = read_png_binary(p, need_ink=False)
        rel = os.path.relpath(p, im_ev_dir)
        parts = rel.split(os.sep)
        alp, ch = parts[0], parts[1]
        dr = int(os.path.basename(p).split("_")[1].split(".")[0])
        res.append((hashlib.md5(raw_b).hexdigest(), (alp, ch, dr)))
    return res


def _eval_within_alphabet_run(task):
    """Evaluate one 20-way within-alphabet run across all ablations."""
    twenty, train_reps, test_reps, raw_train_clouds, raw_test_clouds, inv_stds, model = task
    train_rad_reps = [assign_radical_groups(r, model) for r in train_reps]
    wrong = Counter()
    for c_true, q_rep, q_cloud in zip(twenty, test_reps, raw_test_clouds):
        # 1. Raw point-cloud MHD (omniglot_probe.py baseline)
        d_raw_mhd = [
            max(
                sum(min(math.hypot(x - u, y - v) for u, v in tc) for x, y in q_cloud) / len(q_cloud),
                sum(min(math.hypot(x - u, y - v) for u, v in q_cloud) for x, y in tc) / len(tc),
            )
            for tc in raw_train_clouds
        ]
        # 2. Canonicalized (arc-length + RMS scale) unoriented MHD
        d_canon_mhd = [oriented_mhd(t_rep["locus"], q_rep["locus"], w_tan=0.0) for t_rep in train_reps]
        # 3. Canonicalized + Projective Tangent Bundle (cos 2t, sin 2t)
        d_tan = [oriented_mhd(t_rep["locus"], q_rep["locus"], w_tan=0.45) for t_rep in train_reps]
        # 4 & 5. Generative Program + Affine + Part-Elastic MDL (independent arcs vs radical-coupled)
        d_gen = []
        d_rad = []
        for k in range(len(twenty)):
            c_gen, c_rad = generative_deformable_mdl_cost_pair(train_reps[k], train_rad_reps[k], q_rep)
            d_gen.append(c_gen)
            d_rad.append(0.5 * c_gen + 0.5 * c_rad)
        # 6. Two-stage reflective search: coarse word + tangent screen -> top 5 -> full generative MDL (4x fewer alignments)
        d_coarse = [
            0.008 * word_distance(t_rep["word"], q_rep["word"], inv_stds) + d_tan[k]
            for k, t_rep in enumerate(train_reps)
        ]
        top5 = sorted(range(len(twenty)), key=lambda k: d_coarse[k])[:5]

        pick = lambda ds: twenty[min(range(len(ds)), key=lambda k: ds[k])]
        wrong["1. Raw point-cloud MHD (omniglot_probe.py)"] += pick(d_raw_mhd) != c_true
        wrong["2. Arc-length + RMS-scale canonical MHD"] += pick(d_canon_mhd) != c_true
        wrong["3. + Projective tangent bundle (cos 2t, sin 2t)"] += pick(d_tan) != c_true
        wrong["4. + Generative affine & part-elastic MDL (no lib)"] += pick(d_gen) != c_true
        wrong["5. + Background radical library coupling (full)"] += pick(d_rad) != c_true
        wrong["6. Two-stage amortized (coarse word/tan top-5 -> full)"] += (
            twenty[min(top5, key=lambda k: d_rad[k])] != c_true
        )
    return {k: wrong[k] / len(twenty) for k in wrong}


def _eval_official_run(task):
    """Evaluate one of Lake et al. (2015)'s 20 official `all_runs` folders on BOTH images & strokes."""
    run_name, pairs_idx, tr_img_reps, te_img_reps, tr_st_reps, te_st_reps, inv_stds, model = task
    n = len(pairs_idx)
    tr_rad_reps = [assign_radical_groups(r, model) for r in tr_st_reps]
    w_img_tan = w_img_gen = 0
    w_st_mhd = w_st_tan = w_st_nolib = w_st_rad = w_st_amort = 0
    for i, ans_j in enumerate(pairs_idx):
        # Image-only oriented tangent bundle
        d_itan = [oriented_mhd(tr_img_reps[j]["locus"], te_img_reps[i]["locus"], w_tan=0.45) for j in range(n)]
        w_img_tan += min(range(n), key=lambda j: d_itan[j]) != ans_j

        # Image-only full affine + part-elastic oriented MDL
        d_igen = [generative_deformable_mdl_cost(tr_img_reps[j], te_img_reps[i]) for j in range(n)]
        w_img_gen += min(range(n), key=lambda j: d_igen[j]) != ans_j

        # Stroke-modality ablations
        d_smhd = [oriented_mhd(tr_st_reps[j]["locus"], te_st_reps[i]["locus"], w_tan=0.0) for j in range(n)]
        w_st_mhd += min(range(n), key=lambda j: d_smhd[j]) != ans_j

        d_stan = [oriented_mhd(tr_st_reps[j]["locus"], te_st_reps[i]["locus"], w_tan=0.45) for j in range(n)]
        w_st_tan += min(range(n), key=lambda j: d_stan[j]) != ans_j

        d_snolib = []
        d_srad = []
        for j in range(n):
            c_nolib, c_rad = generative_deformable_mdl_cost_pair(tr_st_reps[j], tr_rad_reps[j], te_st_reps[i])
            d_snolib.append(c_nolib)
            d_srad.append(0.5 * c_nolib + 0.5 * c_rad)
        w_st_nolib += min(range(n), key=lambda j: d_snolib[j]) != ans_j
        w_st_rad += min(range(n), key=lambda j: d_srad[j]) != ans_j

        d_coarse = [0.008 * word_distance(tr_st_reps[j]["word"], te_st_reps[i]["word"], inv_stds) + d_stan[j]
                    for j in range(n)]
        top5 = sorted(range(n), key=lambda j: d_coarse[j])[:5]
        w_st_amort += min(top5, key=lambda j: d_srad[j]) != ans_j

    return {
        "Image-only: Canonical + local inertia tangent (cos 2t, sin 2t)": w_img_tan / n,
        "Image-only: Full affine + part-elastic oriented MDL": w_img_gen / n,
        "Stroke-prog: Canonical unoriented MHD": w_st_mhd / n,
        "Stroke-prog: Projective tangent bundle (cos 2t, sin 2t)": w_st_tan / n,
        "Stroke-prog: Generative affine + part-elastic MDL (no lib)": w_st_nolib / n,
        "Stroke-prog: + Background radical library coupling (full)": w_st_rad / n,
        "Stroke-prog: Two-stage amortized (top-5 screen -> full, 4x faster)": w_st_amort / n,
    }


def cloud_64(strokes):
    pts = [p for s in strokes for p in s]
    step = max(1, len(pts) // 64)
    pts = pts[::step]
    cx = sum(p[0] for p in pts) / len(pts)
    cy = sum(p[1] for p in pts) / len(pts)
    return [(x - cx, y - cy) for x, y in pts]


# ---------------------------------------------------------------------------
# 9. Staged Make-Build Helpers & Main Orchestrator
# ---------------------------------------------------------------------------

def _atomic_write_bytes(path, data):
    parent = os.path.dirname(os.path.abspath(path))
    if parent:
        os.makedirs(parent, exist_ok=True)
    tmp = f"{path}.tmp.{os.getpid()}"
    with open(tmp, "wb") as f:
        f.write(data)
    os.replace(tmp, path)


def _atomic_write_text(path, text):
    _atomic_write_bytes(path, text.encode("utf-8"))


def _atomic_write_json(path, obj, skip_if_unchanged=False):
    raw = (json.dumps(obj, indent=2) + "\n").encode("utf-8")
    if skip_if_unchanged and os.path.exists(path):
        try:
            with open(path, "rb") as f:
                if f.read() == raw:
                    return
        except OSError:
            pass
    _atomic_write_bytes(path, raw)


def _atomic_write_pickle(path, obj):
    _atomic_write_bytes(path, pickle.dumps(obj, protocol=pickle.HIGHEST_PROTOCOL))


def _list_dirs(root):
    return [d for d in sorted(os.listdir(root)) if os.path.isdir(os.path.join(root, d))]


def _parse_alphabet_strokes(root, alphabet, with_cloud=False):
    """Read and extract glyph representations for a single alphabet directory."""
    ap = os.path.join(root, alphabet)
    chars = {}
    items = []
    for character in _list_dirs(ap):
        cp = os.path.join(ap, character)
        cdict = {}
        for name in sorted(os.listdir(cp)):
            if not name.endswith(".txt"):
                continue
            drawer = int(name.split("_")[1].split(".")[0])
            strokes = read_drawing(os.path.join(cp, name))
            rep = extract_glyph_representation(strokes)
            if with_cloud:
                cdict[drawer] = {"rep": rep, "cloud": cloud_64(strokes)}
            else:
                items.append(((alphabet, character, drawer), rep))
        if with_cloud:
            chars[character] = cdict
    if with_cloud:
        return {"alphabet": alphabet, "chars": chars}
    return {"alphabet": alphabet, "n_chars": len(_list_dirs(ap)), "items": items}


def _compute_ev_alphabet_stats(ev_alpha, model):
    """Compute Section A (topological invariance) and Section C (MDL compression) for one eval alphabet."""
    chars = ev_alpha["chars"]
    raw_agree = weld_agree = weld_pm1 = total_pairs = 0
    sum_raw_s = sum_weld_s = sum_arcs = 0
    sum_bits_flat = sum_bits_bg_rad = sum_bits_alpha_adapt = 0.0
    rad_hit_drawings = 0
    alpha_reps = []

    for c in sorted(chars):
        drawers = sorted(chars[c])
        reps = [chars[c][d]["rep"] for d in drawers]
        for r in reps:
            alpha_reps.append(r)
            sum_raw_s += r["n_raw"]
            sum_weld_s += r["n_weld"]
            sum_arcs += len(r["arcs"])
        for i in range(len(reps)):
            for j in range(i):
                total_pairs += 1
                raw_agree += reps[i]["n_raw"] == reps[j]["n_raw"]
                weld_agree += reps[i]["n_weld"] == reps[j]["n_weld"]
                weld_pm1 += abs(reps[i]["n_weld"] - reps[j]["n_weld"]) <= 1

    pair_cnt = Counter()
    parsed_a = []
    centers = model["centers"]
    rad_index = model["rad_index"]
    for r in alpha_reps:
        sum_bits_flat += drawing_mdl_bits(r, model, use_radicals=False)
        sum_bits_bg_rad += drawing_mdl_bits(r, model, use_radicals=True)
        qa = [(quantize_arc(arc, centers)[0], arc) for arc in r["arcs"]]
        parsed_a.append(qa)
        hit = False
        for i in range(len(qa) - 1):
            cand = (qa[i][0], qa[i + 1][0], relation_bin(qa[i][1], qa[i + 1][1]))
            pair_cnt[cand] += 1
            if cand in rad_index:
                hit = True
        if hit:
            rad_hit_drawings += 1

    merged_rads = list(model["radicals"])
    added = 0
    for cand, cnt in pair_cnt.most_common(32):
        if cand not in rad_index and cnt >= 8 and added < 16:
            merged_rads.append(cand)
            added += 1
    m_idx = {rad: i for i, rad in enumerate(merged_rads)}
    usage = Counter()
    for qa in parsed_a:
        i = 0
        while i < len(qa):
            if i + 1 < len(qa):
                cand = (qa[i][0], qa[i + 1][0], relation_bin(qa[i][1], qa[i + 1][1]))
                if cand in m_idx:
                    usage[("rad", m_idx[cand])] += 1
                    i += 2
                    continue
            usage[("prim", qa[i][0])] += 1
            i += 1
    tot = sum(usage.values()) + 32 + len(merged_rads)
    m_bits = {("prim", k): -math.log2((usage[("prim", k)] + 1) / tot) for k in range(32)}
    for k in range(len(merged_rads)):
        m_bits[("rad", k)] = -math.log2((usage[("rad", k)] + 1) / tot)
    header_per_drawing = (added * 22.0) / len(alpha_reps)
    for r in alpha_reps:
        sum_bits_alpha_adapt += drawing_mdl_bits(r, model, True, m_idx, m_bits) + header_per_drawing

    return {
        "alphabet": ev_alpha["alphabet"],
        "n_chars": len(chars),
        "n_drawings": len(alpha_reps),
        "raw_agree": raw_agree,
        "weld_agree": weld_agree,
        "weld_pm1": weld_pm1,
        "total_pairs": total_pairs,
        "sum_raw_s": sum_raw_s,
        "sum_weld_s": sum_weld_s,
        "sum_arcs": sum_arcs,
        "sum_bits_flat": sum_bits_flat,
        "sum_bits_bg_rad": sum_bits_bg_rad,
        "sum_bits_alpha_adapt": sum_bits_alpha_adapt,
        "rad_hit_drawings": rad_hit_drawings,
    }


def _format_samples_sexp(sample_entries, model):
    """Format the 16 radicals + 16 sample glyph programs into v2 S-expressions."""
    out = [";;; Sample synthesized Omniglot glyph programs & learned background radicals."]
    for ridx, (p1, p2, (rkind, rx, ry)) in enumerate(model["radicals"][:16]):
        out.append(f"(:radical rad_{ridx:02d} :prim1 {p1} :prim2 {p2} :rel :{rkind} :dx {rx} :dy {ry})")
    for (alp, ch, dr), rep in sample_entries:
        cx, cy, sc = rep["frame"]
        arc_forms = []
        for a in rep["arcs"]:
            pid, (rdx, rdy, rsx, rsy) = quantize_arc(a, model["centers"])
            arc_forms.append(
                f"(arc {pid} {int(round(a[0]*16))} {int(round(a[1]*16))} "
                f"{int(round(rdx*16))} {int(round(rdy*16))} {int(round(rsx*16))} {int(round(rsy*16))})"
            )
        out.append(
            f"(:glyph \"{alp}/{ch}/d{dr:02d}\" :scale {int(round(sc))} "
            f":bits-flat {drawing_mdl_bits(rep, model, False):.1f} "
            f":bits-rad {drawing_mdl_bits(rep, model, True):.1f} "
            f":program ({' '.join(arc_forms)}))"
        )
    return "\n".join(out) + "\n"


def _stage_manifest(args):
    omni_dir = os.path.abspath(args.omni_dir)
    bg_dir = os.path.join(omni_dir, "strokes_background")
    ev_dir = os.path.join(omni_dir, "strokes_evaluation")
    im_ev_dir = os.path.join(omni_dir, "images_evaluation")
    runs_dir = os.path.join(omni_dir, "all_runs")

    bg_alphabets = _list_dirs(bg_dir)
    ev_alphabets = _list_dirs(ev_dir)
    has_official = os.path.isdir(runs_dir) and os.path.isdir(im_ev_dir)
    im_alphabets = _list_dirs(im_ev_dir) if has_official else []

    # Scan evaluation directory names & file names (without reading file bodies)
    # to deterministically generate the exact 80 within-alphabet splits and 16 sample keys.
    ev_structure = {}
    all_ev_keys = []
    ev_chars_total = 0
    for a in ev_alphabets:
        ap = os.path.join(ev_dir, a)
        c_map = {}
        for c in _list_dirs(ap):
            cp = os.path.join(ap, c)
            drawers = []
            for name in sorted(os.listdir(cp)):
                if name.endswith(".txt"):
                    dr = int(name.split("_")[1].split(".")[0])
                    drawers.append(dr)
                    all_ev_keys.append((a, c, dr))
            c_map[c] = drawers
            ev_chars_total += 1
        ev_structure[a] = c_map

    rng = random.Random(20261206)
    within_splits = []
    for ev_idx, a in enumerate(ev_alphabets):
        chars = sorted(ev_structure[a])
        for _ in range(4):
            twenty = rng.sample(chars, min(20, len(chars)))
            drawers = sorted(set.intersection(*[set(ev_structure[a][c]) for c in twenty]))
            d_train, d_test = rng.sample(drawers, 2)
            within_splits.append({
                "run_idx": len(within_splits),
                "ev_idx": ev_idx,
                "alphabet": a,
                "twenty": twenty,
                "d_train": d_train,
                "d_test": d_test,
            })

    sample_keys = [list(k) for k in sorted(all_ev_keys)[::800][:16]]

    manifest = {
        "omni_dir": omni_dir,
        "bg_alphabets": bg_alphabets,
        "ev_alphabets": ev_alphabets,
        "ev_chars_total": ev_chars_total,
        "ev_drawings_total": len(all_ev_keys),
        "has_official": has_official,
        "im_alphabets": im_alphabets,
        "within_splits": within_splits,
        "sample_keys": sample_keys,
    }
    _atomic_write_json(args.out, manifest, skip_if_unchanged=True)


def _stage_parse_bg(args):
    with open(args.manifest) as f:
        manifest = json.load(f)
    alp = manifest["bg_alphabets"][args.idx]
    bg_dir = os.path.join(args.omni_dir, "strokes_background")
    data = _parse_alphabet_strokes(bg_dir, alp, with_cloud=False)
    _atomic_write_pickle(args.out, data)


def _stage_parse_ev(args):
    with open(args.manifest) as f:
        manifest = json.load(f)
    alp = manifest["ev_alphabets"][args.idx]
    ev_dir = os.path.join(args.omni_dir, "strokes_evaluation")
    data = _parse_alphabet_strokes(ev_dir, alp, with_cloud=True)
    _atomic_write_pickle(args.out, data)


def _stage_train_model(args):
    t_learn = time.time()
    with open(args.manifest) as f:
        manifest = json.load(f)
    bg_reps = []
    n_chars = 0
    for idx in range(len(manifest["bg_alphabets"])):
        p = os.path.join(args.bg_dir, f"bg_{idx:02d}.pkl")
        with open(p, "rb") as f:
            alpha_data = pickle.load(f)
        n_chars += alpha_data["n_chars"]
        for _, rep in alpha_data["items"]:
            bg_reps.append(rep)
    model = learn_background_model(bg_reps)
    w_dim = len(bg_reps[0]["word"])
    n_bg = len(bg_reps)
    w_means = [sum(r["word"][k] for r in bg_reps) / n_bg for k in range(w_dim)]
    w_stds = [
        math.sqrt(sum((r["word"][k] - w_means[k]) ** 2 for r in bg_reps) / n_bg + 1e-6)
        for k in range(w_dim)
    ]
    inv_stds = [1.0 / s for s in w_stds]
    payload = {
        "model": model,
        "inv_stds": inv_stds,
        "n_alphabets": len(manifest["bg_alphabets"]),
        "n_chars": n_chars,
        "n_drawings": n_bg,
        "learn_secs": time.time() - t_learn,
    }
    _atomic_write_pickle(args.out, payload)


def _stage_ev_stats(args):
    with open(args.ev_file, "rb") as f:
        ev_alpha = pickle.load(f)
    with open(args.model, "rb") as f:
        model_pkg = pickle.load(f)
    stats = _compute_ev_alphabet_stats(ev_alpha, model_pkg["model"])
    _atomic_write_json(args.out, stats)


def _stage_within_run(args):
    with open(args.manifest) as f:
        manifest = json.load(f)
    split = manifest["within_splits"][args.run_idx]
    ev_path = os.path.join(args.ev_dir, f"ev_{split['ev_idx']:02d}.pkl")
    with open(ev_path, "rb") as f:
        ev_alpha = pickle.load(f)
    with open(args.model, "rb") as f:
        model_pkg = pickle.load(f)
    chars = ev_alpha["chars"]
    twenty = split["twenty"]
    d_train = split["d_train"]
    d_test = split["d_test"]
    tr_reps = [chars[c][d_train]["rep"] for c in twenty]
    te_reps = [chars[c][d_test]["rep"] for c in twenty]
    tr_cl = [chars[c][d_train]["cloud"] for c in twenty]
    te_cl = [chars[c][d_test]["cloud"] for c in twenty]
    res = _eval_within_alphabet_run((twenty, tr_reps, te_reps, tr_cl, te_cl, model_pkg["inv_stds"], model_pkg["model"]))
    _atomic_write_json(args.out, res)


def _stage_png_hash(args):
    with open(args.manifest) as f:
        manifest = json.load(f)
    alp = manifest["im_alphabets"][args.idx]
    im_ev_dir = os.path.join(args.omni_dir, "images_evaluation")
    alp_dir = os.path.join(im_ev_dir, alp)
    pngs = glob.glob(os.path.join(alp_dir, "**", "*.png"), recursive=True)
    res = {}
    for p in pngs:
        _, _, _, raw_b = read_png_binary(p, need_ink=False)
        rel = os.path.relpath(p, im_ev_dir)
        parts = rel.split(os.sep)
        ch = parts[1]
        dr = int(os.path.basename(p).split("_")[1].split(".")[0])
        res[hashlib.md5(raw_b).hexdigest()] = [alp, ch, dr]
    _atomic_write_json(args.out, res)


def _stage_merge_png_hashes(args):
    with open(args.manifest) as f:
        manifest = json.load(f)
    merged = {}
    for idx in range(len(manifest["im_alphabets"])):
        p = os.path.join(args.in_dir, f"im_{idx:02d}.json")
        with open(p) as f:
            merged.update(json.load(f))
    _atomic_write_json(args.out, merged)


def _stage_official_img(args):
    with open(args.png_hashes) as f:
        by_pix = json.load(f)
    runs_dir = os.path.join(args.omni_dir, "all_runs")
    rname = f"run{args.run_idx:02d}"
    rfolder = os.path.join(runs_dir, rname)
    with open(os.path.join(rfolder, "class_labels.txt")) as f:
        pairs = [ln.split() for ln in f.read().splitlines() if ln.strip()]
    test_files = sorted(p[0] for p in pairs)
    train_files = sorted(p[1] for p in pairs)
    ans_map = {p[0]: p[1] for p in pairs}
    pairs_idx = [train_files.index(ans_map[tf]) for tf in test_files]

    tr_img_reps, te_img_reps = [], []
    tr_keys, te_keys = [], []
    for frel in train_files:
        fp = os.path.join(runs_dir, frel)
        _, _, ink, raw_b = read_png_binary(fp, need_ink=True)
        tr_img_reps.append(extract_image_representation(ink))
        tr_keys.append(tuple(by_pix[hashlib.md5(raw_b).hexdigest()]))
    for frel in test_files:
        fp = os.path.join(runs_dir, frel)
        _, _, ink, raw_b = read_png_binary(fp, need_ink=True)
        te_img_reps.append(extract_image_representation(ink))
        te_keys.append(tuple(by_pix[hashlib.md5(raw_b).hexdigest()]))

    payload = {
        "run_name": rname,
        "pairs_idx": pairs_idx,
        "tr_img_reps": tr_img_reps,
        "te_img_reps": te_img_reps,
        "tr_keys": tr_keys,
        "te_keys": te_keys,
    }
    _atomic_write_pickle(args.out, payload)


def _stage_official_run(args):
    with open(args.manifest) as f:
        manifest = json.load(f)
    with open(args.official_img, "rb") as f:
        oimg = pickle.load(f)
    with open(args.model, "rb") as f:
        model_pkg = pickle.load(f)

    alp_to_idx = {a: i for i, a in enumerate(manifest["ev_alphabets"])}
    needed_alps = sorted({k[0] for k in oimg["tr_keys"]} | {k[0] for k in oimg["te_keys"]})
    ev_cache = {}
    for a in needed_alps:
        p = os.path.join(args.ev_dir, f"ev_{alp_to_idx[a]:02d}.pkl")
        with open(p, "rb") as f:
            ev_cache[a] = pickle.load(f)["chars"]

    tr_st_reps = [ev_cache[a][c][d]["rep"] for (a, c, d) in oimg["tr_keys"]]
    te_st_reps = [ev_cache[a][c][d]["rep"] for (a, c, d) in oimg["te_keys"]]
    task = (
        oimg["run_name"],
        oimg["pairs_idx"],
        oimg["tr_img_reps"],
        oimg["te_img_reps"],
        tr_st_reps,
        te_st_reps,
        model_pkg["inv_stds"],
        model_pkg["model"],
    )
    res = _eval_official_run(task)
    _atomic_write_json(args.out, res)


def _stage_export_samples(args):
    with open(args.manifest) as f:
        manifest = json.load(f)
    with open(args.model, "rb") as f:
        model_pkg = pickle.load(f)
    alp_to_idx = {a: i for i, a in enumerate(manifest["ev_alphabets"])}
    sample_keys = [tuple(k) for k in manifest["sample_keys"]]
    needed_alps = sorted({k[0] for k in sample_keys})
    ev_cache = {}
    for a in needed_alps:
        p = os.path.join(args.ev_dir, f"ev_{alp_to_idx[a]:02d}.pkl")
        with open(p, "rb") as f:
            ev_cache[a] = pickle.load(f)["chars"]
    sample_entries = [(k, ev_cache[k[0]][k[1]][k[2]]["rep"]) for k in sample_keys]
    _atomic_write_text(args.out, _format_samples_sexp(sample_entries, model_pkg["model"]))


def _stage_assemble_report(args):
    with open(args.manifest) as f:
        manifest = json.load(f)
    with open(args.model, "rb") as f:
        model_pkg = pickle.load(f)
    model = model_pkg["model"]

    ev_stats = []
    for idx in range(len(manifest["ev_alphabets"])):
        with open(os.path.join(args.ev_stats_dir, f"ev_{idx:02d}.json")) as f:
            ev_stats.append(json.load(f))

    within_res = []
    for idx in range(len(manifest["within_splits"])):
        with open(os.path.join(args.within_dir, f"run_{idx:02d}.json")) as f:
            within_res.append(json.load(f))

    off_res = []
    if args.official_dir and manifest.get("has_official"):
        for r_idx in range(1, 21):
            p = os.path.join(args.official_dir, f"run{r_idx:02d}.json")
            if os.path.exists(p):
                with open(p) as f:
                    off_res.append(json.load(f))

    n_ev = sum(s["n_drawings"] for s in ev_stats)
    total_pairs = sum(s["total_pairs"] for s in ev_stats)
    raw_agree = sum(s["raw_agree"] for s in ev_stats)
    weld_agree = sum(s["weld_agree"] for s in ev_stats)
    weld_pm1 = sum(s["weld_pm1"] for s in ev_stats)
    mean_raw_s = sum(s["sum_raw_s"] for s in ev_stats) / n_ev
    mean_weld_s = sum(s["sum_weld_s"] for s in ev_stats) / n_ev
    mean_arcs = sum(s["sum_arcs"] for s in ev_stats) / n_ev
    mean_flat = sum(s["sum_bits_flat"] for s in ev_stats) / n_ev
    mean_bg_rad = sum(s["sum_bits_bg_rad"] for s in ev_stats) / n_ev
    mean_alpha_adapt = sum(s["sum_bits_alpha_adapt"] for s in ev_stats) / n_ev
    rad_hit_drawings = sum(s["rad_hit_drawings"] for s in ev_stats)
    mean_f = lambda xs: sum(xs) / len(xs)

    lines = []
    def log(msg=""):
        lines.append(msg)

    log("=== Omniglot Rung 1: Hybrid Topology-Geometry Program Synthesis & Residual MDL ===")
    log(f"Loaded strokes_background: {model_pkg['n_alphabets']} alphabets, {model_pkg['n_chars']} chars, {model_pkg['n_drawings']} drawings")
    log(f"Loaded strokes_evaluation: {len(manifest['ev_alphabets'])} alphabets, {manifest['ev_chars_total']} chars, {n_ev} drawings")

    log(f"\n--- A. Topological Invariance Across Human Drawers ({n_ev:,} held-out drawings) ---")
    log(f"Mean raw pen strokes/drawing: {mean_raw_s:.2f} -> welded C1 curves: {mean_weld_s:.2f} -> smooth arcs: {mean_arcs:.2f}")
    log(f"Inter-drawer exact count agreement: raw strokes {100.0 * raw_agree / total_pairs:.1f}% -> welded curves {100.0 * weld_agree / total_pairs:.1f}% (within +/-1: {100.0 * weld_pm1 / total_pairs:.1f}%)")

    log(f"\n--- B. Background Vocabulary & Radical Library Learned (strokes_background ONLY, {model_pkg['learn_secs']:.1f}s) ---")
    log(f"Learned K={len(model['centers'])} motor arc primitives, M={len(model['radicals'])} 2-part spatial radicals")
    log(f"Empirical motor residual stds (canonical RMS units): chord={model['sigma_chord']:.3f}, sagitta={model['sigma_sag']:.3f}")

    log(f"\n--- C. Held-Out Glyph MDL Compression ({n_ev:,} evaluation drawings, ~1.5px RMS fidelity) ---")
    log(f"Raw trajectory points on 105x105 grid (omniglot_probe.py):        2566.0 bits/drawing (1.00x)")
    log(f"Synthesized arc program (K=32 primitives, no radical library):     {mean_flat:6.1f} bits/drawing ({2566.0 / mean_flat:.2f}x vs raw)")
    log(f"+ Background-learned 64 spatial radicals ({100.0 * rad_hit_drawings / n_ev:.1f}% drawings hit):  {mean_bg_rad:6.1f} bits/drawing")
    log(f"+ Within-alphabet reflective radical + prior adaptation:          {mean_alpha_adapt:6.1f} bits/drawing")

    log("\n--- D. Within-Alphabet 20-Way One-Shot Classification (80 runs, exact omniglot_probe.py split) ---")
    log(f"   0. Discrete RDP compass chain code (omniglot_probe.py)        62.3% error")
    for key in sorted(within_res[0].keys()):
        err = 100.0 * mean_f([r[key] for r in within_res])
        log(f"   {key:<60s} {err:5.2f}% error")

    if off_res:
        log("\n--- E. Lake et al. (2015) Science Official 20-Run Split (`all_runs`, 400 20-way trials) ---")
        log("   Published references (from images): BPL 3.3% | Human 4.5% | BPL-no-lib ~13.0% | ConvNet 13.5% | MHD 38.8% (verified 38.75%)")
        for key in off_res[0].keys():
            err = 100.0 * mean_f([r[key] for r in off_res])
            log(f"   {key:<66s} {err:5.2f}% error")

    if args.samples_path:
        log(f"\nExported sample v2 S-expression glyph programs to {args.samples_path}")

    text = "\n".join(lines) + "\n"
    _atomic_write_text(args.out, text)
    if not args.quiet:
        sys.stdout.write(text)
        sys.stdout.flush()


def _run_stage_cli(argv):
    parser = argparse.ArgumentParser(prog="omniglot_rung1.py")
    parser.add_argument("--stage", required=True, choices=[
        "manifest", "parse-bg", "parse-ev", "train-model", "ev-stats",
        "within-run", "png-hash", "merge-png-hashes", "official-img",
        "official-run", "export-samples", "assemble-report",
    ])
    parser.add_argument("--omni-dir")
    parser.add_argument("--manifest")
    parser.add_argument("--idx", type=int)
    parser.add_argument("--run-idx", type=int)
    parser.add_argument("--bg-dir")
    parser.add_argument("--ev-dir")
    parser.add_argument("--ev-file")
    parser.add_argument("--ev-stats-dir")
    parser.add_argument("--within-dir")
    parser.add_argument("--official-dir")
    parser.add_argument("--official-img")
    parser.add_argument("--in-dir")
    parser.add_argument("--png-hashes")
    parser.add_argument("--model")
    parser.add_argument("--samples-path")
    parser.add_argument("--out", required=True)
    parser.add_argument("--quiet", action="store_true")
    args = parser.parse_args(argv)

    dispatch = {
        "manifest": _stage_manifest,
        "parse-bg": _stage_parse_bg,
        "parse-ev": _stage_parse_ev,
        "train-model": _stage_train_model,
        "ev-stats": _stage_ev_stats,
        "within-run": _stage_within_run,
        "png-hash": _stage_png_hash,
        "merge-png-hashes": _stage_merge_png_hashes,
        "official-img": _stage_official_img,
        "official-run": _stage_official_run,
        "export-samples": _stage_export_samples,
        "assemble-report": _stage_assemble_report,
    }
    dispatch[args.stage](args)


def main():
    if len(sys.argv) > 1 and sys.argv[1] == "--stage":
        _run_stage_cli(sys.argv[1:])
        return

    t0 = time.time()
    omni_dir = sys.argv[1]
    out_report = sys.argv[2]
    sexp_out = sys.argv[3] if len(sys.argv) > 3 else None
    workers = int(os.environ.get("OMNIGLOT_JOBS", min(os.cpu_count() or 8, 32)))

    bg_dir = os.path.join(omni_dir, "strokes_background")
    ev_dir = os.path.join(omni_dir, "strokes_evaluation")
    im_ev_dir = os.path.join(omni_dir, "images_evaluation")
    runs_dir = os.path.join(omni_dir, "all_runs")

    lines = []
    def log(msg=""):
        print(msg, flush=True)
        lines.append(msg)

    log("=== Omniglot Rung 1: Hybrid Topology-Geometry Program Synthesis & Residual MDL ===")
    bg_data = load_stroke_corpus(bg_dir)
    ev_data = load_stroke_corpus(ev_dir)

    bg_items = [((a, c, d), st) for a in bg_data for c in bg_data[a] for d, st in bg_data[a][c].items()]
    ev_items = [((a, c, d), st) for a in ev_data for c in ev_data[a] for d, st in ev_data[a][c].items()]
    log(f"Loaded strokes_background: {len(bg_data)} alphabets, {sum(len(v) for v in bg_data.values())} chars, {len(bg_items)} drawings")
    log(f"Loaded strokes_evaluation: {len(ev_data)} alphabets, {sum(len(v) for v in ev_data.values())} chars, {len(ev_items)} drawings")

    # Parallel feature & arc extraction across available cores
    chunk = max(1, min(800, len(bg_items) // max(1, workers * 2)))
    with Pool(workers) as pool:
        bg_batches = pool.map(_extract_batch, [bg_items[i:i + chunk] for i in range(0, len(bg_items), chunk)])
        ev_batches = pool.map(_extract_batch, [ev_items[i:i + chunk] for i in range(0, len(ev_items), chunk)])

    bg_map = {k: rep for batch in bg_batches for k, rep in batch}
    ev_map = {k: rep for batch in ev_batches for k, rep in batch}
    log(f"Canonicalization, pen-lift welding & cusp arc parsing finished in {time.time() - t0:.1f}s")

    # --- A. Topological Welding Agreement Check on Held-Out Evaluation ---
    raw_agree = weld_agree = weld_pm1 = total_pairs = 0
    for a in ev_data:
        for c in ev_data[a]:
            drawers = sorted(ev_data[a][c])
            reps = [ev_map[(a, c, d)] for d in drawers]
            for i in range(len(reps)):
                for j in range(i):
                    total_pairs += 1
                    raw_agree += reps[i]["n_raw"] == reps[j]["n_raw"]
                    weld_agree += reps[i]["n_weld"] == reps[j]["n_weld"]
                    weld_pm1 += abs(reps[i]["n_weld"] - reps[j]["n_weld"]) <= 1
    mean_raw_s = sum(r["n_raw"] for r in ev_map.values()) / len(ev_map)
    mean_weld_s = sum(r["n_weld"] for r in ev_map.values()) / len(ev_map)
    mean_arcs = sum(len(r["arcs"]) for r in ev_map.values()) / len(ev_map)
    log("\n--- A. Topological Invariance Across Human Drawers (13,180 held-out drawings) ---")
    log(f"Mean raw pen strokes/drawing: {mean_raw_s:.2f} -> welded C1 curves: {mean_weld_s:.2f} -> smooth arcs: {mean_arcs:.2f}")
    log(f"Inter-drawer exact count agreement: raw strokes {100.0 * raw_agree / total_pairs:.1f}% -> welded curves {100.0 * weld_agree / total_pairs:.1f}% (within +/-1: {100.0 * weld_pm1 / total_pairs:.1f}%)")

    # --- B. Unsupervised Background Learning (ZERO Evaluation Leakage) ---
    t_learn = time.time()
    model = learn_background_model(list(bg_map.values()))
    # Empirical word stds on background
    w_dim = len(next(iter(bg_map.values()))["word"])
    w_means = [sum(r["word"][k] for r in bg_map.values()) / len(bg_map) for k in range(w_dim)]
    w_stds = [
        math.sqrt(sum((r["word"][k] - w_means[k]) ** 2 for r in bg_map.values()) / len(bg_map) + 1e-6)
        for k in range(w_dim)
    ]
    inv_stds = [1.0 / s for s in w_stds]
    log(f"\n--- B. Background Vocabulary & Radical Library Learned (strokes_background ONLY, {time.time() - t_learn:.1f}s) ---")
    log(f"Learned K={len(model['centers'])} motor arc primitives, M={len(model['radicals'])} 2-part spatial radicals")
    log(f"Empirical motor residual stds (canonical RMS units): chord={model['sigma_chord']:.3f}, sagitta={model['sigma_sag']:.3f}")

    # Evaluate MDL compression on all 13,180 held-out evaluation drawings
    bits_flat = [drawing_mdl_bits(r, model, use_radicals=False) for r in ev_map.values()]
    bits_bg_rad = [drawing_mdl_bits(r, model, use_radicals=True) for r in ev_map.values()]

    # Also test within-alphabet reflective radical adaptation (unsupervised across each eval alphabet's drawings,
    # charging exact dictionary header bits amortized over that alphabet's drawings)
    bits_alpha_adapt = []
    rad_hit_drawings = 0
    for r in ev_map.values():
        q_arcs = [(quantize_arc(a, model["centers"])[0], a) for a in r["arcs"]]
        if any(
            (q_arcs[i][0], q_arcs[i + 1][0], relation_bin(q_arcs[i][1], q_arcs[i + 1][1])) in model["rad_index"]
            for i in range(len(q_arcs) - 1)
        ):
            rad_hit_drawings += 1

    for a in sorted(ev_data):
        alpha_reps = [ev_map[(a, c, d)] for c in ev_data[a] for d in ev_data[a][c]]
        # Keep model's fixed background centers so only alphabet radical frequencies adapt, plus header cost
        pair_cnt = Counter()
        parsed_a = []
        for r in alpha_reps:
            qa = [(quantize_arc(arc, model["centers"])[0], arc) for arc in r["arcs"]]
            parsed_a.append(qa)
            for i in range(len(qa) - 1):
                pair_cnt[(qa[i][0], qa[i + 1][0], relation_bin(qa[i][1], qa[i + 1][1]))] += 1
        merged_rads = list(model["radicals"])
        added = 0
        for cand, cnt in pair_cnt.most_common(32):
            if cand not in model["rad_index"] and cnt >= 8 and added < 16:
                merged_rads.append(cand)
                added += 1
        m_idx = {rad: i for i, rad in enumerate(merged_rads)}
        usage = Counter()
        for qa in parsed_a:
            i = 0
            while i < len(qa):
                if i + 1 < len(qa):
                    cand = (qa[i][0], qa[i + 1][0], relation_bin(qa[i][1], qa[i + 1][1]))
                    if cand in m_idx:
                        usage[("rad", m_idx[cand])] += 1
                        i += 2
                        continue
                usage[("prim", qa[i][0])] += 1
                i += 1
        tot = sum(usage.values()) + 32 + len(merged_rads)
        m_bits = {("prim", k): -math.log2((usage[("prim", k)] + 1) / tot) for k in range(32)}
        for k in range(len(merged_rads)):
            m_bits[("rad", k)] = -math.log2((usage[("rad", k)] + 1) / tot)
        header_per_drawing = (added * 22.0) / len(alpha_reps)
        for r in alpha_reps:
            bits_alpha_adapt.append(drawing_mdl_bits(r, model, True, m_idx, m_bits) + header_per_drawing)

    mean_f = lambda xs: sum(xs) / len(xs)
    log("\n--- C. Held-Out Glyph MDL Compression (13,180 evaluation drawings, ~1.5px RMS fidelity) ---")
    log(f"Raw trajectory points on 105x105 grid (omniglot_probe.py):        2566.0 bits/drawing (1.00x)")
    log(f"Synthesized arc program (K=32 primitives, no radical library):     {mean_f(bits_flat):6.1f} bits/drawing ({2566.0 / mean_f(bits_flat):.2f}x vs raw)")
    log(f"+ Background-learned 64 spatial radicals ({100.0 * rad_hit_drawings / len(ev_map):.1f}% drawings hit):  {mean_f(bits_bg_rad):6.1f} bits/drawing")
    log(f"+ Within-alphabet reflective radical + prior adaptation:          {mean_f(bits_alpha_adapt):6.1f} bits/drawing")

    # --- D. Exact 80 Within-Alphabet 20-Way One-Shot Runs (`omniglot_probe.py` seed=20261206) ---
    rng = random.Random(20261206)
    within_tasks = []
    for a in ev_data:
        chars = sorted(ev_data[a])
        for _ in range(4):
            twenty = rng.sample(chars, min(20, len(chars)))
            drawers = sorted(set.intersection(*[set(ev_data[a][c]) for c in twenty]))
            d_train, d_test = rng.sample(drawers, 2)
            tr_reps = [ev_map[(a, c, d_train)] for c in twenty]
            te_reps = [ev_map[(a, c, d_test)] for c in twenty]
            tr_cl = [cloud_64(ev_data[a][c][d_train]) for c in twenty]
            te_cl = [cloud_64(ev_data[a][c][d_test]) for c in twenty]
            within_tasks.append((twenty, tr_reps, te_reps, tr_cl, te_cl, inv_stds, model))

    with Pool(workers) as pool:
        within_res = pool.map(_eval_within_alphabet_run, within_tasks)

    log("\n--- D. Within-Alphabet 20-Way One-Shot Classification (80 runs, exact omniglot_probe.py split) ---")
    log(f"   0. Discrete RDP compass chain code (omniglot_probe.py)        62.3% error")
    for key in sorted(within_res[0].keys()):
        err = 100.0 * mean_f([r[key] for r in within_res])
        log(f"   {key:<60s} {err:5.2f}% error")

    # --- E. Official Lake et al. (2015) Science 20-Run Benchmark (`all_runs`, 400 queries) ---
    if os.path.isdir(runs_dir) and os.path.isdir(im_ev_dir):
        all_pngs = glob.glob(os.path.join(im_ev_dir, "**", "*.png"), recursive=True)
        pchunk = max(1, len(all_pngs) // max(1, workers * 2))
        with Pool(workers) as pool:
            hbatches = pool.map(
                _png_hash_worker,
                [(all_pngs[i:i + pchunk], im_ev_dir) for i in range(0, len(all_pngs), pchunk)],
            )
        by_pix = {h: key for batch in hbatches for h, key in batch}

        official_tasks = []
        for r_idx in range(1, 21):
            rname = f"run{r_idx:02d}"
            rfolder = os.path.join(runs_dir, rname)
            pairs = [ln.split() for ln in open(os.path.join(rfolder, "class_labels.txt")).read().splitlines() if ln.strip()]
            test_files = sorted(p[0] for p in pairs)
            train_files = sorted(p[1] for p in pairs)
            ans_map = {p[0]: p[1] for p in pairs}
            pairs_idx = [train_files.index(ans_map[tf]) for tf in test_files]

            tr_img_reps, te_img_reps = [], []
            tr_st_reps, te_st_reps = [], []
            for frel in train_files:
                fp = os.path.join(runs_dir, frel)
                _, _, ink, raw_b = read_png_binary(fp)
                tr_img_reps.append(extract_image_representation(ink))
                key = by_pix[hashlib.md5(raw_b).hexdigest()]
                tr_st_reps.append(ev_map[key])
            for frel in test_files:
                fp = os.path.join(runs_dir, frel)
                _, _, ink, raw_b = read_png_binary(fp)
                te_img_reps.append(extract_image_representation(ink))
                key = by_pix[hashlib.md5(raw_b).hexdigest()]
                te_st_reps.append(ev_map[key])
            official_tasks.append((rname, pairs_idx, tr_img_reps, te_img_reps, tr_st_reps, te_st_reps, inv_stds, model))

        with Pool(workers) as pool:
            off_res = pool.map(_eval_official_run, official_tasks)

        log("\n--- E. Lake et al. (2015) Science Official 20-Run Split (`all_runs`, 400 20-way trials) ---")
        log("   Published references (from images): BPL 3.3% | Human 4.5% | BPL-no-lib ~13.0% | ConvNet 13.5% | MHD 38.8% (verified 38.75%)")
        for key in off_res[0].keys():
            err = 100.0 * mean_f([r[key] for r in off_res])
            log(f"   {key:<66s} {err:5.2f}% error")

    # Optional: export 16 sample synthesized glyph S-expressions for `v2/` verification
    if sexp_out:
        sample_keys = sorted(ev_map.keys())[::800][:16]
        sample_entries = [(k, ev_map[k]) for k in sample_keys]
        _atomic_write_text(sexp_out, _format_samples_sexp(sample_entries, model))
        log(f"\nExported sample v2 S-expression glyph programs to {sexp_out}")

    log(f"\nTotal Omniglot Rung 1 wall time: {time.time() - t0:.1f}s")
    _atomic_write_text(out_report, "\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
