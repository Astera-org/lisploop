# `v2viz` — Native OpenGL 4.5 Topological–Geometric Observatory for `v2/`

`viz/` is a **100% isolated overlay** for watching, scrubbing, and inspecting the `v2/` topology–geometry kernel without modifying any file in `v2/` or adding any complexity points to `v2/*.lisp`.

- **Zero kernel interference:** `tap.lisp` loads `../v2/load.lisp` read-only and attaches defensive `sb-int:encapsulate` hooks (same pattern as `v2/gates/anatomy.lisp`). Passive observation binds `*work-limit-ledger*` to `nil` and never charges `*search*`'s ledger—verified cell-for-cell identical to uninstrumented `solve-task` runs.
- **Native OpenGL 4.5 + FreeType2 (zero GLEW/Quicklisp deps):** Uses a minimal direct `glcorearb` function loader (`src/gl_loader.{hpp,cpp}`) over `glfwGetProcAddress` (X11/Wayland desktop) and `eglGetProcAddress` (headless GPU screenshots).

---

## Quick Start

```bash
# 1. Build the native OpenGL 4.5 app (compiles in ~1.5s)
make -C viz

# 2. Record curated traces across lf250, eclist, sygus, 1darc, arc2d, and physics
make -C viz traces

# 3. Launch the interactive native OpenGL viewer on the local machine
#    (auto-detects Linux/Xorg DPI & 4K HiDPI panels automatically)
./viz/v2viz

# Override DPI explicitly (e.g. for a 17.3" 4K laptop display):
./viz/v2viz --dpi 228

# Or open a specific trace (with optional Ghost Diff comparison overlay):
./viz/v2viz viz/traces/physics_mom_sym.v2trace --ghost viz/traces/physics_mom_nosym.v2trace --preset 3
```

### Recording Any Individual Task

```bash
sbcl --noinform --script viz/record_traces.lisp \
  dataset=lf250 task=c001 budget=5000000 out=viz/traces/custom.v2trace

# Toggle kernel switches (e.g. for Ghost Diff pairs):
sbcl --noinform --script viz/record_traces.lisp \
  dataset=physics task=phys-mom-2body-u2 sym=nil laws=nil budget=6000000 \
  out=viz/traces/phys_nosym.v2trace
```

Supported datasets: `lf250`, `eclist`, `sygus`, `1darc`, `arc2d`, `physics`, `symmetry`.

### Live SBCL Server (Interactive Ghost Re-Runs)

```bash
# Terminal 1: start the isolated SBCL tap server on 127.0.0.1:7420
make -C viz server

# Terminal 2: launch v2viz connected to the live server
./viz/v2viz --live
```

Use the **LIVE SBCL** toggle buttons (`Sym`, `Laws`, `Endomap`, `Hora`) in the left Dimension Deck and click **Run Ghost Diff** to re-run the current task in a `fresh-kernel` and overlay its trajectory as a translucent ghost in the same 3D spacetime.

### Headless GPU Screenshots (EGL)

Works even over SSH without `DISPLAY`/`WAYLAND_DISPLAY`:

```bash
./viz/v2viz viz/traces/arc2d_transpose.v2trace --preset 2 --time 1.0 \
  --screenshot /tmp/arc2d.png

# 4K HiDPI screenshot:
./viz/v2viz viz/traces/lf250_c008.v2trace --preset 0 --dpi 228 \
  --width 3840 --height 2160 --screenshot /tmp/spacetime_4k.png
```

### HiDPI / 4K Display Scaling

`v2viz` scales FreeType font rasterization, HUD panels, 3D callout pills, default window dimensions, and screen-space extruded 3D quad line weights seamlessly across 96–384+ DPI (`src/dpi_probe.cpp`):

1. **`--dpi <N>`** (or `--dpi=<N>`): explicit command-line override.
2. **Linux desktop hints**: `QT_FONT_DPI`, `GDK_SCALE` / `GDK_DPI_SCALE`, `QT_SCALE_FACTOR`.
3. **Xorg resource database**: `Xft.dpi` from `XResourceManagerString` (plus explicit Xorg `-dpi` screen dimensions).
4. **GLFW monitor content scale**: Wayland fractional scaling / XSettings.
5. **XRandR / EDID physical panel dimensions**: auto-detects unconfigured bare-Xorg 4K laptop panels (`>= 135` physical PPI, e.g. 17.3" `3840x2160`).
6. **Live adjustment**: press **`-`** / **`+`** (`=`) or click **`-` / `+`** next to `DPI` in the left Dimension Deck to rescale fonts, UI, and line weights on the fly.

---

## Visual Ontology & Controls

### Literal Geometry Mapping (Static Light Mode)
- **Spheres (`o`)**: Row nodes ($r \in S$) in every `space` (`root`, `:positions`, `:groups`, `:determined`, `:hora-sub`, etc.), shaded with darkened Fresnel ink contours on paper white.
- **Diamonds (`<>`)**: Bank equivalence classes (`cls` in `Bank(S)`), colored by Lawvere quasi-metric distance (`hora-correction-bits` / `diffs` to target).
- **Cubes (`[]`)**: Problem anchors and 2D ARC grid cells (using the 10-color ARC palette for `1darc`/`arc2d`, with cool light-slate zero tiles).
- **Hexagonal Prisms (`O`)**: Conservation law bridges, Hora residual events, target basins, and hash-consed AST DAG operators (shared DAG subterms highlighted in burnished gold `[shared]`).
- **Multi-Strand Curves (`|fiber| > 1`)**: DPI-scaled anti-aliased quadratic Bezier ribbons for `explode` fiber bundles, `projected-problem` quotients, `index-fiber` / `order-fiber` multi-candidates, and vaulted `endomap` arches.
- **Dashed Crimson Edges**: Static coboundary gluing-obstruction conflicts (`fiber-conflicts`).
- **Amber-Crimson Directional Arrows**: Exposed Hora residuals ($M_1 \to Y$) extruded along lineage into recursed repair subspaces.

### Six Dimension Deck Presets (`1`–`6`)
1. **`[1] Hyperdoctrine Spacetime`**: Spaces × Refinement Depth × Compute Time (`log10(1 + cells)`), with Bank clouds, `(:row S)` morphisms, fibers, conservation laws, Hora extrusions, and hash-consed AST DAG.
2. **`[2] Spatial × Ring × Lineage`**: Provided spatial index `v0` × integer ring (`asinh`) × task row & Hora residual recursion lineage.
3. **`[3] 2D Grid × Lineage Slab`**: ARC-colored 3D input/target 2D grid slabs stacked along row/lineage Z alongside the synthesized AST DAG.
4. **`[4] Phase Space / Conservation`**: Integer ring phase space `(x0, Target Y, x1)` with quotient fiber links and golden conservation law bridges.
5. **`[5] Bank Lawvere Funnel + DAG`**: Selected problem's `Bank(S)` arranged by `(Type Sector, Lawvere Distance, AST Size)` above the exact target basin (`d = 0`), plus full 3D AST DAG.
6. **`[6] Fiber & Dependency Lens`**: Opposing parallel source/codomain planes exposing every `|fiber| > 1` multi-edge fan cleanly without occlusion.

Any axis (`X`, `Y`, `Z`, `Color`) can also be rebound independently in the left **Dimension Deck** with deterministic static positioning.

### Mouse & Keyboard Shortcuts
- **Left-drag**: Orbit camera · **Shift+Left-drag / Right-drag**: Pan · **Scroll wheel**: Zoom
- **Left-click node**: Inspect Problem / Row / Bank Class / AST DAG / Event in right panel
- **`Space`**: Play / Pause compute-time playback · **`Left` / `Right`**: Step `t - 1` / `t + 1`
- **`[` / `]`**: Jump to previous / next major structural event (or click any row in the Inspector event feed / drag the bottom scrubber)
- **`-` / `+` (`=`)**: Decrease / increase UI, font, and 3D line DPI scale live (±12 DPI)
- **`1`–`6`**: Switch Dimension Deck preset · **`F` / `R`**: Fit / Reset camera · **`H` / `I`**: Toggle Left Deck / Right Inspector · **`Q` / `Esc`**: Quit
