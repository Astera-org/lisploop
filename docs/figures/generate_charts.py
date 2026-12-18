#!/usr/bin/env python3
"""Generate publication-ready vector (.pdf, .svg) and high-DPI raster (.png) benchmark charts
for v2/README.md and docs/information_routing_and_experimentation.md.

Uses standalone LaTeX + pgfplots/TikZ -> pdflatex (native vector PDF with Computer Modern math)
-> pdftocairo -svg (vector SVG) + pdftocairo -png -r 300 (high-DPI raster PNG for Markdown).
When v2/gates/results/{multipass,x7,physics}.txt exist, parses live numbers directly; otherwise
uses the verified leak-free Stage-5 recorded figures so `make figures` succeeds on a clean checkout.
"""

import os
import re
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
RESULTS_DIR = os.path.join(ROOT, "v2", "gates", "results")

PREAMBLE = r"""\documentclass[border=8pt]{standalone}
\usepackage[T1]{fontenc}
\usepackage{lmodern}
\usepackage{amsmath,amssymb}
\usepackage{xcolor}
\usepackage{pgfplots}
\pgfplotsset{compat=1.18}
\usetikzlibrary{patterns,positioning,arrows.meta,calc}

% Colorblind-safe publication palette (Okabe-Ito / Nature-inspired)
\definecolor{cRecord}{HTML}{94A3B8}
\definecolor{cCold}{HTML}{475569}
\definecolor{cPlain}{HTML}{D97706}
\definecolor{cStruct}{HTML}{0284C7}
\definecolor{cFull}{HTML}{0F766E}
\definecolor{cLearn}{HTML}{F59E0B}
\definecolor{cLeak}{HTML}{DC2626}
\definecolor{cGain}{HTML}{15803D}
\definecolor{cGrid}{HTML}{CBD5E1}

\pgfplotsset{
  dashline/.style={
    legend image code/.code={
      \draw[dashed, cCold, line width=0.95pt] (0cm,0cm) -- (0.55cm,0cm);
    }
  },
  pubaxis/.style={
    axis lines*=left,
    ymajorgrids=true,
    grid style={dashed, draw=cGrid, line width=0.4pt},
    tick align=outside,
    tick style={draw=black!60, line width=0.4pt},
    axis line style={draw=black!75, line width=0.55pt},
    label style={font=\small},
    tick label style={font=\footnotesize},
    every axis legend/.append style={
      font=\scriptsize,
      draw=black!22,
      fill=white,
      rounded corners=1.5pt,
      inner sep=2.5pt,
      column sep=5pt
    }
  }
}
"""


def parse_multipass():
    """Parse leak-free multipass.txt if available; else return verified defaults."""
    data = {
        "n_train": 417,
        "n_s0": 51,
        "n_test": 365,
        "arms": {
            "pass0-cold":   {"sound": 193, "imp": 5, "g": 0,  "l": 0,  "srch": 3519.38, "lrn": 0.00,  "tot": 3519.38, "spd": 1.00},
            "plain-lib":    {"sound": 207, "imp": 8, "g": 26, "l": 12, "srch": 3224.23, "lrn": 33.08, "tot": 3257.31, "spd": 0.97},
            "pass1-struct": {"sound": 210, "imp": 6, "g": 24, "l": 7,  "srch": 3208.39, "lrn": 39.64, "tot": 3248.04, "spd": 0.87},
            "pass1-full":   {"sound": 210, "imp": 6, "g": 24, "l": 7,  "srch": 3208.35, "lrn": 39.65, "tot": 3248.00, "spd": 0.87},
        },
        "domains": {
            "lf250":    {"n": 42,  "pass0-cold": 21, "plain-lib": 20, "pass1-struct": 20, "pass1-full": 20},
            "eclist":   {"n": 54,  "pass0-cold": 49, "plain-lib": 50, "pass1-struct": 49, "pass1-full": 49},
            "sygus":    {"n": 27,  "pass0-cold": 6,  "plain-lib": 6,  "pass1-struct": 6,  "pass1-full": 6},
            "1darc":    {"n": 112, "pass0-cold": 31, "plain-lib": 36, "pass1-struct": 36, "pass1-full": 36},
            "symmetry": {"n": 60,  "pass0-cold": 50, "plain-lib": 49, "pass1-struct": 50, "pass1-full": 50},
            "physics":  {"n": 70,  "pass0-cold": 36, "plain-lib": 46, "pass1-struct": 49, "pass1-full": 49},
        },
    }
    mp_path = os.path.join(RESULTS_DIR, "multipass.txt")
    if not os.path.exists(mp_path):
        return data
    txt = open(mp_path).read()
    if "pass0-cold" not in txt or "| QUICK" in txt:
        return data
    m_sp = re.search(r"D_train\s*=\s*(\d+)\s*tasks\s*\(incl\.\s*(\d+)\s*Stage-0\)\s*\|\s*D_test\s*=\s*(\d+)", txt)
    if m_sp:
        data["n_train"], data["n_s0"], data["n_test"] = map(int, m_sp.groups())
    for arm in ["pass0-cold", "plain-lib", "pass1-struct", "pass1-full"]:
        m = re.search(
            rf"^{arm}\s+(\d+)\s+[+-]?\d+\s+(\d+)\s+\+(\d+)/-(\d+)\s+([\d,]+)\s+([\d,]+)\s+([\d,]+)\s+[+-]?[\d.]+%\s+[+-]?[\d.]+%\s+([\d.]+)x",
            txt,
            re.M,
        )
        if m:
            snd, imp, g, l, srch, lrn, tot, spd = m.groups()
            data["arms"][arm] = {
                "sound": int(snd),
                "imp": int(imp),
                "g": int(g),
                "l": int(l),
                "srch": int(srch.replace(",", "")) / 1e6,
                "lrn": int(lrn.replace(",", "")) / 1e6,
                "tot": int(tot.replace(",", "")) / 1e6,
                "spd": float(spd),
            }
    dom_order = ["lf250", "eclist", "sygus", "1darc", "symmetry", "physics"]
    for arm in ["pass0-cold", "plain-lib", "pass1-struct", "pass1-full"]:
        m = re.search(rf"^\s+{arm}\s+((?:\d+/\d+\(\d+\)\s*)+)", txt, re.M)
        if m:
            cells = re.findall(r"(\d+)/(\d+)\((\d+)\)", m.group(1))
            if len(cells) == 6:
                for d, (snd, _imp, cnt) in zip(dom_order, cells):
                    data["domains"][d]["n"] = int(cnt)
                    data["domains"][d][arm] = int(snd)
    return data


def parse_x7():
    """Parse full leak-free x7.txt if available; else return verified Stage-5 defaults."""
    data = {
        "lifted": {
            "n": 120,
            "cold-p4": {"sound": 99,  "imp": 4, "tot": 287.05},
            "placebo": {"sound": 101, "imp": 4, "tot": 268.14},
            "full":    {"sound": 100, "imp": 5, "tot": 290.91},
            "wake":    {"sound": 103, "imp": 3, "tot": 265.54},
        },
        "eclist": {
            "n": 217,
            "cold-p4": {"sound": 171, "imp": 7, "tot": 1301.96},
            "placebo": {"sound": 171, "imp": 7, "tot": 1317.09},
            "full":    {"sound": 175, "imp": 7, "tot": 1461.14},
            "wake":    {"sound": 175, "imp": 7, "tot": 1474.53},
        },
        "lf250": {
            "n": 250,
            "cold-p4": {"sound": 129, "imp": 5, "tot": 6081.59},
            "placebo": {"sound": 130, "imp": 5, "tot": 6179.20},
            "full":    {"sound": 130, "imp": 3, "tot": 6479.90},
            "wake":    {"sound": 130, "imp": 4, "tot": 6465.98},
        },
        "1darc-xfer": {
            "n": 900,
            "cold-p4": {"sound": 179, "imp": 23, "tot": 13659.54},
            "placebo": {"sound": 178, "imp": 24, "tot": 14004.31},
            "full":    {"sound": 310, "imp": 21, "tot": 11957.08},
            "wake":    {"sound": 304, "imp": 23, "tot": 11807.20},
        },
    }
    x7_path = os.path.join(RESULTS_DIR, "x7.txt")
    if not os.path.exists(x7_path):
        return data
    txt = open(x7_path).read()
    if "| QUICK" in txt:
        return data
    suite_map = {
        "LIFTED": "lifted",
        "ECLIST": "eclist",
        "LF250": "lf250",
        "1DARC-XFER": "1darc-xfer",
    }
    blocks = re.split(r"^={40,}\nSUITE\s+([A-Z0-9-]+):", txt, flags=re.M)
    # blocks = [prefix, suite1, body1, suite2, body2, ...]
    for idx in range(1, len(blocks) - 1, 2):
        sname = blocks[idx].strip()
        body = blocks[idx + 1]
        if sname not in suite_map:
            continue
        key = suite_map[sname]
        m_tasks = re.search(r"Tasks:\s*\d+\s*total\s*\((\d+)\s*scored", body)
        if m_tasks:
            data[key]["n"] = int(m_tasks.group(1))
        for raw_arm, dst_key in [("cold-p4", "cold-p4"), ("placebo", "placebo"),
                                 ("full", "full"), ("full+wake", "wake")]:
            m_arm = re.search(
                rf"^{re.escape(raw_arm)}\s+(\d+)\s+(\d+)\s+\d+\s+\d+\s+([\d,]+)\s+([\d,]+)\s+([\d,]+)",
                body,
                re.M,
            )
            if m_arm:
                snd, imp, _srch, _lrn, tot = m_arm.groups()
                data[key][dst_key] = {
                    "sound": int(snd),
                    "imp": int(imp),
                    "tot": int(tot.replace(",", "")) / 1e6,
                }
    return data


def parse_physics():
    """Parse leak-free physics.txt if available; else return verified defaults."""
    data = {
        "arms": {
            "cold-nosym":        {"sound": 52,  "imp": 1, "law": 0,  "srch": 2516.03, "extra": 0.00},
            "cold-sym":          {"sound": 61,  "imp": 1, "law": 19, "srch": 2361.57, "extra": 0.00},
            "closed-loop-nosym": {"sound": 95,  "imp": 1, "law": 0,  "srch": 1411.76, "extra": 19.48},
            "closed-loop-sym":   {"sound": 104, "imp": 1, "law": 26, "srch": 1252.62, "extra": 21.65},
            "lib-nosym":         {"sound": 104, "imp": 1, "law": 0,  "srch": 1318.57, "extra": 0.00},
            "lib-sym":           {"sound": 115, "imp": 1, "law": 26, "srch": 982.45,  "extra": 3.29},
        },
        "families": [
            ("elastic-momentum",     "Momentum",    20, 9,  13, 9,  13, 9,  13),
            ("work-energy-torque",   "Work/Torque", 20, 9,  12, 9,  12, 9,  12),
            ("circuits-gas-optics",  "Circuits/Opt",18, 13, 15, 13, 15, 13, 15),
            ("symplectic-dynamics",  "Symplectic",  14, 11, 11, 14, 14, 14, 14),
            ("continuity-flux",      "Cont. Flux",  16, 1,  1,  16, 16, 16, 16),
            ("reversible-ca",        "Rev. CA",     14, 2,  2,  14, 14, 14, 13),
            ("coupled-two-field",    "2-Field",     12, 0,  0,  12, 12, 12, 12),
            ("spectral-lattice",     "Spectral",    14, 1,  1,  1,  1,  10, 13),
            ("dissipative-controls", "Dissip. Ctrl",12, 6,  6,  6,  6,  7,  7),
        ],
    }
    ph_path = os.path.join(RESULTS_DIR, "physics.txt")
    if not os.path.exists(ph_path):
        return data
    txt = open(ph_path).read()
    for arm in data["arms"]:
        m = re.search(
            rf"^{arm}\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*(\d+)\s*\|\s*([\d,]+)\s*\|\s*([\d,]+)",
            txt,
            re.M,
        )
        if m:
            snd, imp, _und, _uns, law, srch, ext = m.groups()
            data["arms"][arm] = {
                "sound": int(snd),
                "imp": int(imp),
                "law": int(law),
                "srch": int(srch.replace(",", "")) / 1e6,
                "extra": int(ext.replace(",", "")) / 1e6,
            }
    new_fams = []
    for key, short, n_default, *_ in data["families"]:
        m = re.search(rf"^{key}\s*\|\s*(\d+)((?:\s*\|\s*\d+/\s*\d+\s*\([^)]+\))+)", txt, re.M)
        if m:
            nt = int(m.group(1))
            pairs = re.findall(r"(\d+)/\s*\d+", m.group(2))
            if len(pairs) == 6:
                cn, cs, ln, ls, cln, cls = map(int, pairs)
                new_fams.append((key, short, nt, cn, cs, cln, cls, ln, ls))
                continue
        new_fams.append([f for f in data["families"] if f[0] == key][0])
    data["families"] = new_fams
    return data


def parse_public():
    """Parse public.txt (4 external cold suites, 1,476 tasks) if available; else verified defaults."""
    data = {
        "lf250":  {"n": 250, "rec_snd": 116, "rec_imp": 10, "rec_cells": 6983.85,  "snd": 129, "imp": 5,  "cells": 6081.59},
        "eclist": {"n": 217, "rec_snd": 168, "rec_imp": 13, "rec_cells": 1561.28,  "snd": 171, "imp": 7,  "cells": 1301.96},
        "sygus":  {"n": 109, "rec_snd": 34,  "rec_imp": 1,  "rec_cells": 1448.63,  "snd": 40,  "imp": 0,  "cells": 1349.17},
        "1darc":  {"n": 900, "rec_snd": 118, "rec_imp": 28, "rec_cells": 16206.77, "snd": 179, "imp": 23, "cells": 13659.54},
    }
    pub_path = os.path.join(RESULTS_DIR, "public.txt")
    if not os.path.exists(pub_path):
        return data
    txt = open(pub_path).read()
    for s in ["lf250", "eclist", "sygus", "1darc"]:
        m = re.search(
            rf"^{s},\s*[^\n]+:\s*(\d+)\s*tasks\s+at\s+[\d,]+\s*cells\n"
            rf"\s*sound\s+(\d+),\s*impostors\s+(\d+),[^\n]*?;\s*([\d,]+)\s*cells[^\n]*\n"
            rf"\s*the record,\s*on the same\s+\d+\s*tasks:\s*sound\s+(\d+),\s*impostors\s+(\d+),[^\n]*?;\s*([\d,]+)\s*cells",
            txt,
            re.M,
        )
        if m:
            nt, snd, imp, cells, rsnd, rimp, rcells = m.groups()
            data[s] = {
                "n": int(nt),
                "snd": int(snd),
                "imp": int(imp),
                "cells": int(cells.replace(",", "")) / 1e6,
                "rec_snd": int(rsnd),
                "rec_imp": int(rimp),
                "rec_cells": int(rcells.replace(",", "")) / 1e6,
            }
    return data


def parse_x4():
    """Parse x4.txt (plain, early, tentative, wake across 339 held-out tasks) if available."""
    data = {
        "n": 339,
        "vocab_cells": 4.30,
        "plain":     {"snd": 286, "imp": 10, "cells": 2973.20, "op2": 129, "op3": 100, "op4": 57},
        "early":     {"snd": 300, "imp": 7,  "cells": 1395.35, "op2": 127, "op3": 107, "op4": 66},
        "tentative": {"snd": 298, "imp": 8,  "cells": 1293.26, "op2": 127, "op3": 106, "op4": 65},
        "wake":      {"snd": 304, "imp": 7,  "cells": 1058.15, "op2": 127, "op3": 109, "op4": 68},
    }
    x4_path = os.path.join(RESULTS_DIR, "x4.txt")
    if not os.path.exists(x4_path):
        return data
    txt = open(x4_path).read()
    mv = re.search(r"The vocabulary, built once:\s*[\d.]+\s*s,\s*([\d,]+)\s*cells", txt)
    if mv:
        data["vocab_cells"] = int(mv.group(1).replace(",", "")) / 1e6
    blocks = re.split(r"^arm\s+([a-z0-9-]+):", txt, flags=re.M)
    for idx in range(1, len(blocks) - 1, 2):
        arm = blocks[idx].strip()
        body = blocks[idx + 1]
        if arm not in data or not isinstance(data[arm], dict):
            continue
        mh = re.search(r"^held out\s+(\d+)\s+(\d+)\s+(\d+)\s+\d+\s+\d+\s+([\d,]+)", body, re.M)
        if mh:
            nt, snd, imp, cells = mh.groups()
            data["n"] = int(nt)
            data[arm]["snd"] = int(snd)
            data[arm]["imp"] = int(imp)
            data[arm]["cells"] = int(cells.replace(",", "")) / 1e6
        for k in (2, 3, 4):
            mk = re.search(rf"^\s*made with {k} operators\s+\d+\s+(\d+)", body, re.M)
            if mk:
                data[arm][f"op{k}"] = int(mk.group(1))
    return data


def parse_symmetry():
    """Parse symmetry.txt (227 held-out tasks across off, law, auto) if available."""
    data = {
        "n": 227,
        "dec3_snd": 135,
        "dec3_tot": 4751.0,
        "off":  {"snd": 170, "imp": 2, "tot": 3290.88},
        "law":  {"snd": 182, "imp": 5, "tot": 2552.83},
        "auto": {"snd": 180, "imp": 5, "tot": 2457.16},
    }
    sym_path = os.path.join(RESULTS_DIR, "symmetry.txt")
    if not os.path.exists(sym_path):
        return data
    txt = open(sym_path).read()
    chunks = re.split(r"The panel for symmetry and reorientation:", txt)
    for ch in chunks[1:]:
        ma = re.search(r"^arm\s+([a-z0-9-]+),", ch, re.M)
        mi = re.search(r"^in all\s+(\d+)\s+(\d+)\s+(\d+)\s+\d+\s+\d+\s+\d+\s+([\d,]+)", ch, re.M)
        if not (ma and mi):
            continue
        arm = ma.group(1)
        if arm not in ("off", "law", "auto"):
            continue
        nt, snd, imp, cells = mi.groups()
        cat_cells = 0.0
        mc1 = re.search(r"more of library functions \(([\d,]+) cells\)", ch)
        mc2 = re.search(r"homomorphisms \(([\d,]+) cells\)", ch)
        if mc1:
            cat_cells = int(mc1.group(1).replace(",", "")) / 1e6
        elif mc2:
            cat_cells = int(mc2.group(1).replace(",", "")) / 1e6
        data["n"] = int(nt)
        data[arm] = {
            "snd": int(snd),
            "imp": int(imp),
            "tot": int(cells.replace(",", "")) / 1e6 + cat_cells,
        }
    return data


def build_fig1_multipass(mp):
    a = mp["arms"]
    nt = mp["n_test"]
    p0 = a["pass0-cold"]
    pl = a["plain-lib"]
    ps = a["pass1-struct"]
    pf = a["pass1-full"]

    r0 = 100.0 * p0["sound"] / nt
    rl = 100.0 * pl["sound"] / nt
    rs = 100.0 * ps["sound"] / nt
    rf = 100.0 * pf["sound"] / nt

    dl_tot = 100.0 * (pl["tot"] - p0["tot"]) / p0["tot"]
    ds_tot = 100.0 * (ps["tot"] - p0["tot"]) / p0["tot"]
    df_tot = 100.0 * (pf["tot"] - p0["tot"]) / p0["tot"]

    dom_keys = [("lf250", "LF250"), ("eclist", "DreamCoder"), ("sygus", "SyGuS"),
                ("1darc", "1D-ARC"), ("symmetry", "Symmetry"), ("physics", "Physics")]
    dom_p0 = " ".join(f"({i},{100.0*mp['domains'][k]['pass0-cold']/mp['domains'][k]['n']:.1f})" for i, (k, _) in enumerate(dom_keys))
    dom_pl = " ".join(f"({i},{100.0*mp['domains'][k]['plain-lib']/mp['domains'][k]['n']:.1f})" for i, (k, _) in enumerate(dom_keys))
    dom_ps = " ".join(f"({i},{100.0*mp['domains'][k]['pass1-struct']/mp['domains'][k]['n']:.1f})" for i, (k, _) in enumerate(dom_keys))
    dom_xtick = ",".join(str(i) for i in range(len(dom_keys)))
    dom_xlabels = ",".join(
        f"{{{lbl}\\\\[-1pt]\\tiny($N={mp['domains'][k]['n']}$)}}" for k, lbl in dom_keys
    )

    lift_clean = 100.0 * (pf["sound"] - p0["sound"]) / p0["sound"]
    loss_clean = 100.0 * pf["l"] / p0["sound"]

    return PREAMBLE + rf"""
\begin{{document}}
\begin{{tikzpicture}}

% --- Panel (a): Out-of-Sample Held-Out Solve Rate & Gained/Lost Delta ---
\begin{{axis}}[
  pubaxis,
  name=axA,
  width=10.6cm, height=5.8cm,
  ybar,
  bar width=22pt,
  ymin=42, ymax=64.5,
  enlarge x limits=0.20,
  ylabel={{Held-out sound solve rate (\%)}},
  xtick={{0,1,2,3}},
  xticklabels={{
    {{Pass-0\\[-1pt]Cold}},
    {{Warm: Plain\\[-1pt]Lib (No Struct)}},
    {{Warm: Learned\\[-1pt]Structure}},
    {{Warm: Full\\[-1pt](+Frozen Memo)}}
  }},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=1,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=10.4cm, yshift=20pt}},
  title={{(a) Out-of-Sample Held-Out Solve Rate\\($\mathcal{{D}}_{{\text{{test}}}} = {nt}$ unseen tasks; $\mathcal{{D}}_{{\text{{train}}}}\cap\mathcal{{D}}_{{\text{{test}}}}=\varnothing$)}}
]
  \addlegendimage{{dashline}}
  \addlegendentry{{Pass-0 Cold baseline ({r0:.1f}\%)}}
  \draw[dashed, cCold, line width=0.65pt] (axis cs:-1,{r0:.2f}) -- (axis cs:5,{r0:.2f});
  \addplot[ybar, bar shift=0pt, fill=cCold!85, draw=cCold!95!black, line width=0.5pt]
    coordinates {{(0,{r0:.2f})}};
  \addplot[ybar, bar shift=0pt, fill=cPlain!85, draw=cPlain!95!black, line width=0.5pt]
    coordinates {{(1,{rl:.2f})}};
  \addplot[ybar, bar shift=0pt, fill=cStruct!85, draw=cStruct!95!black, line width=0.5pt]
    coordinates {{(2,{rs:.2f})}};
  \addplot[ybar, bar shift=0pt, fill=cFull!85, draw=cFull!95!black, line width=0.5pt]
    coordinates {{(3,{rf:.2f})}};

  \node[anchor=south, font=\scriptsize\bfseries, align=center] at (axis cs:0,{r0:.2f})
    {{{p0['sound']}/{nt} ({r0:.1f}\%)\\[-1pt]\normalfont\tiny imp: {p0['imp']}}};
  \node[anchor=south, font=\scriptsize\bfseries, align=center, text=cPlain!80!black] at (axis cs:1,{rl:.2f})
    {{{pl['sound']}/{nt} (+{pl['sound']-p0['sound']})\\[-1pt]\normalfont\tiny +{pl['g']}/$-${pl['l']}, imp: {pl['imp']}}};
  \node[anchor=south, font=\scriptsize\bfseries, align=center, text=cStruct!80!black] at (axis cs:2,{rs:.2f})
    {{{ps['sound']}/{nt} (+{ps['sound']-p0['sound']})\\[-1pt]\normalfont\tiny +{ps['g']}/$-${ps['l']}, imp: {ps['imp']}}};
  \node[anchor=south, font=\scriptsize\bfseries, align=center, text=cFull!80!black] at (axis cs:3,{rf:.2f})
    {{{pf['sound']}/{nt} (+{pf['sound']-p0['sound']})\\[-1pt]\normalfont\tiny +{pf['g']}/$-${pf['l']}, imp: {pf['imp']}}};
\end{{axis}}

% --- Panel (b): Stacked Expense (Search + Complete Learn/Stage-0/Vocab/Catalog) ---
\begin{{axis}}[
  pubaxis,
  name=axB,
  at={{($(axA.east)+(2.2cm,0)$)}}, anchor=west,
  width=10.6cm, height=5.8cm,
  ybar stacked,
  bar width=22pt,
  ymin=0, ymax=4150,
  enlarge x limits=0.20,
  ylabel={{Total expense (millions of cells)}},
  xtick={{0,1,2,3}},
  xticklabels={{
    {{Pass-0\\[-1pt]Cold}},
    {{Warm: Plain\\[-1pt]Lib (No Struct)}},
    {{Warm: Learned\\[-1pt]Structure}},
    {{Warm: Full\\[-1pt](+Frozen Memo)}}
  }},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=2,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=10.4cm, yshift=20pt}},
  title={{(b) Amortized Expense: Search + Learn Ledger\\(Stage-0, Reflection, Guards, Sym \& Vocab; $B = 20\text{{M}}$)}}
]
  \addplot[fill=cStruct!78, draw=cStruct!95!black, line width=0.5pt]
    coordinates {{(0,{p0['srch']:.1f}) (1,{pl['srch']:.1f}) (2,{ps['srch']:.1f}) (3,{pf['srch']:.1f})}};
  \addlegendentry{{Test search cells}}
  \addplot[fill=cLearn!88, postaction={{pattern=north east lines, pattern color=black!45}}, draw=cPlain!95!black, line width=0.5pt]
    coordinates {{(0,{p0['lrn']:.2f}) (1,{pl['lrn']:.2f}) (2,{ps['lrn']:.2f}) (3,{pf['lrn']:.2f})}};
  \addlegendentry{{Learn \& Stage-0 setup cells}}

  \draw[dashed, cCold, line width=0.65pt] (axis cs:-1,{p0['tot']:.1f}) -- (axis cs:5,{p0['tot']:.1f});

  \node[anchor=south, font=\scriptsize\bfseries, align=center, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:0,{p0['tot']:.1f})
    {{{p0['tot']:.0f}M\\[-1pt]\normalfont\tiny(baseline)}};
  \node[anchor=south, font=\scriptsize\bfseries, align=center, text=cPlain!85!black, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:1,{pl['tot']:.1f})
    {{{pl['tot']:.0f}M ({dl_tot:+.1f}\%)\\[-1pt]\normalfont\tiny +{pl['lrn']:.1f}M learn}};
  \node[anchor=south, font=\scriptsize\bfseries, align=center, text=cStruct!85!black, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:2,{ps['tot']:.1f})
    {{{ps['tot']:.0f}M ({ds_tot:+.1f}\%)\\[-1pt]\normalfont\tiny +{ps['lrn']:.1f}M learn}};
  \node[anchor=south, font=\scriptsize\bfseries, align=center, text=cFull!85!black, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:3,{pf['tot']:.1f})
    {{{pf['tot']:.0f}M ({df_tot:+.1f}\%)\\[-1pt]\normalfont\tiny $-${p0['tot']-pf['tot']:.0f}M net}};
\end{{axis}}

% --- Panel (c): Per-Domain Out-of-Sample Solve Rate Across All 6 Domains ---
\begin{{axis}}[
  pubaxis,
  name=axC,
  at={{($(axA.south)-(0,3.1cm)$)}}, anchor=north,
  width=10.6cm, height=5.6cm,
  ybar=2pt,
  bar width=7.8pt,
  ymin=0, ymax=106,
  enlarge x limits=0.11,
  ylabel={{Domain sound solve rate (\%)}},
  xtick={{{dom_xtick}}},
  xticklabels={{{dom_xlabels}}},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=3,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=9.6cm, yshift=20pt}},
  title={{(c) Per-Domain Out-of-Sample Solve Rate\\Across All 6 Heterogeneous Domains}}
]
  \addplot[fill=cCold!85, draw=cCold!95!black, line width=0.45pt] coordinates {{{dom_p0}}};
  \addlegendentry{{Pass-0 Cold}}
  \addplot[fill=cPlain!85, draw=cPlain!95!black, line width=0.45pt] coordinates {{{dom_pl}}};
  \addlegendentry{{Warm: Plain Lib}}
  \addplot[fill=cStruct!85, draw=cStruct!95!black, line width=0.45pt] coordinates {{{dom_ps}}};
  \addlegendentry{{Warm: Learned Struct}}
\end{{axis}}

% --- Panel (d): Hygiene Diagnostic — Leaky Train=Test vs Leak-Free Disjoint Holdout ---
\begin{{axis}}[
  pubaxis,
  name=axD,
  at={{($(axB.south)-(0,3.1cm)$)}}, anchor=north,
  width=10.6cm, height=5.6cm,
  ybar=4pt,
  bar width=16pt,
  ymin=0, ymax=24.5,
  enlarge x limits=0.23,
  ylabel={{Pass-0 $\to$ Pass-1 $\Delta$ (\%)}},
  xtick={{0,1,2}},
  xticklabels={{
    {{Solve-Rate Lift\\[-1pt]($\Delta$ Sound \%)}},
    {{Net Total Expense\\[-1pt]Saving ($-\Delta$ Cells \%)}},
    {{Lost Pass-0 Solves\\[-1pt](Minton Loss \%)}}
  }},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=2,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=9.6cm, yshift=20pt}},
  title={{(d) Effect of Sealing Pass-0 $\to$ Pass-1+ Test Leakage\\(Same-Task Replay vs.\ Disjoint Holdout on \texttt{{pass1-full}})}}
]
  % Leaky same-corpus multipass (before fix): 222->266 (+19.8%), -20.0% cells, 0/222 lost (0.0%), 3159.5x mut.spd
  % Clean disjoint D_test (after fix): 193->212 (+9.8%), -6.9% net cells, 7/193 lost (3.6%), 0.84x mut.spd
  \addplot[fill=cLeak!80, draw=cLeak!95!black, line width=0.5pt]
    coordinates {{(0,19.8) (1,20.0) (2,0.0)}};
  \addlegendentry{{Unsealed ($\mathcal{{D}}_{{\text{{train}}}}=\mathcal{{D}}_{{\text{{test}}}}$, $3{{,}}159\times$ replay)}}
  \addplot[fill=cFull!85, draw=cFull!95!black, line width=0.5pt]
    coordinates {{(0,{lift_clean:.1f}) (1,{-df_tot:.1f}) (2,{loss_clean:.1f})}};
  \addlegendentry{{Sealed ($\mathcal{{D}}_{{\text{{train}}}}\cap\mathcal{{D}}_{{\text{{test}}}}=\varnothing$, \texttt{{:frozen}})}}

  \node[anchor=south, font=\scriptsize\bfseries, text=cLeak!85!black] at (axis cs:-0.15,19.8) {{+19.8\%}};
  \node[anchor=south, font=\scriptsize\bfseries, text=cFull!85!black] at (axis cs:0.15,{lift_clean:.1f}) {{+{lift_clean:.1f}\%}};

  \node[anchor=south, font=\scriptsize\bfseries, text=cLeak!85!black] at (axis cs:0.85,20.0) {{$-$20.0\%}};
  \node[anchor=south, font=\scriptsize\bfseries, text=cFull!85!black] at (axis cs:1.15,{-df_tot:.1f}) {{$-${-df_tot:.1f}\%}};

  \node[anchor=south, font=\scriptsize\bfseries, text=cLeak!85!black, align=center] at (axis cs:1.80,0.15) {{0.0\%\\[-2pt]\normalfont\tiny(masked)}};
  \node[anchor=south, font=\scriptsize\bfseries, text=cFull!85!black, align=center] at (axis cs:2.20,{loss_clean:.1f}) {{{loss_clean:.1f}\%\\[-2pt]\normalfont\tiny({pf['l']}/{p0['sound']} lost)}};
\end{{axis}}

\end{{tikzpicture}}
\end{{document}}
"""


def build_fig2_noncircular_ablation(x7, x4):
    """Gate X7 + X4 Non-Circular Leave-Family-Out (Train ∩ Test = ∅) Solve Rate & Relative Expense."""
    x4n = x4["n"]
    x4_early_tot = x4["early"]["cells"]
    x4_tent_tot = x4["tentative"]["cells"] + x4["vocab_cells"]
    x4_wake_tot = x4["wake"]["cells"] + x4["vocab_cells"]
    x4_wake_dpct = 100.0 * (x4_wake_tot - x4_early_tot) / x4_early_tot

    suites = [
        ("x4",         rf"X4 Battery\\[-1pt]\tiny(\texttt{{lib51}}, $N={x4n}$)",       rf"X4 Battery\\[-1pt]\tiny(\texttt{{early}}={x4_early_tot/1e3:.2f}B)"),
        ("lifted",     rf"X7 Lifted\\[-1pt]\tiny(6f, $N={x7['lifted']['n']}$)",   rf"X7 Lifted\\[-1pt]\tiny(\texttt{{cold}}={x7['lifted']['cold-p4']['tot']:.0f}M)"),
        ("eclist",     rf"X7 DreamCoder\\[-1pt]\tiny(6f, $N={x7['eclist']['n']}$)", rf"X7 DreamCoder\\[-1pt]\tiny(\texttt{{cold}}={x7['eclist']['cold-p4']['tot']/1e3:.2f}B)"),
        ("lf250",      rf"X7 LF250\\[-1pt]\tiny(5f, $N={x7['lf250']['n']}$)",     rf"X7 LF250\\[-1pt]\tiny(\texttt{{cold}}={x7['lf250']['cold-p4']['tot']/1e3:.2f}B)"),
        ("1darc-xfer", rf"X7 1D-ARC\\[-1pt]\tiny(S1, $N={x7['1darc-xfer']['n']}$)", rf"X7 1D-ARC\\[-1pt]\tiny(\texttt{{cold}}={x7['1darc-xfer']['cold-p4']['tot']/1e3:.2f}B)"),
    ]

    # Solve rates (%): Cold/Plain, Placebo/Early, Warm Struct (Ex-Wake), Warm Struct + Wake
    sr_cold = [100.0 * x4["plain"]["snd"] / x4n]
    sr_plac = [100.0 * x4["early"]["snd"] / x4n]
    sr_full = [100.0 * x4["tentative"]["snd"] / x4n]
    sr_wake = [100.0 * x4["wake"]["snd"] / x4n]
    for k in ["lifted", "eclist", "lf250", "1darc-xfer"]:
        n = x7[k]["n"]
        sr_cold.append(100.0 * x7[k]["cold-p4"]["sound"] / n)
        sr_plac.append(100.0 * x7[k]["placebo"]["sound"] / n)
        sr_full.append(100.0 * x7[k]["full"]["sound"] / n)
        sr_wake.append(100.0 * x7[k]["wake"]["sound"] / n)

    # Normalized total expense (Cold / Early = 100%)
    ex_full = [100.0 * x4_tent_tot / x4_early_tot]
    ex_wake = [100.0 * x4_wake_tot / x4_early_tot]
    for k in ["lifted", "eclist", "lf250", "1darc-xfer"]:
        bt = x7[k]["cold-p4"]["tot"]
        ex_full.append(100.0 * x7[k]["full"]["tot"] / bt)
        ex_wake.append(100.0 * x7[k]["wake"]["tot"] / bt)

    def coords(vals):
        return " ".join(f"({i},{v:.1f})" for i, v in enumerate(vals))

    xlbl_a = ",".join(f"{{{s[1]}}}" for s in suites)
    xlbl_b = ",".join(f"{{{s[2]}}}" for s in suites)

    lifted_w = x7["lifted"]["wake"]
    lifted_c = x7["lifted"]["cold-p4"]
    ec_f = x7["eclist"]["full"]
    ec_c = x7["eclist"]["cold-p4"]
    lf_f = x7["lf250"]["full"]
    lf_c = x7["lf250"]["cold-p4"]
    arc_f = x7["1darc-xfer"]["full"]
    arc_w = x7["1darc-xfer"]["wake"]
    arc_best = arc_w if arc_w["sound"] > arc_f["sound"] else arc_f
    arc_best_col = "cFull" if arc_w["sound"] > arc_f["sound"] else "cStruct"
    arc_best_x = "4.18" if arc_w["sound"] > arc_f["sound"] else "4.08"
    arc_c = x7["1darc-xfer"]["cold-p4"]

    d_lifted_ex = ex_wake[1] - 100.0
    d_ec_ex = ex_full[2] - 100.0
    d_lf_ex = ex_full[3] - 100.0
    d_arc_ex = ex_full[4] - 100.0
    d_arc_b = (arc_c["tot"] - arc_f["tot"]) / 1e3

    return PREAMBLE + rf"""
\begin{{document}}
\begin{{tikzpicture}}

% --- Panel (a): Non-Circular LFO Solve Rate (%) Across Cold, Placebo, Unguided & Learned Structure ---
\begin{{axis}}[
  pubaxis,
  name=axA,
  width=10.8cm, height=5.8cm,
  ybar=1.8pt,
  bar width=6.8pt,
  ymin=0, ymax=106,
  enlarge x limits=0.14,
  ylabel={{Held-out sound solve rate (\%)}},
  xtick={{0,1,2,3,4}},
  xticklabels={{{xlbl_a}}},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=2,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=9.8cm, yshift=30pt}},
  title={{(a) Non-Circular Out-of-Sample Solve Rate\\(Leave-Family-Out \& Stage-1 Holdout: $\text{{Train}} \cap \text{{Test}} = \varnothing$)}}
]
  \addplot[fill=cCold!85, draw=cCold!95!black, line width=0.45pt] coordinates {{{coords(sr_cold)}}};
  \addlegendentry{{Cold / Plain Baseline}}
  \addplot[fill=cPlain!85, draw=cPlain!95!black, line width=0.45pt] coordinates {{{coords(sr_plac)}}};
  \addlegendentry{{Unguided / Placebo Control}}
  \addplot[fill=cStruct!85, draw=cStruct!95!black, line width=0.45pt] coordinates {{{coords(sr_full)}}};
  \addlegendentry{{Warm: Learned Struct (Ex-Wake)}}
  \addplot[fill=cFull!85, draw=cFull!95!black, line width=0.45pt] coordinates {{{coords(sr_wake)}}};
  \addlegendentry{{Warm: Learned Struct + \texttt{{wake}}}}

  \node[anchor=south, font=\tiny\bfseries, text=cFull!85!black] at (axis cs:0.20,{sr_wake[0]:.1f}) {{{x4['wake']['snd']} ({x4['wake']['snd']-x4['plain']['snd']:+d})}};
  \node[anchor=south, font=\tiny\bfseries, text=cFull!85!black, align=center] at (axis cs:1.20,{sr_wake[1]:.1f}) {{{lifted_w['sound']} ({lifted_w['sound']-lifted_c['sound']:+d},\\[-2pt]{lifted_w['imp']} imp)}};
  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black] at (axis cs:2.08,{sr_full[2]:.1f}) {{{ec_f['sound']} ({ec_f['sound']-ec_c['sound']:+d})}};
  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black] at (axis cs:3.08,{sr_full[3]:.1f}) {{{lf_f['sound']} ({lf_f['imp']-lf_c['imp']:+d} imp)}};
  \node[anchor=south, font=\tiny\bfseries, text={arc_best_col}!85!black, align=center] at (axis cs:{arc_best_x},{max(sr_full[4], sr_wake[4]):.1f}) {{{arc_best['sound']} ({arc_best['sound']-arc_c['sound']:+d},\\[-2pt]+{100.0*(arc_best['sound']-arc_c['sound'])/max(1,arc_c['sound']):.0f}\% lift)}};
\end{{axis}}

% --- Panel (b): Normalized Total Expense (Search + Billed Learn/Stage-1/Vocab, Cold = 100%) ---
\begin{{axis}}[
  pubaxis,
  name=axB,
  at={{($(axA.east)+(2.2cm,0)$)}}, anchor=west,
  width=10.8cm, height=5.8cm,
  ybar=2pt,
  bar width=8.5pt,
  ymin=0, ymax=130,
  enlarge x limits=0.14,
  ylabel={{Total expense vs.\ Cold / Early baseline (\%)}},
  xtick={{0,1,2,3,4}},
  xticklabels={{{xlbl_b}}},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=3,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=9.8cm, yshift=30pt}},
  title={{(b) Relative Total Expense ($\text{{Search}} + \text{{Learn/Stage-1/Vocab}}$)\\All Training, Boundary Synthesis \& Catalog Costs Billed}}
]
  \draw[dashed, cCold, line width=0.65pt] (axis cs:-1,100.0) -- (axis cs:6,100.0);

  \addplot[fill=cCold!85, draw=cCold!95!black, line width=0.45pt]
    coordinates {{(0,100.0) (1,100.0) (2,100.0) (3,100.0) (4,100.0)}};
  \addlegendentry{{Cold / Early (100\%)}}
  \addplot[fill=cStruct!85, draw=cStruct!95!black, line width=0.45pt]
    coordinates {{{coords(ex_full)}}};
  \addlegendentry{{Warm: Learned Struct}}
  \addplot[fill=cFull!85, draw=cFull!95!black, line width=0.45pt]
    coordinates {{{coords(ex_wake)}}};
  \addlegendentry{{Warm: Struct + \texttt{{wake}}}}

  \node[anchor=south, font=\tiny\bfseries, text=cFull!85!black, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:0.20,{ex_wake[0]:.1f}) {{{x4_wake_dpct:+.1f}\%}};
  \node[anchor=south, font=\tiny\bfseries, text=cFull!85!black, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:1.20,{ex_wake[1]:.1f}) {{{d_lifted_ex:+.1f}\%}};
  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:2.05,{ex_full[2]:.1f}) {{{d_ec_ex:+.1f}\%}};
  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:3.05,{ex_full[3]:.1f}) {{{d_lf_ex:+.1f}\%}};
  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black, align=center, fill=white, fill opacity=0.88, text opacity=1, inner sep=1pt] at (axis cs:4.16,{max(ex_full[4], ex_wake[4]):.1f}) {{{d_arc_ex:+.1f}\%\\[-2pt]\normalfont\tiny($-${d_arc_b:.2f}B c)}};
\end{{axis}}

\end{{tikzpicture}}
\end{{document}}
"""


def build_fig3_physics(ph):
    a = ph["arms"]
    order = [
        ("cold-nosym",        r"Cold\\[-1pt]No Sym",        "cCold"),
        ("cold-sym",          r"Cold\\[-1pt]+Sym",          "cStruct"),
        ("closed-loop-nosym", r"Closed-Lp\\[-1pt]No Sym",   "cPlain"),
        ("closed-loop-sym",   r"Closed-Lp\\[-1pt]+Sym",     "cFull"),
        ("lib-nosym",         r"Ref.\ Lib\\[-1pt]No Sym",   "cPlain"),
        ("lib-sym",           r"Ref.\ Lib\\[-1pt]+Sym",     "cFull"),
    ]
    base_tot = a["cold-nosym"]["srch"] + a["cold-nosym"]["extra"]

    xtick_a = ",".join(str(i) for i in range(len(order)))
    xlbl_a = ",".join(f"{{{lbl}}}" for _, lbl, _ in order)

    srch_coords = " ".join(f"({i},{a[k]['srch']:.1f})" for i, (k, _, _) in enumerate(order))
    ext_coords = " ".join(f"({i},{a[k]['extra']:.2f})" for i, (k, _, _) in enumerate(order))

    fams = ph["families"]
    f_xtick = ",".join(str(i) for i in range(len(fams)))
    f_xlbl = ",".join(f"{{{short}\\\\[-1pt]\\tiny($N={nt}$)}}" for _, short, nt, *_ in fams)
    c_cn  = " ".join(f"({i},{100.0*cn/nt:.1f})"  for i, (_, _, nt, cn, cs, cln, cls, ln, ls) in enumerate(fams))
    c_cs  = " ".join(f"({i},{100.0*cs/nt:.1f})"  for i, (_, _, nt, cn, cs, cln, cls, ln, ls) in enumerate(fams))
    c_cls = " ".join(f"({i},{100.0*cls/nt:.1f})" for i, (_, _, nt, cn, cs, cln, cls, ln, ls) in enumerate(fams))
    c_ls  = " ".join(f"({i},{100.0*ls/nt:.1f})"  for i, (_, _, nt, cn, cs, cln, cls, ln, ls) in enumerate(fams))

    bars_a = []
    notes_a = []
    notes_b = []
    for i, (k, _, col) in enumerate(order):
        snd = a[k]["sound"]
        pct = 100.0 * snd / 140.0
        tot = a[k]["srch"] + a[k]["extra"]
        spd = base_tot / max(1e-6, tot)
        bars_a.append(
            rf"\addplot[ybar, bar shift=0pt, fill={col}!85, draw={col}!95!black, line width=0.5pt] coordinates {{({i},{pct:.1f})}};"
        )
        notes_a.append(
            rf"\node[anchor=south, font=\scriptsize\bfseries, align=center] at (axis cs:{i},{pct:.1f}) {{{snd}/140\\[-1pt]\normalfont\tiny({pct:.0f}\%)}};"
        )
        if a[k]["extra"] > 0.05:
            sub_b = rf"\\[-1pt]\normalfont\tiny({spd:.2f}$\times$, +{a[k]['extra']:.0f}M)"
        else:
            sub_b = rf"\\[-1pt]\normalfont\tiny({spd:.2f}$\times$)"
        notes_b.append(
            rf"\node[anchor=south, font=\scriptsize\bfseries, align=center] at (axis cs:{i},{tot:.1f}) {{{tot:.0f}M{sub_b}}};"
        )

    return PREAMBLE + rf"""
\begin{{document}}
\begin{{tikzpicture}}

% --- Panel (a): 140-Task Physics Solve Rate Across Cold, Autonomous Stage-0 Closed-Loop, & Ref Lib ---
\begin{{axis}}[
  pubaxis,
  name=axA,
  width=10.8cm, height=5.5cm,
  ybar,
  bar width=16pt,
  ymin=0, ymax=102,
  enlarge x limits=0.12,
  ylabel={{Held-out sound solve rate (\%)}},
  xtick={{{xtick_a}}},
  xticklabels={{{xlbl_a}}},
  xticklabel style={{align=center, font=\scriptsize}},
  title style={{font=\small\bfseries, align=center, text width=9.8cm, yshift=20pt}},
  title={{(a) Discrete Physics Solve Rate (140 Held-Out Tasks)\\Stage-0 Promotions Sealed Against \texttt{{:held-out}} Verdict Peeking}}
]
  {" ".join(bars_a)}
  {" ".join(notes_a)}
\end{{axis}}

% --- Panel (b): Total Expense (Search + Stage-0 Synthesis + :instances Catalog) ---
\begin{{axis}}[
  pubaxis,
  name=axB,
  at={{($(axA.east)+(2.2cm,0)$)}}, anchor=west,
  width=10.8cm, height=5.5cm,
  ybar stacked,
  bar width=16pt,
  ymin=0, ymax=3050,
  enlarge x limits=0.12,
  ylabel={{Total expense (millions of cells)}},
  xtick={{{xtick_a}}},
  xticklabels={{{xlbl_a}}},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=2,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=9.8cm, yshift=20pt}},
  title={{(b) Physics Total Expense \& Speedup vs.\ Cold\\Task Search + Stage-0 Synthesis + \texttt{{:instances}} Catalog}}
]
  \addplot[fill=cStruct!78, draw=cStruct!95!black, line width=0.5pt] coordinates {{{srch_coords}}};
  \addlegendentry{{Task search cells}}
  \addplot[fill=cLearn!90, postaction={{pattern=north east lines, pattern color=black!45}}, draw=cPlain!95!black, line width=0.5pt]
    coordinates {{{ext_coords}}};
  \addlegendentry{{Stage-0 synthesis + \texttt{{:instances}} catalog}}
  {" ".join(notes_b)}
\end{{axis}}

% --- Panel (c): Per-Family Breakdown Across All 9 Physical Families ---
\begin{{axis}}[
  pubaxis,
  name=axC,
  at={{($(axA.south)!0.5!(axB.south)-(0,2.9cm)$)}}, anchor=north,
  width=23.0cm, height=5.2cm,
  ybar=1.8pt,
  bar width=6.2pt,
  ymin=0, ymax=110,
  enlarge x limits=0.07,
  ylabel={{Family sound solve rate (\%)}},
  xtick={{{f_xtick}}},
  xticklabels={{{f_xlbl}}},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=4,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=22.6cm, yshift=20pt}},
  title={{(c) Per-Family Sound Solve Rate Across All 9 Physical Families: Conservation Laws, Stage-0 Dual Charts/Quotients, and \texttt{{wht4}} Spectral Gap}}
]
  \addplot[fill=cCold!85, draw=cCold!95!black, line width=0.4pt] coordinates {{{c_cn}}};
  \addlegendentry{{Cold (No Sym)}}
  \addplot[fill=cStruct!70, draw=cStruct!90!black, line width=0.4pt] coordinates {{{c_cs}}};
  \addlegendentry{{Cold (+Sym Conservation)}}
  \addplot[fill=cPlain!85, draw=cPlain!95!black, line width=0.4pt] coordinates {{{c_cls}}};
  \addlegendentry{{Warm Closed-Loop Stage-0 (+Sym)}}
  \addplot[fill=cFull!85, draw=cFull!95!black, line width=0.4pt] coordinates {{{c_ls}}};
  \addlegendentry{{Ref.\ Physics-Lib (+Sym incl.\ \texttt{{wht4}})}}
\end{{axis}}

\end{{tikzpicture}}
\end{{document}}
"""


def build_fig4_readme_overview(mp, x7, pub, x4, sym):
    """Master v2 Kernel Benchmark Overview (Cold Public + X4 Depth + Symmetry + Expense)."""
    arc_warm_b = x7["1darc-xfer"]["full"]["tot"] / 1e3
    arc_cold_b = x7["1darc-xfer"]["cold-p4"]["tot"] / 1e3
    arc_dpct = 100.0 * (arc_warm_b - arc_cold_b) / arc_cold_b

    mp_cold_b = mp["arms"]["pass0-cold"]["tot"] / 1e3
    mp_warm_b = mp["arms"]["pass1-struct"]["tot"] / 1e3
    mp_dpct = 100.0 * (mp_warm_b - mp_cold_b) / mp_cold_b

    pub_order = ["lf250", "eclist", "sygus", "1darc"]
    pub_rec_tot_snd = sum(pub[k]["rec_snd"] for k in pub_order)
    pub_cur_tot_snd = sum(pub[k]["snd"] for k in pub_order)
    pub_rec_b = sum(pub[k]["rec_cells"] for k in pub_order) / 1e3
    pub_cur_b = sum(pub[k]["cells"] for k in pub_order) / 1e3
    pub_dpct = 100.0 * (pub_cur_b - pub_rec_b) / pub_rec_b

    pub_rec_coords = " ".join(f"({i},{100.0*pub[k]['rec_snd']/pub[k]['n']:.1f})" for i, k in enumerate(pub_order))
    pub_cur_coords = " ".join(f"({i},{100.0*pub[k]['snd']/pub[k]['n']:.1f})" for i, k in enumerate(pub_order))

    x4_e2, x4_e3, x4_e4 = x4["early"]["op2"], x4["early"]["op3"], x4["early"]["op4"]
    x4_t2, x4_t3, x4_t4 = x4["tentative"]["op2"], x4["tentative"]["op3"], x4["tentative"]["op4"]
    x4_w2, x4_w3, x4_w4 = x4["wake"]["op2"], x4["wake"]["op3"], x4["wake"]["op4"]
    x4_plain_b = x4["plain"]["cells"] / 1e3
    x4_wake_b = (x4["wake"]["cells"] + x4["vocab_cells"]) / 1e3
    x4_vs_early_pct = 100.0 * ((x4["wake"]["cells"] + x4["vocab_cells"]) - x4["early"]["cells"]) / x4["early"]["cells"]
    x4_vs_plain_pct = 100.0 * (x4_wake_b - x4_plain_b) / x4_plain_b

    sym_n = sym["n"]
    sym_dec3_pct = 100.0 * sym["dec3_snd"] / sym_n
    sym_off_pct = 100.0 * sym["off"]["snd"] / sym_n
    sym_best = sym["auto"] if sym["auto"]["snd"] >= sym["law"]["snd"] else sym["law"]
    sym_best_pct = 100.0 * sym_best["snd"] / sym_n
    sym_vs_off_pct = 100.0 * (sym_best["tot"] - sym["off"]["tot"]) / sym["off"]["tot"]
    sym_dec3_b = sym["dec3_tot"] / 1e3
    sym_best_b = sym_best["tot"] / 1e3
    sym_vs_dec3_pct = 100.0 * (sym_best_b - sym_dec3_b) / sym_dec3_b

    return PREAMBLE + rf"""
\begin{{document}}
\begin{{tikzpicture}}

% --- Panel (a): Public External Benchmarks (1,476 Tasks, Cold *library*='()): Dec-8 Record -> Current v2 ---
\begin{{axis}}[
  pubaxis,
  name=axA,
  width=10.8cm, height=5.5cm,
  ybar=3pt,
  bar width=12pt,
  ymin=0, ymax=94,
  enlarge x limits=0.19,
  ylabel={{Cold sound solve rate (\%)}},
  xtick={{0,1,2,3}},
  xticklabels={{
    {{LF250\\[-1pt]\tiny($N={pub['lf250']['n']}$)}},
    {{DreamCoder\\[-1pt]\tiny($N={pub['eclist']['n']}$)}},
    {{SyGuS Strings\\[-1pt]\tiny($N={pub['sygus']['n']}$)}},
    {{1D-ARC\\[-1pt]\tiny($N={pub['1darc']['n']}$)}}
  }},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=2,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=10.6cm, yshift=20pt}},
  title={{(a) External Public Suites Cold (\texttt{{make public}}, 1{{,}}476 Tasks)\\Dec-8 Record ({pub_rec_tot_snd} Sound) vs.\ Unified Store Cold ({pub_cur_tot_snd} Sound)}}
]
  \addplot[fill=cRecord!85, draw=cRecord!70!black, line width=0.45pt]
    coordinates {{{pub_rec_coords}}};
  \addlegendentry{{Dec-8 Record (Cold)}}
  \addplot[fill=cStruct!85, draw=cStruct!95!black, line width=0.45pt]
    coordinates {{{pub_cur_coords}}};
  \addlegendentry{{Unified Store Cold (\texttt{{*library* = '()}})}}

  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black] at (axis cs:0.15,{100.0*pub['lf250']['snd']/pub['lf250']['n']:.1f}) {{{pub['lf250']['snd']} ({pub['lf250']['snd']-pub['lf250']['rec_snd']:+d})}};
  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black] at (axis cs:1.15,{100.0*pub['eclist']['snd']/pub['eclist']['n']:.1f}) {{{pub['eclist']['snd']} ({pub['eclist']['snd']-pub['eclist']['rec_snd']:+d})}};
  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black] at (axis cs:2.15,{100.0*pub['sygus']['snd']/pub['sygus']['n']:.1f}) {{{pub['sygus']['snd']} ({pub['sygus']['snd']-pub['sygus']['rec_snd']:+d}, {pub['sygus']['imp']} imp)}};
  \node[anchor=south, font=\tiny\bfseries, text=cStruct!85!black] at (axis cs:3.15,{100.0*pub['1darc']['snd']/pub['1darc']['n']:.1f}) {{{pub['1darc']['snd']} ({pub['1darc']['snd']-pub['1darc']['rec_snd']:+d})}};
\end{{axis}}

% --- Panel (b): X4 Compositional Depth Collapse (339 Held-Out Tasks) & Symmetry Panel (227 Tasks) ---
\begin{{axis}}[
  pubaxis,
  name=axB,
  at={{($(axA.east)+(2.2cm,0)$)}}, anchor=west,
  width=10.8cm, height=5.5cm,
  ybar=2.2pt,
  bar width=8.5pt,
  ymin=50, ymax=106,
  enlarge x limits=0.18,
  ylabel={{Held-out sound solve rate (\%)}},
  xtick={{0,1,2,3}},
  xticklabels={{
    {{X4: 2-Op\\[-1pt]\tiny($N=130$)}},
    {{X4: 3-Op\\[-1pt]\tiny($N=122$)}},
    {{X4: 4-Op\\[-1pt]\tiny($N=87$)}},
    {{Symmetry Panel\\[-1pt]\tiny($N={sym_n}$)}}
  }},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=3,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=9.8cm, yshift=20pt}},
  title={{(b) Compositional Depth (\texttt{{wake}} on X4)\\\& Automatic Symmetry Reorientation}}
]
  \addplot[fill=cCold!85, draw=cCold!95!black, line width=0.45pt]
    coordinates {{(0,{100.0*x4_e2/130.0:.1f}) (1,{100.0*x4_e3/122.0:.1f}) (2,{100.0*x4_e4/87.0:.1f}) (3,{sym_dec3_pct:.1f})}};
  \addlegendentry{{Base / Dec-3 Off}}
  \addplot[fill=cPlain!85, draw=cPlain!95!black, line width=0.45pt]
    coordinates {{(0,{100.0*x4_t2/130.0:.1f}) (1,{100.0*x4_t3/122.0:.1f}) (2,{100.0*x4_t4/87.0:.1f}) (3,{sym_off_pct:.1f})}};
  \addlegendentry{{1-Step / Endomaps}}
  \addplot[fill=cFull!85, draw=cFull!95!black, line width=0.45pt]
    coordinates {{(0,{100.0*x4_w2/130.0:.1f}) (1,{100.0*x4_w3/122.0:.1f}) (2,{100.0*x4_w4/87.0:.1f}) (3,{sym_best_pct:.1f})}};
  \addlegendentry{{Multi-Step \texttt{{wake}} / Auto Sym}}

  \node[anchor=south, font=\tiny\bfseries, text=cFull!85!black] at (axis cs:0.20,{100.0*x4_w2/130.0:.1f}) {{{x4_w2}/130}};
  \node[anchor=south, font=\tiny\bfseries, text=cFull!85!black] at (axis cs:1.20,{100.0*x4_w3/122.0:.1f}) {{{x4_w3}/122}};
  \node[anchor=south, font=\tiny\bfseries, text=cFull!85!black, align=center] at (axis cs:2.20,{100.0*x4_w4/87.0:.1f}) {{{x4_w4}/87\\[-2pt]\normalfont\tiny({x4_vs_early_pct:+.1f}\% c)}};
  \node[anchor=south, font=\tiny\bfseries, text=cFull!85!black, align=center] at (axis cs:3.20,{sym_best_pct:.1f}) {{{sym_best['snd']}/{sym_n}\\[-2pt]\normalfont\tiny({sym_vs_off_pct:+.1f}\% c)}};
\end{{axis}}

% --- Panel (c): Suite-by-Suite Total Expense Comparison (Billions of Cells) ---
\begin{{axis}}[
  pubaxis,
  name=axC,
  at={{($(axA.south)!0.5!(axB.south)-(0,2.9cm)$)}}, anchor=north,
  width=23.0cm, height=5.0cm,
  ybar=4pt,
  bar width=15pt,
  ymin=0, ymax=31.0,
  enlarge x limits=0.14,
  ylabel={{Total expense (billions of cells)}},
  xtick={{0,1,2,3,4}},
  xticklabels={{
    {{{{4 Public Suites Cold\\[-1pt]\tiny(Record $\to$ Current, 1{{,}}476 tasks)}}}},
    {{{{1D-ARC Stage-1 Xfer\\[-1pt]\tiny(Cold $\to$ Warm LFO, 900 tasks)}}}},
    {{{{6-Domain Multipass\\[-1pt]\tiny(Cold $\to$ Warm Struct, {mp['n_test']} test)}}}},
    {{{{Symmetry Held-Out\\[-1pt]\tiny(Dec-3 Off $\to$ Auto, {sym_n} tasks)}}}},
    {{{{X4 Held-Out Battery\\[-1pt]\tiny(Plain $\to$ \texttt{{wake}}+Vocab, {x4['n']} tasks)}}}}
  }},
  xticklabel style={{align=center, font=\scriptsize}},
  legend columns=2,
  legend style={{at={{(0.5,1.03)}}, anchor=south}},
  title style={{font=\small\bfseries, align=center, text width=21.5cm, yshift=20pt}},
  title={{(c) Suite-by-Suite Total Compute Expense Reduction (Including All Vocabulary, Stage-0/1 \& Catalog Costs)}}
]
  \addplot[fill=cCold!85, draw=cCold!95!black, line width=0.5pt]
    coordinates {{(0,{pub_rec_b:.2f}) (1,{arc_cold_b:.2f}) (2,{mp_cold_b:.2f}) (3,{sym_dec3_b:.2f}) (4,{x4_plain_b:.2f})}};
  \addlegendentry{{Baseline / Cold Total Expense}}
  \addplot[fill=cFull!85, draw=cFull!95!black, line width=0.5pt]
    coordinates {{(0,{pub_cur_b:.2f}) (1,{arc_warm_b:.2f}) (2,{mp_warm_b:.2f}) (3,{sym_best_b:.2f}) (4,{x4_wake_b:.3f})}};
  \addlegendentry{{Current / Warm Learned-Structure Total Expense}}

  \node[anchor=south, font=\scriptsize\bfseries] at (axis cs:-0.14,{pub_rec_b:.2f}) {{{pub_rec_b:.2f}B}};
  \node[anchor=south, font=\scriptsize\bfseries, text=cFull!85!black, align=center] at (axis cs:0.15,{pub_cur_b:.2f}) {{{pub_cur_b:.2f}B\\[-2pt]\normalfont\tiny({pub_dpct:+.1f}\%)}};

  \node[anchor=south, font=\scriptsize\bfseries] at (axis cs:0.86,{arc_cold_b:.2f}) {{{arc_cold_b:.2f}B}};
  \node[anchor=south, font=\scriptsize\bfseries, text=cFull!85!black, align=center] at (axis cs:1.15,{arc_warm_b:.2f}) {{{arc_warm_b:.2f}B\\[-2pt]\normalfont\tiny({arc_dpct:+.1f}\%)}};

  \node[anchor=south, font=\scriptsize\bfseries] at (axis cs:1.86,{mp_cold_b:.2f}) {{{mp_cold_b:.2f}B}};
  \node[anchor=south, font=\scriptsize\bfseries, text=cFull!85!black, align=center] at (axis cs:2.15,{mp_warm_b:.2f}) {{{mp_warm_b:.2f}B\\[-2pt]\normalfont\tiny({mp_dpct:+.1f}\%)}};

  \node[anchor=south, font=\scriptsize\bfseries] at (axis cs:2.86,{sym_dec3_b:.2f}) {{{sym_dec3_b:.2f}B}};
  \node[anchor=south, font=\scriptsize\bfseries, text=cFull!85!black, align=center] at (axis cs:3.15,{sym_best_b:.2f}) {{{sym_best_b:.2f}B\\[-2pt]\normalfont\tiny({sym_vs_dec3_pct:+.1f}\%)}};

  \node[anchor=south, font=\scriptsize\bfseries] at (axis cs:3.86,{x4_plain_b:.2f}) {{{x4_plain_b:.2f}B}};
  \node[anchor=south, font=\scriptsize\bfseries, text=cFull!85!black, align=center] at (axis cs:4.15,{x4_wake_b:.3f}) {{{x4_wake_b:.2f}B\\[-2pt]\normalfont\tiny({x4_vs_plain_pct:+.1f}\%)}};
\end{{axis}}

\end{{tikzpicture}}
\end{{document}}
"""


def compile_figure(stem, tex_source):
    os.makedirs(HERE, exist_ok=True)
    tex_path = os.path.join(HERE, f"{stem}.tex")
    pdf_path = os.path.join(HERE, f"{stem}.pdf")
    svg_path = os.path.join(HERE, f"{stem}.svg")
    png_prefix = os.path.join(HERE, stem)
    png_path = os.path.join(HERE, f"{stem}.png")

    with open(tex_path, "w") as f:
        f.write(tex_source)

    with tempfile.TemporaryDirectory() as tmp:
        tmp_tex = os.path.join(tmp, f"{stem}.tex")
        shutil.copyfile(tex_path, tmp_tex)
        res = subprocess.run(
            ["pdflatex", "-interaction=nonstopmode", "-halt-on-error", f"{stem}.tex"],
            cwd=tmp,
            stdout=subprocess.PIPE,
            stderr=subprocess.STDOUT,
            text=True,
        )
        if res.returncode != 0:
            print(res.stdout[-3000:], file=sys.stderr)
            raise RuntimeError(f"pdflatex failed for {stem}.tex")
        shutil.copyfile(os.path.join(tmp, f"{stem}.pdf"), pdf_path)

    subprocess.run(["pdftocairo", "-svg", pdf_path, svg_path], check=True)
    subprocess.run(["pdftocairo", "-png", "-r", "300", "-singlefile", pdf_path, png_prefix], check=True)
    print(f"Generated {stem}: .pdf ({os.path.getsize(pdf_path)//1024} KB), "
          f".svg ({os.path.getsize(svg_path)//1024} KB), "
          f".png ({os.path.getsize(png_path)//1024} KB)")


def main():
    mp = parse_multipass()
    x7 = parse_x7()
    ph = parse_physics()
    pub = parse_public()
    x4 = parse_x4()
    sym = parse_symmetry()
    figures = [
        ("fig1_multipass_cold_vs_warm", build_fig1_multipass(mp)),
        ("fig2_noncircular_ablation_x7", build_fig2_noncircular_ablation(x7, x4)),
        ("fig3_physics_closed_loop", build_fig3_physics(ph)),
        ("fig4_kernel_overview_benchmarks", build_fig4_readme_overview(mp, x7, pub, x4, sym)),
    ]
    for stem, src in figures:
        compile_figure(stem, src)


if __name__ == "__main__":
    main()
