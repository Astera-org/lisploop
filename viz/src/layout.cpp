#include "layout.hpp"
#include <algorithm>
#include <cmath>
#include <cstdio>

namespace v2viz {

const char* presetName(ViewPreset p) {
    switch (p) {
        case ViewPreset::Spacetime:   return "1: Hyperdoctrine Spacetime";
        case ViewPreset::SpatialRing: return "2: Spatial x Ring x Lineage";
        case ViewPreset::Grid2D:      return "3: 2D Grid x Lineage Slab";
        case ViewPreset::PhaseSpace:  return "4: Phase / Conservation";
        case ViewPreset::BankFunnel:  return "5: Bank Lawvere Funnel + DAG";
        case ViewPreset::FiberLens:   return "6: Fiber & Dependency Lens";
        default:                      return "Spacetime";
    }
}

const char* axisDimName(AxisDim d) {
    switch (d) {
        case AxisDim::PresetAuto:     return "Preset";
        case AxisDim::SpatialV0:      return "Spatial v0";
        case AxisDim::SpatialV1:      return "Spatial v1";
        case AxisDim::RowIndex:       return "Row r";
        case AxisDim::RingTarget:     return "Ring Y";
        case AxisDim::RingLeaf0:      return "Ring x0";
        case AxisDim::RingLeaf1:      return "Ring x1";
        case AxisDim::ResidualDelta:  return "Residual dY";
        case AxisDim::AstSize:        return "AST Size";
        case AxisDim::LawvereBits:    return "Lawvere Bits";
        case AxisDim::LineageDepth:   return "Lineage Depth";
        case AxisDim::ComputeTimeLog: return "log(Cells)";
        default:                      return "Preset";
    }
}

const char* colorModeName(ColorMode c) {
    switch (c) {
        case ColorMode::Semantic:    return "Semantic";
        case ColorMode::Route:       return "Route";
        case ColorMode::RingOrArc:   return "Ring / ARC";
        case ColorMode::LawvereHeat: return "Lawvere Heat";
        case ColorMode::Lineage:     return "Lineage";
        default:                     return "Semantic";
    }
}

static uint64_t makeKey(uint8_t tag, int a, int b, bool ghost) {
    return (static_cast<uint64_t>(ghost ? 1 : 0) << 63) |
           (static_cast<uint64_t>(tag) << 52) |
           (static_cast<uint64_t>(static_cast<uint32_t>(a)) << 24) |
           static_cast<uint64_t>(static_cast<uint32_t>(b) & 0xFFFFFFu);
}

static float logLedgerZ(int64_t ledger) {
    return static_cast<float>(std::log10(1.0 + static_cast<double>(std::max<int64_t>(0, ledger)))) * 4.2f;
}

static Vec4 valueColor(double v, bool is_arc, float alpha = 1.0f) {
    return is_arc ? arcColor(static_cast<int>(std::llround(v)), alpha) : ringColor(v, alpha);
}

static Vec4 ghostTint(const Vec4& c, bool is_ghost) {
    if (!is_ghost) return c;
    return {0.52f * c.x + 0.30f, 0.36f * c.y + 0.16f, 0.65f * c.z + 0.32f, c.w * 0.34f};
}

static Vec3 multiStrandCtrl(const Vec3& p0, const Vec3& p1, int strand, int total, float lift = 1.1f) {
    Vec3 mid = (p0 + p1) * 0.5f;
    Vec3 d = p1 - p0;
    float len = std::max(length(d), 0.25f);
    Vec3 up{0.0f, 1.0f, 0.0f};
    Vec3 side = cross(d, up);
    if (length(side) < 1e-4f) side = Vec3{1.0f, 0.0f, 0.0f};
    side = normalize(side);
    float offset = (total <= 1) ? 0.0f : (static_cast<float>(strand) - 0.5f * (total - 1)) * 0.42f;
    float arch = std::min(len * 0.22f, 2.2f) * lift + std::abs(offset) * 0.45f;
    return mid + side * offset + Vec3{0.0f, arch, 0.0f};
}

void SceneBuilder::appendAstDag(const DagData& dag, const Vec3& origin, const std::string& title,
                                int entity_id, bool is_ghost, SceneGeometry& out) {
    if (dag.nodes.empty()) return;
    int n = static_cast<int>(dag.nodes.size());
    std::vector<int> depth(n, 0);
    std::vector<int> indeg(n, 0);
    for (const auto& e : dag.edges) {
        if (e.from >= 0 && e.from < n && e.to >= 0 && e.to < n) {
            indeg[e.to]++;
        }
    }
    // Simple BFS/relaxation from root (node 0) for hierarchical DAG depth.
    for (int iter = 0; iter < n; ++iter) {
        bool changed = false;
        for (const auto& e : dag.edges) {
            if (e.from >= 0 && e.from < n && e.to >= 0 && e.to < n) {
                if (depth[e.to] < depth[e.from] + 1) {
                    depth[e.to] = depth[e.from] + 1;
                    changed = true;
                }
            }
        }
        if (!changed) break;
    }
    int max_d = 0;
    for (int d : depth) max_d = std::max(max_d, d);
    std::vector<std::vector<int>> layers(max_d + 1);
    for (int i = 0; i < n; ++i) layers[depth[i]].push_back(i);

    std::vector<Vec3> pos(n);
    for (int d = 0; d <= max_d; ++d) {
        int m = static_cast<int>(layers[d].size());
        for (int k = 0; k < m; ++k) {
            int idx = layers[d][k];
            float x = (static_cast<float>(k) - 0.5f * (m - 1)) * 1.35f;
            float y = -static_cast<float>(d) * 1.15f;
            float z = (indeg[idx] > 1 ? 0.55f : 0.0f); // shared DAG subterms pop forward in Z!
            pos[idx] = origin + Vec3{x, y, z};
        }
    }

    ScenePlane pl;
    pl.center = origin + Vec3{0.0f, -0.5f * max_d * 1.15f, -0.25f};
    pl.half_u = Vec3{std::max(2.4f, 0.85f * n * 0.45f), 0.0f, 0.0f};
    pl.half_v = Vec3{0.0f, std::max(1.6f, 0.65f * (max_d + 1) * 1.15f), 0.0f};
    pl.fill_color = ghostTint({0.09f, 0.14f, 0.22f, 0.28f}, is_ghost);
    pl.border_color = ghostTint({0.25f, 0.88f, 0.68f, 0.55f}, is_ghost);
    pl.label = title;
    pl.is_ghost = is_ghost;
    out.planes.push_back(pl);

    for (int i = 0; i < n; ++i) {
        const auto& dn = dag.nodes[i];
        Vec4 col{0.38f, 0.78f, 0.98f, 1.0f};
        int glyph = 3;
        if (dn.kind == "var")        { col = {0.28f, 0.94f, 0.62f, 1.0f}; glyph = 0; }
        else if (dn.kind == "const") { col = {0.98f, 0.76f, 0.24f, 1.0f}; glyph = 1; }
        else if (dn.kind == "lam")   { col = {0.86f, 0.42f, 0.98f, 1.0f}; glyph = 2; }
        else if (dn.kind == "hole")  { col = {0.98f, 0.28f, 0.42f, 1.0f}; glyph = 2; }
        if (indeg[i] > 1) col = {1.0f, 0.88f, 0.30f, 1.0f}; // shared DAG node highlight

        SceneNode sn;
        sn.key = makeKey(9, entity_id, i, is_ghost);
        sn.pos = pos[i];
        sn.radius = (i == 0 ? 0.34f : (indeg[i] > 1 ? 0.30f : 0.24f));
        sn.color = ghostTint(col, is_ghost);
        sn.glyph = glyph;
        sn.kind = EntityKind::DagVertex;
        sn.entity_id = entity_id;
        sn.sub_idx = i;
        sn.label = dn.label + (indeg[i] > 1 ? " [shared]" : "");
        sn.show_label = true;
        sn.is_ghost = is_ghost;
        out.nodes.push_back(std::move(sn));
    }

    for (const auto& e : dag.edges) {
        if (e.from < 0 || e.from >= n || e.to < 0 || e.to >= n) continue;
        SceneEdge se;
        se.p0 = pos[e.from];
        se.p1 = pos[e.to];
        se.ctrl = multiStrandCtrl(se.p0, se.p1, e.arg_pos, 2, 0.35f);
        se.color0 = ghostTint({0.42f, 0.86f, 0.98f, 0.90f}, is_ghost);
        se.color1 = ghostTint({0.28f, 0.94f, 0.68f, 0.85f}, is_ghost);
        se.width = 2.0f;
        se.kind = EntityKind::DagVertex;
        se.entity_id = entity_id;
        se.is_ghost = is_ghost;
        out.edges.push_back(se);
    }
}

void SceneBuilder::buildSpacetime(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                                  bool is_ghost, SceneGeometry& out) {
    out.x_axis_label = "Route / Branch Manifold";
    out.y_axis_label = "Refinement Depth & Lawvere Height";
    out.z_axis_label = "Compute Time log10(1 + Cells)";

    // Assign each visible problem a deterministic (X, Y, Z) anchor.
    std::unordered_map<int, Vec3> prob_pos;
    std::unordered_map<int, Vec3> space_anchor;
    std::unordered_map<int, std::vector<Vec3>> space_row_pos;

    std::unordered_map<int, int> sibling_count;
    std::unordered_map<int, int> sibling_idx;
    for (const auto& p : trace.problems) {
        if (p.birth_t > cur_t) continue;
        int idx = sibling_count[p.parent_id]++;
        sibling_idx[p.id] = idx;
    }

    for (const auto& p : trace.problems) {
        if (p.birth_t > cur_t) continue;
        int sibs = std::max(1, sibling_count[p.parent_id]);
        int sidx = sibling_idx[p.id];
        float px = 0.0f;
        if (p.parent_id >= 0 && prob_pos.count(p.parent_id)) {
            px = prob_pos[p.parent_id].x;
        }
        float spread = std::max(3.6f, 11.5f / (1.0f + 0.55f * p.tree_depth));
        float x = px + (static_cast<float>(sidx) - 0.5f * (sibs - 1)) * spread;
        float y = -static_cast<float>(p.tree_depth) * 4.0f + (p.projected ? 1.1f : 0.0f);
        float z = logLedgerZ(p.birth_ledger) + (is_ghost ? 0.25f : 0.0f);
        Vec3 anchor{x, y, z};
        prob_pos[p.id] = anchor;
        if (p.space_id >= 0 && !space_anchor.count(p.space_id)) {
            space_anchor[p.space_id] = anchor;
        }
    }

    // Place standalone spaces (e.g., temporary spaces created by explode/subspace/law-bank).
    int extra_sp = 0;
    for (const auto& sp : trace.spaces) {
        if (sp.birth_t > cur_t) continue;
        if (space_anchor.count(sp.id)) continue;
        Vec3 base{0.0f, 0.0f, logLedgerZ(sp.birth_ledger)};
        if (sp.parent_space >= 0 && space_anchor.count(sp.parent_space)) {
            base = space_anchor[sp.parent_space] + Vec3{2.4f + (extra_sp % 3) * 1.4f, -1.6f, 1.2f};
        } else if (sp.problem_id >= 0 && prob_pos.count(sp.problem_id)) {
            base = prob_pos[sp.problem_id] + Vec3{2.6f, -1.2f, 1.0f};
        } else {
            base = Vec3{4.0f + (extra_sp % 4) * 2.2f, 2.2f, logLedgerZ(sp.birth_ledger)};
        }
        ++extra_sp;
        space_anchor[sp.id] = base;
    }

    // Draw Problem anchors, parent-child derivation edges, Space plates, Row nodes, and Bank clouds.
    for (const auto& p : trace.problems) {
        if (p.birth_t > cur_t) continue;
        Vec3 anchor = prob_pos[p.id];
        bool solved = (!p.solution.empty() && (p.close_t < 0 || p.close_t <= cur_t));
        bool closed_fail = (p.close_t >= 0 && p.close_t <= cur_t && p.solution.empty());
        bool is_sel = (!is_ghost && opts.selected_kind == EntityKind::Problem && opts.selected_entity_id == p.id);

        Vec4 pcol = solved ? Vec4{0.18f, 0.96f, 0.56f, 1.0f}
                  : (closed_fail ? Vec4{0.62f, 0.44f, 0.52f, 0.85f}
                                 : (p.projected ? Vec4{0.98f, 0.42f, 0.76f, 1.0f}
                                                : Vec4{0.34f, 0.78f, 1.00f, 1.0f}));

        // Space plate beneath this problem
        int vis_rows = std::min(p.n, 64);
        int cols_grid = std::max(1, static_cast<int>(std::ceil(std::sqrt(static_cast<float>(std::max(1, vis_rows))))));
        int rows_grid = (std::max(1, vis_rows) + cols_grid - 1) / cols_grid;
        float plate_w = std::max(1.8f, cols_grid * 0.48f + 0.6f);
        float plate_d = std::max(1.2f, rows_grid * 0.48f + 0.5f);

        ScenePlane pl;
        pl.center = anchor + Vec3{0.0f, -0.12f, 0.0f};
        pl.half_u = Vec3{plate_w * 0.5f, 0.0f, 0.0f};
        pl.half_v = Vec3{0.0f, 0.0f, plate_d * 0.5f};
        pl.fill_color = ghostTint({pcol.x * 0.18f, pcol.y * 0.22f, pcol.z * 0.28f, is_sel ? 0.46f : 0.24f}, is_ghost);
        pl.border_color = ghostTint({pcol.x, pcol.y, pcol.z, is_sel ? 0.98f : 0.60f}, is_ghost);
        pl.label = "P" + std::to_string(p.id) + " " + p.label + " (n=" + std::to_string(p.n) + ")";
        pl.space_id = p.space_id;
        pl.problem_id = p.id;
        pl.is_ghost = is_ghost;
        out.planes.push_back(pl);

        // Problem anchor cube at front-left corner of plate
        SceneNode pn;
        pn.key = makeKey(1, p.id, 0, is_ghost);
        pn.pos = anchor + Vec3{-plate_w * 0.5f - 0.35f, 0.15f, 0.0f};
        pn.radius = (p.parent_id < 0 ? 0.44f : 0.33f);
        pn.color = ghostTint(pcol, is_ghost);
        pn.glyph = 2; // cube
        pn.kind = EntityKind::Problem;
        pn.entity_id = p.id;
        pn.label = "P" + std::to_string(p.id) + ":" + p.label + (solved ? " [SOLVED]" : "");
        pn.selected = is_sel;
        pn.show_label = true;
        pn.is_ghost = is_ghost;
        out.nodes.push_back(pn);

        // Parent -> Child derivation edge
        if (p.parent_id >= 0 && prob_pos.count(p.parent_id)) {
            Vec3 par_a = prob_pos[p.parent_id];
            SceneEdge pe;
            pe.p0 = par_a + Vec3{0.0f, -0.15f, 0.0f};
            pe.p1 = anchor + Vec3{0.0f, 0.15f, 0.0f};
            pe.ctrl = multiStrandCtrl(pe.p0, pe.p1, 0, 1, 0.45f);
            pe.color0 = ghostTint({0.58f, 0.72f, 0.96f, 0.75f}, is_ghost);
            pe.color1 = ghostTint(pcol, is_ghost);
            pe.width = solved ? 2.6f : 1.7f;
            pe.kind = EntityKind::Problem;
            pe.entity_id = p.id;
            pe.label = p.construct;
            pe.is_ghost = is_ghost;
            out.edges.push_back(pe);
        }

        // Row nodes on Space plate
        std::vector<Vec3> rpos;
        rpos.reserve(vis_rows);
        for (int r = 0; r < vis_rows; ++r) {
            int gx = r % cols_grid;
            int gz = r / cols_grid;
            float rx = (static_cast<float>(gx) - 0.5f * (cols_grid - 1)) * 0.46f;
            float rz = (static_cast<float>(gz) - 0.5f * (rows_grid - 1)) * 0.46f;
            float ry = 0.0f;
            Vec4 rcol{0.52f, 0.76f, 0.96f, 0.95f};
            if (r < static_cast<int>(p.target.nums.size()) && p.target.has_num[r]) {
                ry = std::clamp(ringScale(p.target.nums[r]) * 0.18f, -0.55f, 0.85f);
                rcol = valueColor(p.target.nums[r], trace.is_categorical_arc, 0.95f);
            } else if (!p.leaves.empty() && r < static_cast<int>(p.leaves[0].col.nums.size()) &&
                       p.leaves[0].col.has_num[r]) {
                rcol = valueColor(p.leaves[0].col.nums[r], trace.is_categorical_arc, 0.88f);
            }
            Vec3 rp = anchor + Vec3{rx, ry, rz};
            rpos.push_back(rp);

            if (opts.show_rows) {
                SceneNode rn;
                rn.key = makeKey(2, p.space_id, r, is_ghost);
                rn.pos = rp;
                rn.radius = (vis_rows > 32 ? 0.10f : 0.14f);
                rn.color = ghostTint(rcol, is_ghost);
                rn.glyph = 0; // sphere
                rn.kind = EntityKind::SpaceRow;
                rn.entity_id = p.id;
                rn.sub_idx = r;
                rn.selected = (!is_ghost && opts.selected_kind == EntityKind::SpaceRow &&
                               opts.selected_entity_id == p.id && opts.selected_sub_idx == r);
                rn.is_ghost = is_ghost;
                out.nodes.push_back(std::move(rn));
            }
        }
        if (p.space_id >= 0 && !space_row_pos.count(p.space_id)) {
            space_row_pos[p.space_id] = std::move(rpos);
        }

        // Bank equivalence class cloud hovering above this Space plate
        if (opts.show_classes) {
            const BankSnapRec* snap = trace.latestBankSnapForProblem(p.id, cur_t);
            if (snap) {
                int nc = static_cast<int>(snap->classes.size());
                int show_c = std::min(nc, is_ghost ? 20 : 48);
                for (int i = 0; i < show_c; ++i) {
                    const auto& c = snap->classes[i];
                    float ang = (static_cast<float>(i) * 2.39996f); // golden angle spiral
                    float rad = 0.45f + 0.18f * std::sqrt(static_cast<float>(i + 1));
                    float h_y = 1.05f + static_cast<float>(c.size - 1.0) * 0.42f;
                    if (c.exact_hit) h_y = 0.85f;
                    Vec3 cp = anchor + Vec3{std::cos(ang) * rad, h_y, std::sin(ang) * rad};

                    float norm_d = (c.diffs >= 0 && p.n > 0)
                                       ? static_cast<float>(c.diffs) / static_cast<float>(p.n)
                                       : 0.5f;
                    Vec4 ccol = c.exact_hit ? Vec4{0.18f, 1.00f, 0.54f, 1.0f}
                                            : (c.asleep ? Vec4{0.42f, 0.46f, 0.62f, 0.45f}
                                                        : lawvereColor(norm_d, 0.90f));
                    SceneNode cn;
                    cn.key = makeKey(3, p.id, c.cls_id, is_ghost);
                    cn.pos = cp;
                    cn.radius = c.exact_hit ? 0.24f : (c.size <= 1.01 ? 0.17f : 0.12f);
                    cn.color = ghostTint(ccol, is_ghost);
                    cn.glyph = 1; // octahedron / diamond
                    cn.kind = EntityKind::BankClass;
                    cn.entity_id = p.id;
                    cn.sub_idx = c.cls_id;
                    cn.label = c.term;
                    cn.show_label = c.exact_hit;
                    cn.selected = (!is_ghost && opts.selected_kind == EntityKind::BankClass &&
                                   opts.selected_entity_id == p.id && opts.selected_sub_idx == c.cls_id);
                    cn.is_ghost = is_ghost;
                    out.nodes.push_back(std::move(cn));
                }
            }
        }
    }

    // Populate row positions for standalone spaces without a ProblemRec.
    for (const auto& sp : trace.spaces) {
        if (sp.birth_t > cur_t || space_row_pos.count(sp.id)) continue;
        Vec3 anchor = space_anchor[sp.id];
        int vis = std::min(sp.n, 40);
        std::vector<Vec3> rpos;
        rpos.reserve(vis);
        for (int r = 0; r < vis; ++r) {
            float rx = (static_cast<float>(r) - 0.5f * (vis - 1)) * 0.24f;
            rpos.push_back(anchor + Vec3{rx, 0.0f, 0.0f});
        }
        space_row_pos[sp.id] = std::move(rpos);
    }

    // Draw literal (:row S) Morphism edges (explode fans, subspace inclusions, quotient bundles, endomap arches)
    if (opts.show_morphisms) {
        for (const auto& m : trace.morphisms) {
            if (m.birth_t > cur_t) continue;
            auto it_s = space_row_pos.find(m.src_space);
            auto it_d = space_row_pos.find(m.dst_space);
            if (it_s == space_row_pos.end() || it_d == space_row_pos.end()) continue;
            const auto& sp_rows = it_s->second;
            const auto& dp_rows = it_d->second;
            if (sp_rows.empty() || dp_rows.empty()) continue;

            Vec4 mcol = ghostTint(morphismColor(m.mtype), is_ghost);
            // Count per-dst strand index so fibers > 1 fan out visually!
            std::unordered_map<int, int> dst_counts;
            std::unordered_map<int, int> dst_seen;
            int step = std::max(1, static_cast<int>(m.map.size()) / 48);
            for (size_t i = 0; i < m.map.size() && i < sp_rows.size(); i += step) {
                int dst = m.map[i];
                if (dst >= 0 && dst < static_cast<int>(dp_rows.size())) dst_counts[dst]++;
            }

            for (size_t i = 0; i < m.map.size() && i < sp_rows.size(); i += step) {
                int dst = m.map[i];
                if (dst < 0 || dst >= static_cast<int>(dp_rows.size())) continue;
                int tot = dst_counts[dst];
                int st = dst_seen[dst]++;
                SceneEdge se;
                se.p0 = sp_rows[i];
                se.p1 = dp_rows[dst];
                float lift = (m.mtype == "endomap") ? 2.1f : (m.mtype == "quotient" ? 1.25f : 0.65f);
                se.ctrl = multiStrandCtrl(se.p0, se.p1, st, tot, lift);
                se.color0 = mcol;
                se.color1 = {mcol.x, mcol.y, mcol.z, mcol.w * 0.65f};
                se.width = (m.mtype == "quotient" || m.mtype == "endomap") ? 2.1f : 1.3f;
                se.fiber_mult = tot;
                se.strand_idx = st;
                se.kind = EntityKind::Morphism;
                se.entity_id = m.id;
                se.label = m.label;
                se.is_ghost = is_ghost;
                out.edges.push_back(se);
            }
        }
    }

    // Draw Relational Fibers (multi-edges when |candidates| > 1) and Red Coboundary Conflict Anti-Edges!
    if (opts.show_fibers || opts.show_conflicts) {
        for (const auto& fb : trace.fibers) {
            if (fb.birth_t > cur_t) continue;
            auto it_r = space_row_pos.find(fb.space_id);
            if (it_r == space_row_pos.end() || it_r->second.empty()) continue;
            const auto& rpos = it_r->second;

            if (opts.show_fibers && !fb.candidates.empty()) {
                int cap = std::min<int>(static_cast<int>(fb.candidates.size()), static_cast<int>(rpos.size()));
                for (int r = 0; r < cap; ++r) {
                    const auto& cands = fb.candidates[r];
                    int k = static_cast<int>(cands.size());
                    if (k <= 1) continue; // highlight multi-valued fibers (|fiber| > 1)!
                    Vec3 base = rpos[r];
                    int show_k = std::min(k, 6);
                    for (int s = 0; s < show_k; ++s) {
                        float ang = 6.28318f * static_cast<float>(s) / static_cast<float>(show_k);
                        Vec3 tip = base + Vec3{std::cos(ang) * 0.45f, 0.75f + 0.12f * s, std::sin(ang) * 0.45f};
                        SceneEdge se;
                        se.p0 = base;
                        se.p1 = tip;
                        se.ctrl = multiStrandCtrl(base, tip, s, show_k, 0.7f);
                        se.color0 = ghostTint({0.28f, 0.94f, 0.92f, 0.85f}, is_ghost);
                        se.color1 = ghostTint({0.98f, 0.80f, 0.24f, 0.92f}, is_ghost);
                        se.width = 1.6f;
                        se.fiber_mult = k;
                        se.strand_idx = s;
                        se.kind = EntityKind::Fiber;
                        se.entity_id = fb.id;
                        se.label = fb.label + " |F|=" + std::to_string(k);
                        se.is_ghost = is_ghost;
                        out.edges.push_back(se);
                    }
                }
            }

            if (opts.show_conflicts && !fb.conflicts.empty()) {
                for (const auto& cf : fb.conflicts) {
                    if (cf.rows.size() < 2) continue;
                    int r0 = cf.rows[0], r1 = cf.rows[1];
                    if (r0 < 0 || r1 < 0 || r0 >= static_cast<int>(rpos.size()) || r1 >= static_cast<int>(rpos.size()))
                        continue;
                    SceneEdge ce;
                    ce.p0 = rpos[r0];
                    ce.p1 = rpos[r1];
                    ce.ctrl = multiStrandCtrl(ce.p0, ce.p1, 0, 1, 1.5f);
                    ce.color0 = ghostTint({1.0f, 0.18f, 0.24f, 0.96f}, is_ghost);
                    ce.color1 = ghostTint({1.0f, 0.44f, 0.20f, 0.96f}, is_ghost);
                    ce.width = 2.6f;
                    ce.style = 2; // pulsing conflict anti-edge!
                    ce.kind = EntityKind::Fiber;
                    ce.entity_id = fb.id;
                    ce.label = "coboundary conflict (" + std::to_string(r0) + " != " + std::to_string(r1) + ")";
                    ce.is_ghost = is_ghost;
                    out.edges.push_back(ce);
                }
            }
        }
    }

    // Draw Conservation Law MITM bridges, Hora Residual exposures & recursions, and Offer/Split events!
    int law_idx = 0;
    int hora_idx = 0;
    for (int idx = 0; idx < static_cast<int>(trace.op_events.size()); ++idx) {
        const auto& ev = trace.op_events[idx];
        if (ev.t > cur_t) break;
        Vec3 anchor{0.0f, 0.0f, logLedgerZ(ev.ledger)};
        if (ev.problem_id >= 0 && prob_pos.count(ev.problem_id)) anchor = prob_pos[ev.problem_id];
        else if (ev.space_id >= 0 && space_anchor.count(ev.space_id)) anchor = space_anchor[ev.space_id];

        if (opts.show_laws && ev.op == "law_collision") {
            if (!ev.accepted && (law_idx % 4 != 0)) { ++law_idx; continue; }
            float z = logLedgerZ(ev.ledger);
            float spread = 2.6f;
            float y = anchor.y + 1.8f + (law_idx % 7) * 0.34f;
            Vec3 left_p{anchor.x - spread, y, z};
            Vec3 right_p{anchor.x + spread, y, z};
            Vec4 lcol = ev.accepted ? Vec4{1.0f, 0.92f, 0.22f, 1.0f} : Vec4{0.82f, 0.66f, 0.24f, 0.45f};

            SceneEdge le;
            le.p0 = left_p;
            le.p1 = right_p;
            le.ctrl = Vec3{anchor.x, y + (ev.accepted ? 1.35f : 0.65f), z};
            le.color0 = ghostTint(lcol, is_ghost);
            le.color1 = ghostTint({0.28f, 0.96f, 0.72f, lcol.w}, is_ghost);
            le.width = ev.accepted ? 3.2f : 1.2f;
            le.kind = EntityKind::LawBridge;
            le.entity_id = idx;
            le.label = ev.lhs + " = " + ev.rhs;
            le.is_ghost = is_ghost;
            out.edges.push_back(le);

            if (ev.accepted) {
                SceneNode ln;
                ln.key = makeKey(5, idx, 0, is_ghost);
                ln.pos = Vec3{anchor.x, y + 0.72f, z};
                ln.radius = 0.30f;
                ln.color = ghostTint(lcol, is_ghost);
                ln.glyph = 3;
                ln.kind = EntityKind::OpEvent;
                ln.entity_id = idx;
                ln.label = "LAW: " + ev.lhs + " = " + ev.rhs;
                ln.show_label = true;
                ln.is_ghost = is_ghost;
                out.nodes.push_back(std::move(ln));
            }
            ++law_idx;
        } else if (opts.show_residuals && (ev.op == "hora_expose" || ev.op == "hora_recurse_start" || ev.op == "hora_recurse_end")) {
            float z = logLedgerZ(ev.ledger);
            Vec3 hp = anchor + Vec3{3.0f + hora_idx * 0.75f, 1.4f, z - anchor.z};
            Vec4 hcol = opEventColor(ev.op);

            SceneNode hn;
            hn.key = makeKey(6, idx, 0, is_ghost);
            hn.pos = hp;
            hn.radius = (ev.op == "hora_expose" ? 0.28f : 0.35f);
            hn.color = ghostTint(hcol, is_ghost);
            hn.glyph = 3;
            hn.kind = EntityKind::OpEvent;
            hn.entity_id = idx;
            hn.label = ev.op + ": " + (ev.term.empty() ? ev.m1 : ev.term);
            hn.show_label = true;
            hn.is_ghost = is_ghost;
            out.nodes.push_back(std::move(hn));

            SceneEdge he;
            he.p0 = anchor;
            he.p1 = hp;
            he.ctrl = multiStrandCtrl(anchor, hp, 0, 1, 0.9f);
            he.color0 = ghostTint({1.0f, 0.56f, 0.16f, 0.92f}, is_ghost);
            he.color1 = ghostTint(hcol, is_ghost);
            he.width = 2.4f;
            he.style = 3; // residual extrusion vector!
            he.kind = EntityKind::OpEvent;
            he.entity_id = idx;
            he.is_ghost = is_ghost;
            out.edges.push_back(he);

            // Extrude per-row residual arrows on disagreeing rows!
            auto it_r = space_row_pos.find(ev.space_id);
            if (ev.op == "hora_expose" && it_r != space_row_pos.end() && !ev.diff_mask.empty()) {
                int cap = std::min<int>(static_cast<int>(ev.diff_mask.size()), static_cast<int>(it_r->second.size()));
                for (int r = 0; r < cap; ++r) {
                    if (!ev.diff_mask[r]) continue;
                    Vec3 rp = it_r->second[r];
                    SceneEdge re;
                    re.p0 = rp;
                    re.p1 = rp + Vec3{0.0f, 1.05f, 0.0f};
                    re.ctrl = (re.p0 + re.p1) * 0.5f;
                    re.color0 = ghostTint({1.0f, 0.58f, 0.14f, 0.95f}, is_ghost);
                    re.color1 = ghostTint({1.0f, 0.24f, 0.34f, 0.95f}, is_ghost);
                    re.width = 2.3f;
                    re.style = 3;
                    re.kind = EntityKind::OpEvent;
                    re.entity_id = idx;
                    re.is_ghost = is_ghost;
                    out.edges.push_back(re);
                }
            }
            ++hora_idx;
        }
    }

    // Draw the hash-consed AST DAG of the selected Class OR winning solution!
    if (opts.show_ast_dag && !is_ghost) {
        const DagData* dag_to_show = nullptr;
        std::string dag_title;
        int dag_eid = 0;
        if (opts.selected_kind == EntityKind::BankClass && opts.selected_entity_id >= 0) {
            const BankSnapRec* snap = trace.latestBankSnapForProblem(opts.selected_entity_id, cur_t);
            if (snap) {
                for (const auto& c : snap->classes) {
                    if (c.cls_id == opts.selected_sub_idx && !c.dag.nodes.empty()) {
                        dag_to_show = &c.dag;
                        dag_title = "AST DAG: " + c.term;
                        dag_eid = c.cls_id + 1000;
                        break;
                    }
                }
            }
        }
        if (!dag_to_show && cur_t >= trace.outcome.t && !trace.outcome.program_dag.nodes.empty()) {
            dag_to_show = &trace.outcome.program_dag;
            dag_title = "Solution AST DAG: " + trace.outcome.program;
            dag_eid = 9999;
        } else if (!dag_to_show) {
            for (int i = static_cast<int>(trace.op_events.size()) - 1; i >= 0; --i) {
                const auto& ev = trace.op_events[i];
                if (ev.t <= cur_t && !ev.dag.nodes.empty()) {
                    dag_to_show = &ev.dag;
                    dag_title = "Held AST DAG: " + ev.term;
                    dag_eid = 5000 + i;
                    break;
                }
            }
        }
        if (dag_to_show) {
            float max_x = 4.0f;
            for (const auto& n : out.nodes) if (!n.is_ghost) max_x = std::max(max_x, n.pos.x);
            Vec3 dag_origin{max_x + 4.8f, 3.2f, logLedgerZ(trace.ledgerAtTime(cur_t))};
            appendAstDag(*dag_to_show, dag_origin, dag_title, dag_eid, is_ghost, out);
        }
    }
}

void SceneBuilder::buildSpatialRing(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                                    bool is_ghost, SceneGeometry& out) {
    out.x_axis_label = "Provided Spatial Position v0";
    out.y_axis_label = "Integer Ring Value (asinh)";
    out.z_axis_label = "Task Row & Hora Lineage Slab";

    if (trace.problems.empty()) return;
    const ProblemRec& root = trace.problems[0];
    bool is_arc = trace.is_categorical_arc;

    // Gather sequence rows if available; otherwise render scalar rows along X = row index.
    bool has_seq = (root.target_seq.rank == 1 && !root.target_seq.seq1d.empty());
    bool has_in_seq = (!root.leaves.empty() && root.leaves[0].seq_data.rank == 1 && !root.leaves[0].seq_data.seq1d.empty());

    // Find latest Hora exposure on root or exploded child for residual extrusion!
    const OpEventRec* latest_hora = nullptr;
    for (const auto& ev : trace.op_events) {
        if (ev.t <= cur_t && ev.op == "hora_expose") latest_hora = &ev;
    }

    if (has_seq) {
        int nrows = std::min<int>(static_cast<int>(root.target_seq.seq1d.size()), 12);
        for (int r = 0; r < nrows; ++r) {
            float z_base = static_cast<float>(r) * 2.8f + (is_ghost ? 0.35f : 0.0f);
            const auto& yseq = root.target_seq.seq1d[r];
            int ly = static_cast<int>(yseq.size());
            int lx = (has_in_seq && r < static_cast<int>(root.leaves[0].seq_data.seq1d.size()))
                         ? static_cast<int>(root.leaves[0].seq_data.seq1d[r].size()) : 0;
            int max_l = std::max(ly, lx);

            ScenePlane pl;
            pl.center = Vec3{0.5f * std::max(1, max_l - 1) * 0.9f, 0.0f, z_base};
            pl.half_u = Vec3{std::max(2.0f, max_l * 0.48f), 0.0f, 0.0f};
            pl.half_v = Vec3{0.0f, 0.0f, 0.95f};
            pl.fill_color = ghostTint({0.09f, 0.12f, 0.18f, 0.25f}, is_ghost);
            pl.border_color = ghostTint({0.30f, 0.52f, 0.74f, 0.45f}, is_ghost);
            pl.label = "Row " + std::to_string(r);
            pl.is_ghost = is_ghost;
            out.planes.push_back(pl);

            // Input sequence x0[i] (cool blue chain at z - 0.35)
            std::vector<Vec3> in_pts;
            if (lx > 0) {
                const auto& xseq = root.leaves[0].seq_data.seq1d[r];
                for (int i = 0; i < lx; ++i) {
                    Vec3 p{static_cast<float>(i) * 0.9f, ringScale(xseq[i]), z_base - 0.35f};
                    in_pts.push_back(p);
                    SceneNode sn;
                    sn.key = makeKey(11, r, i, is_ghost);
                    sn.pos = p;
                    sn.radius = 0.16f;
                    sn.color = ghostTint(is_arc ? arcColor(static_cast<int>(xseq[i]), 0.88f)
                                                : Vec4{0.34f, 0.72f, 0.98f, 0.92f}, is_ghost);
                    sn.glyph = 0;
                    sn.kind = EntityKind::SpaceRow;
                    sn.entity_id = root.id;
                    sn.sub_idx = r;
                    sn.is_ghost = is_ghost;
                    out.nodes.push_back(std::move(sn));
                    if (i > 0) {
                        SceneEdge e;
                        e.p0 = in_pts[i - 1]; e.p1 = p; e.ctrl = (e.p0 + e.p1) * 0.5f;
                        e.color0 = ghostTint({0.28f, 0.62f, 0.92f, 0.60f}, is_ghost);
                        e.color1 = e.color0; e.width = 1.5f; e.is_ghost = is_ghost;
                        out.edges.push_back(e);
                    }
                }
            }

            // Target sequence Y[i] (bright emerald chain at z + 0.35) + residual arrows from x0[i] -> Y[i]!
            std::vector<Vec3> y_pts;
            for (int i = 0; i < ly; ++i) {
                Vec3 p{static_cast<float>(i) * 0.9f, ringScale(yseq[i]), z_base + 0.35f};
                y_pts.push_back(p);
                SceneNode sn;
                sn.key = makeKey(12, r, i, is_ghost);
                sn.pos = p;
                sn.radius = 0.20f;
                sn.color = ghostTint(is_arc ? arcColor(static_cast<int>(yseq[i]), 1.0f)
                                            : Vec4{0.20f, 0.96f, 0.58f, 1.0f}, is_ghost);
                sn.glyph = 2;
                sn.kind = EntityKind::SpaceRow;
                sn.entity_id = root.id;
                sn.sub_idx = r;
                sn.is_ghost = is_ghost;
                out.nodes.push_back(std::move(sn));
                if (i > 0) {
                    SceneEdge e;
                    e.p0 = y_pts[i - 1]; e.p1 = p; e.ctrl = (e.p0 + e.p1) * 0.5f;
                    e.color0 = ghostTint({0.20f, 0.92f, 0.56f, 0.85f}, is_ghost);
                    e.color1 = e.color0; e.width = 2.0f; e.is_ghost = is_ghost;
                    out.edges.push_back(e);
                }
                if (opts.show_residuals && i < lx) {
                    double xv = root.leaves[0].seq_data.seq1d[r][i];
                    if (std::abs(xv - yseq[i]) > 1e-6) {
                        SceneEdge re;
                        re.p0 = in_pts[i];
                        re.p1 = p;
                        re.ctrl = (re.p0 + re.p1) * 0.5f + Vec3{0.0f, 0.35f, 0.0f};
                        re.color0 = ghostTint({1.0f, 0.62f, 0.16f, 0.90f}, is_ghost);
                        re.color1 = ghostTint({1.0f, 0.28f, 0.36f, 0.95f}, is_ghost);
                        re.width = 2.1f;
                        re.style = 3;
                        re.is_ghost = is_ghost;
                        out.edges.push_back(re);
                    }
                }
            }
        }
    } else {
        // Scalar rows: X = row r, Y = ring value of leaf 0 vs target, Z = compute lineage!
        int n = std::min(root.n, 64);
        for (int r = 0; r < n; ++r) {
            float x = (static_cast<float>(r) - 0.5f * (n - 1)) * 1.1f;
            float y_tgt = (r < static_cast<int>(root.target.nums.size()) && root.target.has_num[r])
                              ? ringScale(root.target.nums[r]) : 0.0f;
            SceneNode sn;
            sn.key = makeKey(13, root.id, r, is_ghost);
            sn.pos = Vec3{x, y_tgt, 0.0f};
            sn.radius = 0.24f;
            sn.color = ghostTint({0.20f, 0.96f, 0.58f, 1.0f}, is_ghost);
            sn.glyph = 2;
            sn.kind = EntityKind::SpaceRow;
            sn.entity_id = root.id;
            sn.sub_idx = r;
            sn.is_ghost = is_ghost;
            out.nodes.push_back(std::move(sn));

            if (!root.leaves.empty() && r < static_cast<int>(root.leaves[0].col.nums.size())) {
                float y_in = ringScale(root.leaves[0].col.nums[r]);
                SceneNode ln;
                ln.key = makeKey(14, root.id, r, is_ghost);
                ln.pos = Vec3{x, y_in, -1.2f};
                ln.radius = 0.18f;
                ln.color = ghostTint({0.34f, 0.72f, 0.98f, 0.92f}, is_ghost);
                ln.glyph = 0;
                ln.kind = EntityKind::SpaceRow;
                ln.entity_id = root.id;
                ln.sub_idx = r;
                ln.is_ghost = is_ghost;
                out.nodes.push_back(std::move(ln));

                SceneEdge e;
                e.p0 = Vec3{x, y_in, -1.2f}; e.p1 = Vec3{x, y_tgt, 0.0f};
                e.ctrl = (e.p0 + e.p1) * 0.5f;
                e.color0 = ghostTint({0.34f, 0.72f, 0.98f, 0.65f}, is_ghost);
                e.color1 = ghostTint({0.20f, 0.96f, 0.58f, 0.85f}, is_ghost);
                e.width = 1.6f; e.is_ghost = is_ghost;
                out.edges.push_back(e);
            }
        }
    }

    // Extrude exposed Hora near-miss & recursed child problems forward along +Z!
    float z_lineage = has_seq ? static_cast<float>(std::min<int>(static_cast<int>(root.target_seq.seq1d.size()), 12)) * 2.8f + 2.5f : 3.5f;
    if (latest_hora && opts.show_residuals) {
        int m = std::min<int>(static_cast<int>(latest_hora->col.nums.size()), 48);
        ScenePlane hp;
        hp.center = Vec3{0.5f * std::max(1, m - 1) * 0.55f, 0.0f, z_lineage};
        hp.half_u = Vec3{std::max(2.5f, m * 0.30f), 0.0f, 0.0f};
        hp.half_v = Vec3{0.0f, 0.0f, 1.1f};
        hp.fill_color = ghostTint({0.24f, 0.13f, 0.06f, 0.32f}, is_ghost);
        hp.border_color = ghostTint({1.0f, 0.58f, 0.16f, 0.80f}, is_ghost);
        hp.label = "Hora Exposed M1: " + latest_hora->term;
        hp.is_ghost = is_ghost;
        out.planes.push_back(hp);
        for (int i = 0; i < m; ++i) {
            float y = latest_hora->col.has_num[i] ? ringScale(latest_hora->col.nums[i]) : 0.0f;
            bool diff = (i < static_cast<int>(latest_hora->diff_mask.size()) && latest_hora->diff_mask[i] != 0);
            SceneNode sn;
            sn.key = makeKey(15, latest_hora->t, i, is_ghost);
            sn.pos = Vec3{static_cast<float>(i) * 0.55f, y, z_lineage};
            sn.radius = diff ? 0.22f : 0.13f;
            sn.color = ghostTint(diff ? Vec4{1.0f, 0.30f, 0.22f, 1.0f} : Vec4{0.98f, 0.72f, 0.24f, 0.72f}, is_ghost);
            sn.glyph = diff ? 1 : 0;
            sn.kind = EntityKind::OpEvent;
            sn.entity_id = 0;
            sn.is_ghost = is_ghost;
            out.nodes.push_back(std::move(sn));
        }
    }

    // Show descendant problems stepping cleanly along +Z lineage with parent->child links!
    int child_idx = 0;
    std::unordered_map<int, Vec3> lin_pos;
    lin_pos[root.id] = Vec3{0.0f, 0.0f, z_lineage - 1.5f};
    for (const auto& p : trace.problems) {
        if (p.id == root.id || p.birth_t > cur_t) continue;
        float z = z_lineage + 3.2f + static_cast<float>(child_idx) * 2.4f;
        float x = ((child_idx % 2 == 0) ? -1.0f : 1.0f) * (1.8f + 0.9f * p.depth);
        float y = 0.6f + static_cast<float>(p.tree_depth) * 0.95f;
        Vec3 cpos{x, y, z};
        lin_pos[p.id] = cpos;
        SceneNode pn;
        pn.key = makeKey(1, p.id, 0, is_ghost);
        pn.pos = cpos;
        pn.radius = 0.34f;
        pn.color = ghostTint(!p.solution.empty() ? Vec4{0.20f, 0.96f, 0.56f, 1.0f} : Vec4{0.42f, 0.78f, 0.98f, 1.0f}, is_ghost);
        pn.glyph = 2;
        pn.kind = EntityKind::Problem;
        pn.entity_id = p.id;
        pn.label = "P" + std::to_string(p.id) + ":" + p.label + " (n=" + std::to_string(p.n) + ")";
        pn.show_label = (child_idx < 8);
        pn.is_ghost = is_ghost;
        out.nodes.push_back(std::move(pn));

        if (lin_pos.count(p.parent_id)) {
            SceneEdge le;
            le.p0 = lin_pos[p.parent_id];
            le.p1 = cpos;
            le.ctrl = multiStrandCtrl(le.p0, le.p1, 0, 1, 0.45f);
            le.color0 = ghostTint({0.58f, 0.72f, 0.96f, 0.72f}, is_ghost);
            le.color1 = ghostTint(pn.color, is_ghost);
            le.width = 1.8f;
            le.is_ghost = is_ghost;
            out.edges.push_back(le);
        }
        ++child_idx;
    }
}

void SceneBuilder::buildGrid2D(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                               bool is_ghost, SceneGeometry& out) {
    out.x_axis_label = "Grid Column v1";
    out.y_axis_label = "Grid Row v0";
    out.z_axis_label = "Task Row / Lineage Slab";

    if (trace.problems.empty()) return;
    const ProblemRec& root = trace.problems[0];
    bool has_2d_y = (root.target_seq.rank == 2 && !root.target_seq.grid2d.empty());
    bool has_2d_x = (!root.leaves.empty() && root.leaves[0].seq_data.rank == 2 && !root.leaves[0].seq_data.grid2d.empty());

    if (!has_2d_y && !has_2d_x) {
        // Fallback to SpatialRing for 1D/scalar tasks while showing sequence tiles cleanly.
        buildSpatialRing(trace, cur_t, opts, is_ghost, out);
        return;
    }

    int nrows = std::min<int>(static_cast<int>(root.target_seq.grid2d.size()), 6);
    float tile = 0.62f;
    for (int r = 0; r < nrows; ++r) {
        float z = static_cast<float>(r) * 3.8f + (is_ghost ? 0.35f : 0.0f);
        // Input grid slab on the left (X < -1)
        if (has_2d_x && r < static_cast<int>(root.leaves[0].seq_data.grid2d.size())) {
            const auto& gx = root.leaves[0].seq_data.grid2d[r];
            int H = static_cast<int>(gx.size());
            int W = H > 0 ? static_cast<int>(gx[0].size()) : 0;
            float ox = -2.2f - W * tile;
            float oy = 0.5f * H * tile;

            ScenePlane pl;
            pl.center = Vec3{ox + 0.5f * W * tile - 0.5f * tile, oy - 0.5f * H * tile + 0.5f * tile, z - 0.18f};
            pl.half_u = Vec3{std::max(0.8f, 0.52f * W * tile), 0.0f, 0.0f};
            pl.half_v = Vec3{0.0f, std::max(0.8f, 0.52f * H * tile), 0.0f};
            pl.fill_color = ghostTint({0.07f, 0.10f, 0.16f, 0.40f}, is_ghost);
            pl.border_color = ghostTint({0.34f, 0.72f, 0.98f, 0.75f}, is_ghost);
            pl.label = "Row " + std::to_string(r) + " Input (" + std::to_string(H) + "x" + std::to_string(W) + ")";
            pl.is_ghost = is_ghost;
            out.planes.push_back(pl);

            for (int y = 0; y < H; ++y) {
                for (int x = 0; x < static_cast<int>(gx[y].size()); ++x) {
                    int v = static_cast<int>(std::llround(gx[y][x]));
                    SceneNode cn;
                    cn.key = makeKey(21, r * 1024 + y, x, is_ghost);
                    cn.pos = Vec3{ox + x * tile, oy - y * tile, z};
                    cn.radius = tile * 0.42f;
                    cn.color = ghostTint(arcColor(v, v == 0 ? 0.42f : 0.96f), is_ghost);
                    cn.glyph = 2;
                    cn.kind = EntityKind::GridCell;
                    cn.entity_id = root.id;
                    cn.sub_idx = r;
                    cn.is_ghost = is_ghost;
                    out.nodes.push_back(std::move(cn));
                }
            }
        }

        // Target grid slab on the right (X > +2)
        if (has_2d_y) {
            const auto& gy = root.target_seq.grid2d[r];
            int H = static_cast<int>(gy.size());
            int W = H > 0 ? static_cast<int>(gy[0].size()) : 0;
            float ox = 2.2f;
            float oy = 0.5f * H * tile;

            ScenePlane pl;
            pl.center = Vec3{ox + 0.5f * W * tile - 0.5f * tile, oy - 0.5f * H * tile + 0.5f * tile, z - 0.18f};
            pl.half_u = Vec3{std::max(0.8f, 0.52f * W * tile), 0.0f, 0.0f};
            pl.half_v = Vec3{0.0f, std::max(0.8f, 0.52f * H * tile), 0.0f};
            pl.fill_color = ghostTint({0.07f, 0.14f, 0.12f, 0.40f}, is_ghost);
            pl.border_color = ghostTint({0.20f, 0.96f, 0.58f, 0.78f}, is_ghost);
            pl.label = "Row " + std::to_string(r) + " Target (" + std::to_string(H) + "x" + std::to_string(W) + ")";
            pl.is_ghost = is_ghost;
            out.planes.push_back(pl);

            for (int y = 0; y < H; ++y) {
                for (int x = 0; x < static_cast<int>(gy[y].size()); ++x) {
                    int v = static_cast<int>(std::llround(gy[y][x]));
                    SceneNode cn;
                    cn.key = makeKey(22, r * 1024 + y, x, is_ghost);
                    cn.pos = Vec3{ox + x * tile, oy - y * tile, z};
                    cn.radius = tile * 0.42f;
                    cn.color = ghostTint(arcColor(v, v == 0 ? 0.42f : 0.98f), is_ghost);
                    cn.glyph = 2;
                    cn.kind = EntityKind::GridCell;
                    cn.entity_id = root.id;
                    cn.sub_idx = r;
                    cn.is_ghost = is_ghost;
                    out.nodes.push_back(std::move(cn));
                }
            }

            // Bridge edge between Input slab and Target slab
            SceneEdge br;
            br.p0 = Vec3{-1.6f, 0.0f, z};
            br.p1 = Vec3{1.6f, 0.0f, z};
            br.ctrl = Vec3{0.0f, 0.75f, z};
            br.color0 = ghostTint({0.34f, 0.72f, 0.98f, 0.78f}, is_ghost);
            br.color1 = ghostTint({0.20f, 0.96f, 0.58f, 0.85f}, is_ghost);
            br.width = 2.0f;
            br.is_ghost = is_ghost;
            out.edges.push_back(br);
        }
    }

    // Show AST DAG of winning 2D program floating above!
    if (opts.show_ast_dag && !is_ghost && cur_t >= trace.outcome.t && !trace.outcome.program_dag.nodes.empty()) {
        appendAstDag(trace.outcome.program_dag, Vec3{0.0f, 5.5f, 2.0f},
                     "2D Program AST DAG: " + trace.outcome.program, 9999, is_ghost, out);
    }
}

void SceneBuilder::buildPhaseSpace(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                                   bool is_ghost, SceneGeometry& out) {
    if (trace.problems.empty()) return;
    int pid = (opts.selected_problem_id >= 0 && trace.findProblem(opts.selected_problem_id))
                  ? opts.selected_problem_id : trace.problems[0].id;
    const ProblemRec* p = trace.findProblem(pid);
    if (!p) return;

    std::string lx = p->leaves.size() >= 1 ? p->leaves[0].name : "row r";
    std::string ly = p->leaves.size() >= 2 ? p->leaves[1].name : "row r";
    out.x_axis_label = "Phase X: " + lx;
    out.y_axis_label = "Wanted Target Y (asinh)";
    out.z_axis_label = "Phase Z: " + ly;

    // Find latest dep_test / quotient group assignment on this problem
    const DepTestRec* latest_dep = nullptr;
    for (const auto& dt : trace.dep_tests) {
        if (dt.t <= cur_t && dt.problem_id == p->id) latest_dep = &dt;
    }

    int n = std::min(p->n, 128);
    std::vector<Vec3> pts(n);
    for (int r = 0; r < n; ++r) {
        double vx = (p->leaves.size() >= 1 && r < static_cast<int>(p->leaves[0].col.nums.size()) && p->leaves[0].col.has_num[r])
                        ? p->leaves[0].col.nums[r] : static_cast<double>(r);
        double vy = (p->leaves.size() >= 2 && r < static_cast<int>(p->leaves[1].col.nums.size()) && p->leaves[1].col.has_num[r])
                        ? p->leaves[1].col.nums[r] : static_cast<double>(r) * 0.5;
        double vz = (r < static_cast<int>(p->target.nums.size()) && p->target.has_num[r])
                        ? p->target.nums[r] : 0.0;
        pts[r] = Vec3{ringScale(vx) * 2.2f, ringScale(vz) * 2.2f, ringScale(vy) * 2.2f + (is_ghost ? 0.25f : 0.0f)};

        Vec4 col = valueColor(vz, trace.is_categorical_arc, 0.96f);
        if (latest_dep && r < static_cast<int>(latest_dep->groups.size())) {
            col = arcColor((latest_dep->groups[r] % 9) + 1, 0.98f);
        }

        SceneNode sn;
        sn.key = makeKey(31, p->id, r, is_ghost);
        sn.pos = pts[r];
        sn.radius = 0.26f;
        sn.color = ghostTint(col, is_ghost);
        sn.glyph = 0;
        sn.kind = EntityKind::SpaceRow;
        sn.entity_id = p->id;
        sn.sub_idx = r;
        sn.label = "r=" + std::to_string(r) + " Y=" + (r < static_cast<int>(p->target.strs.size()) ? p->target.strs[r] : "?");
        sn.show_label = (n <= 14);
        sn.is_ghost = is_ghost;
        out.nodes.push_back(std::move(sn));

        // Vertical drop line onto the (X, Z) base plane to make height Y unmistakable
        SceneEdge drop;
        drop.p0 = Vec3{pts[r].x, -4.2f, pts[r].z};
        drop.p1 = pts[r];
        drop.ctrl = (drop.p0 + drop.p1) * 0.5f;
        drop.color0 = ghostTint({0.25f, 0.34f, 0.48f, 0.35f}, is_ghost);
        drop.color1 = ghostTint({col.x, col.y, col.z, 0.55f}, is_ghost);
        drop.width = 1.1f;
        drop.is_ghost = is_ghost;
        out.edges.push_back(drop);
    }

    // Reference base manifold grid plane at Y = -4.2
    ScenePlane base;
    base.center = Vec3{0.0f, -4.2f, 0.0f};
    base.half_u = Vec3{7.5f, 0.0f, 0.0f};
    base.half_v = Vec3{0.0f, 0.0f, 7.5f};
    base.fill_color = ghostTint({0.07f, 0.10f, 0.16f, 0.25f}, is_ghost);
    base.border_color = ghostTint({0.32f, 0.54f, 0.80f, 0.50f}, is_ghost);
    base.label = "Base Coordinate Plane (" + lx + ", " + ly + ")";
    base.is_ghost = is_ghost;
    out.planes.push_back(base);

    // Connect quotient fiber partners when a chart dependency exists
    if (latest_dep) {
        std::unordered_map<int, int> first_in_g;
        for (int r = 0; r < n && r < static_cast<int>(latest_dep->groups.size()); ++r) {
            int g = latest_dep->groups[r];
            auto it = first_in_g.find(g);
            if (it == first_in_g.end()) first_in_g[g] = r;
            else {
                SceneEdge fe;
                fe.p0 = pts[it->second];
                fe.p1 = pts[r];
                fe.ctrl = multiStrandCtrl(fe.p0, fe.p1, 0, 1, 0.9f);
                fe.color0 = ghostTint({0.98f, 0.42f, 0.72f, 0.82f}, is_ghost);
                fe.color1 = fe.color0;
                fe.width = 2.0f;
                fe.is_ghost = is_ghost;
                out.edges.push_back(fe);
            }
        }
    }

    // Draw discovered conservation law ribbons hovering above phase space
    int lcnt = 0;
    for (int idx = 0; idx < static_cast<int>(trace.op_events.size()); ++idx) {
        const auto& ev = trace.op_events[idx];
        if (ev.t > cur_t || ev.op != "law_collision") continue;
        if (!ev.accepted && lcnt > 12) continue;
        float ang = static_cast<float>(lcnt) * 0.48f;
        float rad = ev.accepted ? 5.2f : 6.4f;
        float hy = 4.6f + (lcnt % 5) * 0.55f;
        Vec3 lp{std::cos(ang) * rad, hy, std::sin(ang) * rad};
        SceneNode ln;
        ln.key = makeKey(32, idx, 0, is_ghost);
        ln.pos = lp;
        ln.radius = ev.accepted ? 0.36f : 0.16f;
        ln.color = ghostTint(ev.accepted ? Vec4{1.0f, 0.92f, 0.22f, 1.0f} : Vec4{0.82f, 0.68f, 0.28f, 0.52f}, is_ghost);
        ln.glyph = 3;
        ln.kind = EntityKind::OpEvent;
        ln.entity_id = idx;
        ln.label = ev.lhs + " = " + ev.rhs;
        ln.show_label = ev.accepted;
        ln.is_ghost = is_ghost;
        out.nodes.push_back(std::move(ln));
        if (ev.accepted && !pts.empty()) {
            for (int r = 0; r < std::min(n, 8); ++r) {
                SceneEdge e;
                e.p0 = lp; e.p1 = pts[r]; e.ctrl = multiStrandCtrl(lp, pts[r], r, 8, 0.5f);
                e.color0 = ghostTint({1.0f, 0.90f, 0.22f, 0.78f}, is_ghost);
                e.color1 = ghostTint({0.20f, 0.96f, 0.58f, 0.55f}, is_ghost);
                e.width = 1.8f; e.is_ghost = is_ghost;
                out.edges.push_back(e);
            }
        }
        ++lcnt;
    }
}

void SceneBuilder::buildBankFunnel(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                                   bool is_ghost, SceneGeometry& out) {
    out.x_axis_label = "Type / Orbit Sector";
    out.y_axis_label = "Lawvere Distance to Target (0 = Exact)";
    out.z_axis_label = "AST Node Size";

    if (trace.problems.empty()) return;
    int pid = (opts.selected_problem_id >= 0 && trace.findProblem(opts.selected_problem_id))
                  ? opts.selected_problem_id : trace.problems[0].id;
    const ProblemRec* p = trace.findProblem(pid);
    if (!p) return;
    const BankSnapRec* snap = trace.latestBankSnapForProblem(p->id, cur_t);

    // Target beacon at the bottom center of the Lawvere funnel (Y = 0)
    SceneNode tgt;
    tgt.key = makeKey(40, p->id, 0, is_ghost);
    tgt.pos = Vec3{0.0f, 0.0f, 0.0f};
    tgt.radius = 0.45f;
    tgt.color = ghostTint({0.18f, 1.00f, 0.56f, 1.0f}, is_ghost);
    tgt.glyph = 3;
    tgt.kind = EntityKind::Problem;
    tgt.entity_id = p->id;
    tgt.label = "TARGET P" + std::to_string(p->id) + " (" + p->type + ")";
    tgt.show_label = true;
    tgt.is_ghost = is_ghost;
    out.nodes.push_back(std::move(tgt));

    ScenePlane floor;
    floor.center = Vec3{0.0f, -0.35f, 3.0f};
    floor.half_u = Vec3{7.0f, 0.0f, 0.0f};
    floor.half_v = Vec3{0.0f, 0.0f, 5.5f};
    floor.fill_color = ghostTint({0.07f, 0.14f, 0.13f, 0.28f}, is_ghost);
    floor.border_color = ghostTint({0.20f, 0.94f, 0.58f, 0.55f}, is_ghost);
    floor.label = "Exact Target Basin (d = 0)";
    floor.is_ghost = is_ghost;
    out.planes.push_back(floor);

    const DagData* best_dag = nullptr;
    std::string best_dag_lbl;
    int best_dag_id = 0;

    if (snap) {
        double max_bits = 16.0;
        for (const auto& c : snap->classes) {
            if (c.hora_bits > max_bits) max_bits = c.hora_bits;
        }
        int nc = static_cast<int>(snap->classes.size());
        for (int i = 0; i < nc; ++i) {
            const auto& c = snap->classes[i];
            float sector = 0.0f;
            if (c.type.find("bool") != std::string::npos) sector = -3.8f;
            else if (c.type.find("seq") != std::string::npos) sector = 3.8f;
            else if (c.cat) sector = 1.9f;
            float jitter = ((i % 9) - 4.0f) * 0.48f;
            float x = sector + jitter;

            float norm_d = 0.55f;
            if (c.exact_hit) norm_d = 0.0f;
            else if (c.hora_bits >= 0.0) norm_d = static_cast<float>(c.hora_bits / max_bits);
            else if (c.diffs >= 0 && p->n > 0) norm_d = static_cast<float>(c.diffs) / static_cast<float>(p->n);

            float y = c.exact_hit ? 0.35f : (0.9f + norm_d * 6.8f);
            float z = static_cast<float>(c.size) * 1.45f + (is_ghost ? 0.3f : 0.0f);
            Vec3 cp{x, y, z};

            bool sel = (!is_ghost && opts.selected_kind == EntityKind::BankClass &&
                        opts.selected_entity_id == p->id && opts.selected_sub_idx == c.cls_id);
            if (sel && !c.dag.nodes.empty()) {
                best_dag = &c.dag; best_dag_lbl = "Selected Class DAG: " + c.term; best_dag_id = c.cls_id;
            } else if (!best_dag && c.exact_hit && !c.dag.nodes.empty()) {
                best_dag = &c.dag; best_dag_lbl = "Exact Class DAG: " + c.term; best_dag_id = c.cls_id;
            }

            SceneNode cn;
            cn.key = makeKey(3, p->id, c.cls_id, is_ghost);
            cn.pos = cp;
            cn.radius = c.exact_hit ? 0.34f : (sel ? 0.28f : (c.size <= 1.01 ? 0.22f : 0.16f));
            cn.color = ghostTint(c.asleep ? Vec4{0.42f, 0.48f, 0.64f, 0.42f} : lawvereColor(norm_d, 0.94f), is_ghost);
            cn.glyph = 1;
            cn.kind = EntityKind::BankClass;
            cn.entity_id = p->id;
            cn.sub_idx = c.cls_id;
            cn.label = c.term;
            cn.selected = sel;
            cn.show_label = (c.exact_hit || sel || c.size <= 1.01 || norm_d < 0.22f);
            cn.is_ghost = is_ghost;
            out.nodes.push_back(std::move(cn));

            // Funnel gradient edge toward target for sharp near-misses & exact hits!
            if (c.exact_hit || norm_d < 0.30f) {
                SceneEdge fe;
                fe.p0 = cp; fe.p1 = Vec3{0.0f, 0.0f, 0.0f};
                fe.ctrl = multiStrandCtrl(cp, fe.p1, 0, 1, 0.4f);
                fe.color0 = ghostTint(lawvereColor(norm_d, 0.85f), is_ghost);
                fe.color1 = ghostTint({0.18f, 1.00f, 0.56f, 0.92f}, is_ghost);
                fe.width = c.exact_hit ? 2.8f : 1.5f;
                fe.style = c.exact_hit ? 0 : 3;
                fe.is_ghost = is_ghost;
                out.edges.push_back(fe);
            }
        }
    }

    if (!best_dag && !trace.outcome.program_dag.nodes.empty()) {
        best_dag = &trace.outcome.program_dag;
        best_dag_lbl = "Program AST DAG: " + trace.outcome.program;
        best_dag_id = 9999;
    }
    if (best_dag && opts.show_ast_dag && !is_ghost) {
        appendAstDag(*best_dag, Vec3{9.2f, 5.2f, 2.5f}, best_dag_lbl, best_dag_id, is_ghost, out);
    }
}

void SceneBuilder::buildFiberLens(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                                  bool is_ghost, SceneGeometry& out) {
    out.x_axis_label = "Row / Position Index";
    out.y_axis_label = "Morphism / Fiber Layer";
    out.z_axis_label = "Source Space (-4) <-> Codomain / Fiber (+4)";

    // Arrange visible morphisms as stacked parallel opposing-plane corridors so multi-fibers are crystal clear!
    int layer = 0;
    for (const auto& m : trace.morphisms) {
        if (m.birth_t > cur_t || m.map.empty()) continue;
        if (layer >= 8) break;
        float y = static_cast<float>(layer) * 2.6f;
        int ns = std::min<int>(static_cast<int>(m.map.size()), 36);
        int nd = 1;
        for (int i = 0; i < ns; ++i) nd = std::max(nd, m.map[i] + 1);
        nd = std::min(nd, 36);

        ScenePlane ps, pd;
        ps.center = Vec3{0.0f, y, -3.8f};
        ps.half_u = Vec3{std::max(2.2f, ns * 0.24f), 0.0f, 0.0f};
        ps.half_v = Vec3{0.0f, 0.55f, 0.0f};
        ps.fill_color = ghostTint({0.09f, 0.13f, 0.22f, 0.30f}, is_ghost);
        ps.border_color = ghostTint(morphismColor(m.mtype), is_ghost);
        ps.label = m.label + " src (S" + std::to_string(m.src_space) + ")";
        ps.is_ghost = is_ghost;
        out.planes.push_back(ps);

        pd.center = Vec3{0.0f, y, 3.8f};
        pd.half_u = Vec3{std::max(2.2f, nd * 0.28f), 0.0f, 0.0f};
        pd.half_v = Vec3{0.0f, 0.55f, 0.0f};
        pd.fill_color = ghostTint({0.09f, 0.18f, 0.16f, 0.30f}, is_ghost);
        pd.border_color = ghostTint({0.28f, 0.94f, 0.68f, 0.72f}, is_ghost);
        pd.label = "dst (S" + std::to_string(m.dst_space) + ") max|F|=" + std::to_string(m.max_fiber);
        pd.is_ghost = is_ghost;
        out.planes.push_back(pd);

        std::vector<Vec3> sp(ns), dp(nd);
        for (int i = 0; i < ns; ++i) {
            sp[i] = Vec3{(static_cast<float>(i) - 0.5f * (ns - 1)) * 0.44f, y, -3.8f};
            SceneNode sn;
            sn.key = makeKey(51, m.id, i, is_ghost);
            sn.pos = sp[i]; sn.radius = 0.14f;
            sn.color = ghostTint({0.38f, 0.78f, 1.0f, 0.94f}, is_ghost);
            sn.glyph = 0; sn.kind = EntityKind::Morphism; sn.entity_id = m.id; sn.sub_idx = i;
            sn.is_ghost = is_ghost;
            out.nodes.push_back(std::move(sn));
        }
        for (int j = 0; j < nd; ++j) {
            dp[j] = Vec3{(static_cast<float>(j) - 0.5f * (nd - 1)) * 0.52f, y, 3.8f};
            SceneNode dn;
            dn.key = makeKey(52, m.id, j, is_ghost);
            dn.pos = dp[j]; dn.radius = 0.17f;
            dn.color = ghostTint({0.22f, 0.94f, 0.62f, 0.96f}, is_ghost);
            dn.glyph = 2; dn.kind = EntityKind::Morphism; dn.entity_id = m.id; dn.sub_idx = j;
            dn.is_ghost = is_ghost;
            out.nodes.push_back(std::move(dn));
        }

        std::unordered_map<int, int> dcnt, dseen;
        for (int i = 0; i < ns; ++i) if (m.map[i] >= 0 && m.map[i] < nd) dcnt[m.map[i]]++;
        Vec4 mc = ghostTint(morphismColor(m.mtype), is_ghost);
        for (int i = 0; i < ns; ++i) {
            int dst = m.map[i];
            if (dst < 0 || dst >= nd) continue;
            int tot = dcnt[dst], st = dseen[dst]++;
            SceneEdge e;
            e.p0 = sp[i]; e.p1 = dp[dst];
            e.ctrl = multiStrandCtrl(sp[i], dp[dst], st, tot, 0.55f);
            e.color0 = mc;
            e.color1 = (tot > 1) ? ghostTint({1.0f, 0.74f, 0.24f, 0.92f}, is_ghost) : mc;
            e.width = (tot > 1) ? 2.1f : 1.4f;
            e.fiber_mult = tot; e.strand_idx = st;
            e.kind = EntityKind::Morphism; e.entity_id = m.id;
            e.is_ghost = is_ghost;
            out.edges.push_back(e);
        }
        ++layer;
    }

    // Also render multi-valued Fibers on opposing planes right above the morphisms!
    for (const auto& fb : trace.fibers) {
        if (fb.birth_t > cur_t || fb.candidates.empty() || layer >= 12) continue;
        float y = static_cast<float>(layer) * 2.6f;
        int nr = std::min<int>(static_cast<int>(fb.candidates.size()), 28);
        int max_c = 1;
        for (int r = 0; r < nr; ++r) {
            for (double v : fb.candidates[r]) max_c = std::max(max_c, static_cast<int>(std::llround(v)) + 1);
        }
        max_c = std::clamp(max_c, 2, 24);

        ScenePlane fps, fpd;
        fps.center = Vec3{0.0f, y, -3.8f};
        fps.half_u = Vec3{std::max(2.0f, nr * 0.28f), 0.0f, 0.0f};
        fps.half_v = Vec3{0.0f, 0.50f, 0.0f};
        fps.fill_color = ghostTint({0.08f, 0.16f, 0.20f, 0.30f}, is_ghost);
        fps.border_color = ghostTint({0.28f, 0.92f, 0.94f, 0.72f}, is_ghost);
        fps.label = fb.label + " rows";
        fps.is_ghost = is_ghost;
        out.planes.push_back(fps);

        fpd.center = Vec3{0.0f, y, 3.8f};
        fpd.half_u = Vec3{std::max(2.0f, max_c * 0.30f), 0.0f, 0.0f};
        fpd.half_v = Vec3{0.0f, 0.50f, 0.0f};
        fpd.fill_color = ghostTint({0.18f, 0.14f, 0.07f, 0.30f}, is_ghost);
        fpd.border_color = ghostTint({1.0f, 0.76f, 0.22f, 0.75f}, is_ghost);
        fpd.label = "fiber candidates max|F|=" + std::to_string(fb.max_mult);
        fpd.is_ghost = is_ghost;
        out.planes.push_back(fpd);

        for (int cv = 0; cv < max_c; ++cv) {
            Vec3 p1{(static_cast<float>(cv) - 0.5f * (max_c - 1)) * 0.56f, y, 3.8f};
            SceneNode cn;
            cn.key = makeKey(54, fb.id, cv, is_ghost);
            cn.pos = p1; cn.radius = 0.15f;
            cn.color = ghostTint({1.0f, 0.78f, 0.26f, 0.95f}, is_ghost);
            cn.glyph = 1; cn.kind = EntityKind::Fiber; cn.entity_id = fb.id; cn.sub_idx = cv;
            cn.is_ghost = is_ghost;
            out.nodes.push_back(std::move(cn));
        }

        for (int r = 0; r < nr; ++r) {
            Vec3 p0{(static_cast<float>(r) - 0.5f * (nr - 1)) * 0.52f, y, -3.8f};
            SceneNode sn;
            sn.key = makeKey(53, fb.id, r, is_ghost);
            sn.pos = p0; sn.radius = 0.15f;
            sn.color = ghostTint(fb.empty ? Vec4{1.0f, 0.22f, 0.28f, 1.0f} : Vec4{0.34f, 0.92f, 0.96f, 0.96f}, is_ghost);
            sn.glyph = 0; sn.kind = EntityKind::Fiber; sn.entity_id = fb.id; sn.sub_idx = r;
            sn.is_ghost = is_ghost;
            out.nodes.push_back(std::move(sn));

            int k = static_cast<int>(fb.candidates[r].size());
            for (int s = 0; s < std::min(k, 8); ++s) {
                int cv = std::clamp(static_cast<int>(std::llround(fb.candidates[r][s])), 0, max_c - 1);
                Vec3 p1{(static_cast<float>(cv) - 0.5f * (max_c - 1)) * 0.56f, y, 3.8f};
                SceneEdge e;
                e.p0 = p0; e.p1 = p1;
                e.ctrl = multiStrandCtrl(p0, p1, s, std::min(k, 8), 0.75f);
                e.color0 = ghostTint({0.28f, 0.92f, 0.94f, 0.88f}, is_ghost);
                e.color1 = ghostTint(k == 1 ? Vec4{0.20f, 0.98f, 0.54f, 0.95f} : Vec4{1.0f, 0.76f, 0.22f, 0.92f}, is_ghost);
                e.width = (k == 1 ? 2.4f : 1.7f);
                e.fiber_mult = k; e.strand_idx = s;
                e.kind = EntityKind::Fiber; e.entity_id = fb.id;
                e.is_ghost = is_ghost;
                out.edges.push_back(e);
            }
        }
        ++layer;
    }
}

void SceneBuilder::applyCustomAxisOverrides(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                                            SceneGeometry& out) {
    bool cx = (opts.axis_x != AxisDim::PresetAuto);
    bool cy = (opts.axis_y != AxisDim::PresetAuto);
    bool cz = (opts.axis_z != AxisDim::PresetAuto);
    if (!cx && !cy && !cz && opts.color_mode == ColorMode::Semantic) return;

    if (cx) out.x_axis_label = axisDimName(opts.axis_x);
    if (cy) out.y_axis_label = axisDimName(opts.axis_y);
    if (cz) out.z_axis_label = axisDimName(opts.axis_z);

    auto evalAxis = [&](AxisDim dim, const SceneNode& n, float orig) -> float {
        const ProblemRec* pr = (n.entity_id >= 0) ? trace.findProblem(n.entity_id) : nullptr;
        switch (dim) {
            case AxisDim::PresetAuto:     return orig;
            case AxisDim::SpatialV0:      return static_cast<float>(std::max(0, n.sub_idx)) * 0.65f - 3.0f;
            case AxisDim::SpatialV1:      return static_cast<float>((std::max(0, n.sub_idx) / 4)) * 0.8f;
            case AxisDim::RowIndex:       return static_cast<float>(std::max(0, n.sub_idx)) * 0.7f - 3.0f;
            case AxisDim::RingTarget:
                if (pr && n.sub_idx >= 0 && n.sub_idx < static_cast<int>(pr->target.nums.size()) && pr->target.has_num[n.sub_idx])
                    return ringScale(pr->target.nums[n.sub_idx]) * 1.8f;
                return orig;
            case AxisDim::RingLeaf0:
                if (pr && !pr->leaves.empty() && n.sub_idx >= 0 && n.sub_idx < static_cast<int>(pr->leaves[0].col.nums.size()))
                    return ringScale(pr->leaves[0].col.nums[n.sub_idx]) * 1.8f;
                return orig;
            case AxisDim::RingLeaf1:
                if (pr && pr->leaves.size() >= 2 && n.sub_idx >= 0 && n.sub_idx < static_cast<int>(pr->leaves[1].col.nums.size()))
                    return ringScale(pr->leaves[1].col.nums[n.sub_idx]) * 1.8f;
                return orig;
            case AxisDim::ResidualDelta:
                if (pr && !pr->leaves.empty() && n.sub_idx >= 0 &&
                    n.sub_idx < static_cast<int>(pr->target.nums.size()) &&
                    n.sub_idx < static_cast<int>(pr->leaves[0].col.nums.size()))
                    return ringScale(pr->target.nums[n.sub_idx] - pr->leaves[0].col.nums[n.sub_idx]) * 1.8f;
                return orig;
            case AxisDim::AstSize:
                if (n.kind == EntityKind::BankClass && pr) {
                    if (const auto* s = trace.latestBankSnapForProblem(pr->id, cur_t)) {
                        for (const auto& c : s->classes) if (c.cls_id == n.sub_idx) return static_cast<float>(c.size) * 1.4f;
                    }
                }
                return orig;
            case AxisDim::LawvereBits:
                if (n.kind == EntityKind::BankClass && pr) {
                    if (const auto* s = trace.latestBankSnapForProblem(pr->id, cur_t)) {
                        for (const auto& c : s->classes) if (c.cls_id == n.sub_idx)
                            return c.exact_hit ? 0.0f : static_cast<float>(std::min(12.0, std::max(0.0, c.hora_bits) * 0.08));
                    }
                }
                return orig;
            case AxisDim::LineageDepth:
                return pr ? -static_cast<float>(pr->tree_depth) * 3.0f : orig;
            case AxisDim::ComputeTimeLog:
                return pr ? logLedgerZ(pr->birth_ledger) : orig;
            default: return orig;
        }
    };

    for (auto& n : out.nodes) {
        if (cx) n.pos.x = evalAxis(opts.axis_x, n, n.pos.x);
        if (cy) n.pos.y = evalAxis(opts.axis_y, n, n.pos.y);
        if (cz) n.pos.z = evalAxis(opts.axis_z, n, n.pos.z);

        if (opts.color_mode != ColorMode::Semantic && !n.is_ghost) {
            const ProblemRec* pr = (n.entity_id >= 0) ? trace.findProblem(n.entity_id) : nullptr;
            if (opts.color_mode == ColorMode::Lineage && pr) {
                n.color = arcColor((pr->tree_depth % 8) + 1, n.color.w);
            } else if (opts.color_mode == ColorMode::Route && pr) {
                n.color = routeColor(pr->winner.empty() ? pr->label : pr->winner);
            } else if (opts.color_mode == ColorMode::RingOrArc && pr && n.sub_idx >= 0 &&
                       n.sub_idx < static_cast<int>(pr->target.nums.size())) {
                n.color = valueColor(pr->target.nums[n.sub_idx], trace.is_categorical_arc, n.color.w);
            } else if (opts.color_mode == ColorMode::LawvereHeat && n.kind == EntityKind::BankClass && pr) {
                if (const auto* s = trace.latestBankSnapForProblem(pr->id, cur_t)) {
                    for (const auto& c : s->classes) if (c.cls_id == n.sub_idx) {
                        float nd = (c.diffs >= 0 && pr->n > 0) ? static_cast<float>(c.diffs) / pr->n : 0.5f;
                        n.color = lawvereColor(nd, n.color.w);
                        break;
                    }
                }
            }
        }
    }
}

void SceneBuilder::buildSingleTrace(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                                    bool is_ghost, SceneGeometry& out) {
    switch (opts.preset) {
        case ViewPreset::Spacetime:   buildSpacetime(trace, cur_t, opts, is_ghost, out); break;
        case ViewPreset::SpatialRing: buildSpatialRing(trace, cur_t, opts, is_ghost, out); break;
        case ViewPreset::Grid2D:      buildGrid2D(trace, cur_t, opts, is_ghost, out); break;
        case ViewPreset::PhaseSpace:  buildPhaseSpace(trace, cur_t, opts, is_ghost, out); break;
        case ViewPreset::BankFunnel:  buildBankFunnel(trace, cur_t, opts, is_ghost, out); break;
        case ViewPreset::FiberLens:   buildFiberLens(trace, cur_t, opts, is_ghost, out); break;
        default:                      buildSpacetime(trace, cur_t, opts, is_ghost, out); break;
    }
}

void SceneBuilder::applySmoothMorph(float dt, SceneGeometry& out) {
    float alpha = (dt <= 0.0f || dt >= 1.0f) ? 1.0f : (1.0f - std::exp(-dt * 11.0f));
    for (auto& n : out.nodes) {
        auto it = smooth_pos_.find(n.key);
        if (it == smooth_pos_.end() || alpha >= 0.999f) {
            smooth_pos_[n.key] = n.pos;
        } else {
            it->second = lerp(it->second, n.pos, alpha);
            n.pos = it->second;
        }
    }
}

void SceneBuilder::build(const TraceData& trace, const TraceData* ghost, int cur_t,
                         const LayoutOptions& opts, float dt, SceneGeometry& out) {
    out.nodes.clear();
    out.edges.clear();
    out.planes.clear();

    buildSingleTrace(trace, cur_t, opts, false, out);
    if (ghost && opts.show_ghost) {
        // Align ghost trace to the same compute-time ledger (or proportional time) for direct visual diff!
        int64_t cur_ledger = trace.ledgerAtTime(cur_t);
        int ghost_t = ghost->max_t;
        for (const auto& tk : ghost->ticks) {
            if (tk.ledger <= cur_ledger) ghost_t = tk.t;
            else break;
        }
        buildSingleTrace(*ghost, ghost_t, opts, true, out);
    }

    applyCustomAxisOverrides(trace, cur_t, opts, out);
    applySmoothMorph(dt, out);

    if (!out.nodes.empty()) {
        Vec3 lo = out.nodes[0].pos, hi = out.nodes[0].pos;
        for (const auto& n : out.nodes) {
            lo.x = std::min(lo.x, n.pos.x); lo.y = std::min(lo.y, n.pos.y); lo.z = std::min(lo.z, n.pos.z);
            hi.x = std::max(hi.x, n.pos.x); hi.y = std::max(hi.y, n.pos.y); hi.z = std::max(hi.z, n.pos.z);
        }
        out.bounds_min = lo;
        out.bounds_max = hi;
    }
}

} // namespace v2viz
