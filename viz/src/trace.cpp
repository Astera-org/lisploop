#include "trace.hpp"
#include <algorithm>
#include <fstream>

namespace v2viz {

static ColSummary parseColSummary(const Json* j) {
    ColSummary c;
    if (!j || !j->isObj()) return c;
    c.n = static_cast<int>(j->getInt("n", 0));
    if (const Json* nums = j->get("nums"); nums && nums->isArr()) {
        c.nums.reserve(nums->arr.size());
        c.has_num.reserve(nums->arr.size());
        for (const auto& el : nums->arr) {
            if (el.isNum()) { c.nums.push_back(el.num); c.has_num.push_back(true); }
            else { c.nums.push_back(0.0); c.has_num.push_back(false); }
        }
    }
    if (const Json* strs = j->get("strs"); strs && strs->isArr()) {
        c.strs.reserve(strs->arr.size());
        for (const auto& el : strs->arr) c.strs.push_back(el.isStr() ? el.str : "");
    }
    if (const Json* stats = j->get("statuses"); stats && stats->isArr()) {
        c.statuses.reserve(stats->arr.size());
        for (const auto& el : stats->arr) c.statuses.push_back(el.isStr() ? el.str : "ok");
    }
    return c;
}

static SeqPayload parseSeqPayload(const Json* j) {
    SeqPayload sp;
    if (!j || !j->isObj()) return sp;
    sp.rank = static_cast<int>(j->getInt("rank", 0));
    const Json* rows = j->get("rows");
    if (!rows || !rows->isArr()) return sp;
    if (sp.rank == 1) {
        for (const auto& r : rows->arr) {
            std::vector<double> v;
            if (r.isArr()) {
                for (const auto& e : r.arr) {
                    if (e.isNum()) v.push_back(e.num);
                    else if (e.isBool()) v.push_back(e.b ? 1.0 : 0.0);
                    else v.push_back(0.0);
                }
            }
            sp.seq1d.push_back(std::move(v));
        }
    } else if (sp.rank == 2) {
        for (const auto& r : rows->arr) {
            std::vector<std::vector<double>> g;
            if (r.isArr()) {
                for (const auto& row2 : r.arr) {
                    std::vector<double> line;
                    if (row2.isArr()) {
                        for (const auto& e : row2.arr) {
                            if (e.isNum()) line.push_back(e.num);
                            else if (e.isBool()) line.push_back(e.b ? 1.0 : 0.0);
                            else line.push_back(0.0);
                        }
                    }
                    g.push_back(std::move(line));
                }
            }
            sp.grid2d.push_back(std::move(g));
        }
    }
    return sp;
}

static DagData parseDag(const Json* j) {
    DagData d;
    if (!j || !j->isObj()) return d;
    if (const Json* ns = j->get("nodes"); ns && ns->isArr()) {
        for (const auto& n : ns->arr) {
            if (!n.isObj()) continue;
            DagNode dn;
            dn.id = static_cast<int>(n.getInt("id", 0));
            dn.tid = static_cast<int>(n.getInt("tid", 0));
            dn.kind = n.getStr("kind");
            dn.label = n.getStr("label");
            dn.type = n.getStr("type");
            d.nodes.push_back(std::move(dn));
        }
    }
    if (const Json* es = j->get("edges"); es && es->isArr()) {
        for (const auto& e : es->arr) {
            if (e.isArr() && e.arr.size() >= 2) {
                DagEdge de;
                de.from = static_cast<int>(e.arr[0].num);
                de.to = static_cast<int>(e.arr[1].num);
                de.arg_pos = e.arr.size() >= 3 ? static_cast<int>(e.arr[2].num) : 0;
                d.edges.push_back(de);
            }
        }
    }
    return d;
}

static std::vector<int> parseIntArr(const Json* j) {
    std::vector<int> out;
    if (!j || !j->isArr()) return out;
    out.reserve(j->arr.size());
    for (const auto& el : j->arr) {
        out.push_back(el.isNum() ? static_cast<int>(el.num) : -1);
    }
    return out;
}

static std::vector<std::pair<std::string, int64_t>> parseLedgerCats(const Json* j) {
    std::vector<std::pair<std::string, int64_t>> out;
    if (!j || !j->isObj()) return out;
    for (const auto& kv : j->obj) {
        if (kv.second.isNum()) out.emplace_back(kv.first, static_cast<int64_t>(kv.second.num));
    }
    std::sort(out.begin(), out.end(), [](const auto& a, const auto& b) { return a.second > b.second; });
    return out;
}

// High-contrast ink palettes tuned for Light Mode (dark/saturated pigments on paper white).
Vec4 routeColor(const std::string& route) {
    if (route.find("leaf") != std::string::npos)      return {0.12f, 0.44f, 0.82f, 1.0f};
    if (route.find("tabulate") != std::string::npos)  return {0.08f, 0.58f, 0.46f, 1.0f};
    if (route.find("scan") != std::string::npos)      return {0.12f, 0.64f, 0.26f, 1.0f};
    if (route.find("fold") != std::string::npos)      return {0.82f, 0.52f, 0.06f, 1.0f};
    if (route.find("aligned") != std::string::npos)   return {0.46f, 0.28f, 0.80f, 1.0f};
    if (route.find("select") != std::string::npos)    return {0.66f, 0.18f, 0.74f, 1.0f};
    if (route.find("index") != std::string::npos)     return {0.84f, 0.36f, 0.08f, 1.0f};
    if (route.find("project") != std::string::npos)   return {0.78f, 0.16f, 0.46f, 1.0f};
    if (route.find("law") != std::string::npos)       return {0.76f, 0.54f, 0.04f, 1.0f};
    if (route.find("hof") != std::string::npos)       return {0.06f, 0.58f, 0.68f, 1.0f};
    if (route.find("tuple") != std::string::npos)     return {0.34f, 0.60f, 0.16f, 1.0f};
    return {0.36f, 0.43f, 0.54f, 1.0f};
}

Vec4 morphismColor(const std::string& mtype) {
    if (mtype == "explode" || mtype == "home") return {0.08f, 0.48f, 0.78f, 0.84f};
    if (mtype == "subspace")                   return {0.10f, 0.62f, 0.36f, 0.86f};
    if (mtype == "quotient")                   return {0.78f, 0.16f, 0.50f, 0.90f};
    if (mtype == "endomap")                    return {0.62f, 0.14f, 0.76f, 0.90f};
    if (mtype == "space_map")                  return {0.78f, 0.50f, 0.06f, 0.88f};
    return {0.32f, 0.42f, 0.58f, 0.80f};
}

Vec4 opEventColor(const std::string& op) {
    if (op == "offer")              return {0.08f, 0.64f, 0.32f, 1.0f};
    if (op == "finalize")           return {0.05f, 0.58f, 0.26f, 1.0f};
    if (op == "law_collision")      return {0.78f, 0.52f, 0.04f, 1.0f};
    if (op == "hora_expose")        return {0.86f, 0.38f, 0.06f, 1.0f};
    if (op == "hora_recurse_start") return {0.82f, 0.14f, 0.30f, 1.0f};
    if (op == "hora_recurse_end")   return {0.68f, 0.14f, 0.62f, 1.0f};
    if (op == "inverse_hit")        return {0.08f, 0.50f, 0.78f, 1.0f};
    if (op == "split_hit" || op == "eq_mitm_split") return {0.54f, 0.18f, 0.78f, 1.0f};
    if (op == "dual_chart")         return {0.06f, 0.58f, 0.66f, 1.0f};
    if (op == "clique_join")        return {0.76f, 0.44f, 0.10f, 1.0f};
    if (op == "pullback_hit")       return {0.24f, 0.62f, 0.18f, 1.0f};
    if (op == "wake_raise")         return {0.28f, 0.36f, 0.74f, 1.0f};
    return {0.36f, 0.42f, 0.52f, 1.0f};
}

const BankSnapRec* TraceData::latestBankSnapForProblem(int pid, int cur_t) const {
    const ProblemRec* p = findProblem(pid);
    if (!p) return nullptr;
    const BankSnapRec* best = nullptr;
    for (int idx : p->bank_snap_indices) {
        if (bank_snaps[idx].t <= cur_t) best = &bank_snaps[idx];
        else break;
    }
    return best;
}

int64_t TraceData::ledgerAtTime(int cur_t) const {
    int64_t best = 0;
    for (const auto& tk : ticks) {
        if (tk.t <= cur_t) best = std::max(best, tk.ledger);
        else break;
    }
    return best;
}

std::string TraceData::currentRouteAtTime(int cur_t) const {
    std::string r = "init";
    for (const auto& s : steps) {
        if (s.t <= cur_t) r = s.route;
        else break;
    }
    return r;
}

bool loadTraceFile(const std::string& path, TraceData& out, std::string& err) {
    out = TraceData{};
    out.source_path = path;
    std::ifstream in(path);
    if (!in) {
        err = "Failed to open trace file: " + path;
        return false;
    }

    std::string line;
    int line_no = 0;
    while (std::getline(in, line)) {
        ++line_no;
        if (line.empty()) continue;
        Json j;
        if (!parseJsonLine(line, j) || !j.isObj()) continue;

        int t = static_cast<int>(j.getInt("t", line_no));
        int64_t ledger = j.getInt("ledger", 0);
        std::string kind = j.getStr("kind");
        out.max_t = std::max(out.max_t, t);
        out.max_ledger = std::max(out.max_ledger, ledger);

        if (kind == "task") {
            out.task.name = j.getStr("name");
            out.task.dataset = j.getStr("dataset");
            out.task.family = j.getStr("family");
            out.task.made_from = j.getStr("made_from");
            out.task.returns = j.getStr("returns");
            out.task.n_rows = static_cast<int>(j.getInt("n_rows", 0));
            if (out.task.dataset == "1darc" || out.task.dataset == "arc2d" ||
                out.task.name.rfind("1d-", 0) == 0 || out.task.name.rfind("arc-", 0) == 0) {
                out.is_categorical_arc = true;
            }
            if (const Json* ps = j.get("params"); ps && ps->isArr()) {
                for (const auto& p : ps->arr) {
                    out.task.params.emplace_back(p.getStr("name"), p.getStr("type"));
                }
            }
        } else if (kind == "catalog") {
            if (const Json* kr = j.get("kr"); kr && kr->isArr()) {
                out.catalog.kr.clear();
                for (const auto& e : kr->arr) out.catalog.kr.emplace_back(e.getStr("op"), e.getStr("rung"));
            }
            if (const Json* cm = j.get("comm"); cm && cm->isArr()) {
                out.catalog.comm.clear();
                for (const auto& e : cm->arr) if (e.isStr()) out.catalog.comm.push_back(e.str);
            }
            if (const Json* idm = j.get("idem"); idm && idm->isArr()) {
                out.catalog.idem.clear();
                for (const auto& e : idm->arr) if (e.isStr()) out.catalog.idem.push_back(e.str);
            }
            if (const Json* dc = j.get("dual_charts"); dc && dc->isArr()) {
                out.catalog.dual_charts.clear();
                for (const auto& e : dc->arr) out.catalog.dual_charts.emplace_back(e.getStr("phi"), e.getStr("psi"));
            }
            if (const Json* qs = j.get("qsolvers"); qs && qs->isArr()) {
                out.catalog.qsolvers.clear();
                for (const auto& e : qs->arr) out.catalog.qsolvers.emplace_back(e.getStr("op"), e.getStr("kind"));
            }
            if (const Json* ls = j.get("law_solvers"); ls && ls->isArr()) {
                out.catalog.n_law_solvers = static_cast<int>(ls->arr.size());
            }
            if (const Json* fb = j.get("op_fibers"); fb && fb->isArr()) {
                out.catalog.n_op_fibers = static_cast<int>(fb->arr.size());
            }
        } else if (kind == "space") {
            SpaceRec sp;
            sp.id = static_cast<int>(j.getInt("id", 0));
            sp.name = j.getStr("name");
            sp.n = static_cast<int>(j.getInt("n", 0));
            sp.parent_space = j.hasNonNull("parent_space") ? static_cast<int>(j.getInt("parent_space", -1)) : -1;
            sp.problem_id = j.hasNonNull("problem_id") ? static_cast<int>(j.getInt("problem_id", -1)) : -1;
            sp.birth_t = t;
            sp.birth_ledger = ledger;
            if (out.space_idx_by_id.find(sp.id) == out.space_idx_by_id.end()) {
                out.space_idx_by_id[sp.id] = static_cast<int>(out.spaces.size());
                out.spaces.push_back(std::move(sp));
            }
        } else if (kind == "morphism") {
            MorphismRec m;
            m.id = static_cast<int>(j.getInt("id", 0));
            m.birth_t = t;
            m.birth_ledger = ledger;
            m.mtype = j.getStr("mtype");
            m.src_space = j.hasNonNull("src_space") ? static_cast<int>(j.getInt("src_space", -1)) : -1;
            m.dst_space = j.hasNonNull("dst_space") ? static_cast<int>(j.getInt("dst_space", -1)) : -1;
            m.problem_id = j.hasNonNull("problem_id") ? static_cast<int>(j.getInt("problem_id", -1)) : -1;
            m.label = j.getStr("label", m.mtype);
            m.map = parseIntArr(j.get("map"));
            m.index_col = parseIntArr(j.get("index_col"));
            m.mask = parseIntArr(j.get("mask"));
            if (const Json* st = j.get("stats"); st && st->isObj()) {
                m.max_fiber = static_cast<int>(st->getInt("max_fiber", 1));
                m.f0 = static_cast<int>(st->getInt("f0", 0));
                m.f1 = static_cast<int>(st->getInt("f1", 0));
                m.fgt1 = static_cast<int>(st->getInt("fgt1", 0));
            }
            if (const Json* ct = j.get("chart_terms"); ct && ct->isArr()) {
                for (const auto& el : ct->arr) if (el.isStr()) m.chart_terms.push_back(el.str);
            }
            bool major = (m.mtype == "quotient" || m.mtype == "endomap" || m.mtype == "explode" || m.mtype == "space_map");
            out.ticks.push_back({t, ledger, "morphism", m.label, morphismColor(m.mtype), m.problem_id, m.src_space, major});
            out.morphisms.push_back(std::move(m));
        } else if (kind == "fiber") {
            FiberRec fb;
            fb.id = static_cast<int>(j.getInt("id", 0));
            fb.birth_t = t;
            fb.birth_ledger = ledger;
            fb.space_id = j.hasNonNull("space_id") ? static_cast<int>(j.getInt("space_id", -1)) : -1;
            fb.problem_id = j.hasNonNull("problem_id") ? static_cast<int>(j.getInt("problem_id", -1)) : -1;
            fb.label = j.getStr("label", "fiber");
            fb.type = j.getStr("type");
            fb.empty = j.getBool("empty", false);
            fb.exact_rows = static_cast<int>(j.getInt("exact_rows", 0));
            fb.multi_rows = static_cast<int>(j.getInt("multi_rows", 0));
            fb.max_mult = static_cast<int>(j.getInt("max_mult", 0));
            fb.exact = parseColSummary(j.get("exact"));
            fb.motif_hit = j.getStr("motif_hit");
            if (const Json* cs = j.get("candidates"); cs && cs->isArr()) {
                fb.candidates.resize(cs->arr.size());
                for (size_t i = 0; i < cs->arr.size(); ++i) {
                    if (cs->arr[i].isArr()) {
                        for (const auto& v : cs->arr[i].arr) {
                            if (v.isNum()) fb.candidates[i].push_back(v.num);
                        }
                    }
                }
            }
            if (const Json* ivs = j.get("intervals"); ivs && ivs->isArr()) {
                fb.intervals.resize(ivs->arr.size(), {0, 0});
                fb.has_interval.resize(ivs->arr.size(), false);
                for (size_t i = 0; i < ivs->arr.size(); ++i) {
                    if (ivs->arr[i].isArr() && ivs->arr[i].arr.size() >= 2) {
                        fb.intervals[i] = {static_cast<int>(ivs->arr[i].arr[0].num),
                                           static_cast<int>(ivs->arr[i].arr[1].num)};
                        fb.has_interval[i] = true;
                    }
                }
            }
            if (const Json* cfs = j.get("conflicts"); cfs && cfs->isArr()) {
                for (const auto& cf : cfs->arr) {
                    if (cf.isObj()) {
                        FiberConflict fc;
                        fc.rows = parseIntArr(cf.get("rows"));
                        fc.kind = cf.getStr("kind", "neq");
                        fb.conflicts.push_back(std::move(fc));
                    }
                }
            }
            bool major = fb.empty || fb.multi_rows > 0 || !fb.conflicts.empty();
            Vec4 col = fb.empty ? Vec4{0.82f, 0.14f, 0.20f, 1.0f}
                     : (!fb.conflicts.empty() ? Vec4{0.86f, 0.20f, 0.16f, 1.0f}
                                              : Vec4{0.06f, 0.58f, 0.64f, 1.0f});
            out.ticks.push_back({t, ledger, "fiber", fb.label, col, fb.problem_id, fb.space_id, major});
            out.fibers.push_back(std::move(fb));
        } else if (kind == "problem") {
            ProblemRec pr;
            pr.id = static_cast<int>(j.getInt("id", 0));
            pr.parent_id = j.hasNonNull("parent_id") ? static_cast<int>(j.getInt("parent_id", -1)) : -1;
            pr.space_id = j.hasNonNull("space_id") ? static_cast<int>(j.getInt("space_id", -1)) : -1;
            pr.birth_t = t;
            pr.birth_ledger = ledger;
            pr.label = j.getStr("label", "problem");
            pr.type = j.getStr("type");
            pr.depth = static_cast<int>(j.getInt("depth", 0));
            pr.tree_depth = static_cast<int>(j.getInt("tree_depth", 0));
            pr.n = static_cast<int>(j.getInt("n", 0));
            pr.projected = j.getBool("projected", false);
            pr.has_target = j.getBool("has_target", false);
            pr.baseline = j.getNum("baseline", 0.0);
            pr.hole = j.getStr("hole");
            pr.req = j.getStr("req");
            pr.construct = j.getStr("construct");
            pr.dataset = j.getStr("dataset");
            if (const Json* lfs = j.get("leaves"); lfs && lfs->isArr()) {
                for (const auto& lf : lfs->arr) {
                    LeafCol lc;
                    lc.name = lf.getStr("name");
                    lc.type = lf.getStr("type");
                    lc.size = lf.getNum("size", 1.0);
                    lc.col = parseColSummary(lf.get("col"));
                    lc.seq_data = parseSeqPayload(lf.get("seq_data"));
                    pr.leaves.push_back(std::move(lc));
                }
            }
            pr.target = parseColSummary(j.get("target"));
            pr.target_seq = parseSeqPayload(j.get("target_seq"));
            out.problem_idx_by_id[pr.id] = static_cast<int>(out.problems.size());
            out.ticks.push_back({t, ledger, "problem", "P" + std::to_string(pr.id) + ":" + pr.label,
                                 {0.12f, 0.36f, 0.76f, 1.0f}, pr.id, pr.space_id, true});
            out.problems.push_back(std::move(pr));
        } else if (kind == "bank_snap") {
            BankSnapRec bs;
            bs.t = t;
            bs.ledger = ledger;
            bs.bank_id = static_cast<int>(j.getInt("bank_id", 0));
            bs.space_id = j.hasNonNull("space_id") ? static_cast<int>(j.getInt("space_id", -1)) : -1;
            bs.problem_id = j.hasNonNull("problem_id") ? static_cast<int>(j.getInt("problem_id", -1)) : -1;
            bs.reason = j.getStr("reason");
            bs.level_done = j.getNum("level_done", 1.0);
            bs.n_classes = static_cast<int>(j.getInt("n_classes", 0));
            bs.n_candidates = static_cast<int>(j.getInt("n_candidates", 0));
            bs.n_collisions = static_cast<int>(j.getInt("n_collisions", 0));
            bs.n_pruned = static_cast<int>(j.getInt("n_pruned", 0));
            bs.n_dropped = static_cast<int>(j.getInt("n_dropped", 0));
            bs.wake_bound = j.hasNonNull("wake_bound") ? j.getNum("wake_bound", -1.0) : -1.0;
            bs.wake_asleep = static_cast<int>(j.getInt("wake_asleep", 0));
            bs.wake_sleeping_cands = static_cast<int>(j.getInt("wake_sleeping_cands", 0));
            if (const Json* cs = j.get("classes"); cs && cs->isArr()) {
                bs.classes.reserve(cs->arr.size());
                for (const auto& cj : cs->arr) {
                    ClassRec cr;
                    cr.cls_id = static_cast<int>(cj.getInt("id", 0));
                    cr.size = cj.getNum("size", 1.0);
                    cr.type = cj.getStr("type");
                    cr.term = cj.getStr("term");
                    cr.cat = cj.getBool("cat", false);
                    cr.diffs = static_cast<int>(cj.getInt("diffs", -1));
                    cr.hora_bits = cj.hasNonNull("hora_bits") ? cj.getNum("hora_bits", -1.0) : -1.0;
                    cr.exact_hit = cj.getBool("exact_hit", false);
                    cr.wake_h = cj.hasNonNull("wake_h") ? static_cast<int>(cj.getInt("wake_h", -1)) : -1;
                    cr.asleep = cj.getBool("asleep", false);
                    if (const Json* al = cj.get("alternates"); al && al->isArr()) {
                        for (const auto& a : al->arr) if (a.isStr()) cr.alternates.push_back(a.str);
                    }
                    cr.dag = parseDag(cj.get("dag"));
                    cr.col = parseColSummary(cj.get("col"));
                    bs.classes.push_back(std::move(cr));
                }
            }
            int idx = static_cast<int>(out.bank_snaps.size());
            auto pit = out.problem_idx_by_id.find(bs.problem_id);
            if (pit != out.problem_idx_by_id.end()) {
                out.problems[pit->second].bank_snap_indices.push_back(idx);
            }
            out.bank_snaps.push_back(std::move(bs));
        } else if (kind == "step") {
            StepRec st;
            st.t = t;
            st.ledger = ledger;
            st.wall_ms = static_cast<int>(j.getInt("wall_ms", 0));
            st.problem_id = j.hasNonNull("problem_id") ? static_cast<int>(j.getInt("problem_id", -1)) : -1;
            st.space_id = j.hasNonNull("space_id") ? static_cast<int>(j.getInt("space_id", -1)) : -1;
            st.route = j.getStr("route");
            st.predicted = j.getInt("predicted", -1);
            st.spent = j.getInt("spent", 0);
            st.stack_depth = static_cast<int>(j.getInt("stack_depth", 0));
            st.classes_added = static_cast<int>(j.getInt("classes_added", 0));
            st.total_classes = static_cast<int>(j.getInt("total_classes", 0));
            st.route_status = j.getStr("route_status");
            st.held = j.getStr("held");
            st.solution = j.getStr("solution");
            st.closed = j.getBool("closed", false);
            st.ledger_cats = parseLedgerCats(j.get("ledger_cats"));
            auto pit = out.problem_idx_by_id.find(st.problem_id);
            if (pit != out.problem_idx_by_id.end()) {
                auto& pr = out.problems[pit->second];
                if (!st.held.empty()) pr.latest_held = st.held;
                if (!st.solution.empty()) { pr.solution = st.solution; if (pr.close_t < 0) pr.close_t = t; }
                else if (st.closed && pr.close_t < 0) pr.close_t = t;
            }
            out.ticks.push_back({t, ledger, "step", st.route, routeColor(st.route), st.problem_id, st.space_id, false});
            out.steps.push_back(std::move(st));
        } else if (kind == "dep_test") {
            DepTestRec dt;
            dt.t = t;
            dt.ledger = ledger;
            dt.problem_id = j.hasNonNull("problem_id") ? static_cast<int>(j.getInt("problem_id", -1)) : -1;
            dt.space_id = j.hasNonNull("space_id") ? static_cast<int>(j.getInt("space_id", -1)) : -1;
            dt.mode = j.getStr("mode");
            if (const Json* ks = j.get("keys"); ks && ks->isArr()) {
                for (const auto& k : ks->arr) if (k.isStr()) dt.keys.push_back(k.str);
            }
            dt.n_groups = static_cast<int>(j.getInt("n_groups", 0));
            dt.n_rows = static_cast<int>(j.getInt("n_rows", 0));
            dt.share = j.getNum("share", 0.0);
            dt.groups = parseIntArr(j.get("groups"));
            dt.accepted = j.getBool("accepted", false);
            out.ticks.push_back({t, ledger, "dep_test", "chart:" + dt.mode,
                                 {0.78f, 0.16f, 0.50f, 1.0f}, dt.problem_id, dt.space_id, true});
            out.dep_tests.push_back(std::move(dt));
        } else if (kind == "op_event") {
            OpEventRec ev;
            ev.t = t;
            ev.ledger = ledger;
            ev.op = j.getStr("op");
            ev.problem_id = j.hasNonNull("problem_id") ? static_cast<int>(j.getInt("problem_id", -1)) : -1;
            ev.space_id = j.hasNonNull("space_id") ? static_cast<int>(j.getInt("space_id", -1)) : -1;
            ev.term = j.getStr("term");
            ev.lhs = j.getStr("lhs");
            ev.rhs = j.getStr("rhs");
            ev.solver = j.getStr("solver");
            ev.partner = j.getStr("partner");
            ev.m1 = j.getStr("m1");
            ev.ast_op = j.getStr("ast_op");
            ev.entry = j.getStr("entry");
            ev.size = j.getNum("size", 0.0);
            ev.evidence = j.getNum("evidence", 0.0);
            ev.total_bits = j.getNum("total_bits", 0.0);
            ev.diffs = static_cast<int>(j.getInt("diffs", -1));
            ev.strict = j.getBool("strict", false);
            ev.accepted = j.getBool("accepted", false);
            ev.upgraded = j.getBool("upgraded", false);
            ev.col = parseColSummary(j.get("col"));
            ev.diff_mask = parseIntArr(j.get("diff_mask"));
            ev.dag = parseDag(j.get("dag"));
            if (ev.op == "finalize") {
                auto pit = out.problem_idx_by_id.find(ev.problem_id);
                if (pit != out.problem_idx_by_id.end()) {
                    out.problems[pit->second].solution = ev.term;
                    out.problems[pit->second].winner = j.getStr("winner");
                    out.problems[pit->second].evidence = ev.evidence;
                    out.problems[pit->second].close_t = t;
                }
            }
            bool major = (ev.op == "offer" || ev.op == "finalize" || ev.op == "hora_expose" ||
                          ev.op == "hora_recurse_start" || ev.op == "hora_recurse_end" ||
                          ev.op == "dual_chart" || ev.op == "split_hit" || ev.op == "eq_mitm_split" ||
                          ev.op == "pullback_hit" || ev.op == "clique_join" ||
                          (ev.op == "law_collision" && ev.accepted));
            out.ticks.push_back({t, ledger, "op_event", ev.op, opEventColor(ev.op), ev.problem_id, ev.space_id, major});
            out.op_events.push_back(std::move(ev));
        } else if (kind == "outcome") {
            out.outcome.t = t;
            out.outcome.status = j.getStr("status");
            out.outcome.program = j.getStr("program");
            out.outcome.program_dag = parseDag(j.get("program_dag"));
            out.outcome.evidence = j.getNum("evidence", 0.0);
            out.outcome.work = j.getInt("work", 0);
            out.outcome.search_work = j.getInt("search_work", 0);
            out.outcome.seconds = j.getNum("seconds", 0.0);
            out.outcome.held = j.getStr("held");
            out.outcome.rival = j.getStr("rival");
            out.outcome.held_out_score = j.hasNonNull("held_out_score") ? static_cast<int>(j.getInt("held_out_score", -1)) : -1;
            out.outcome.held_out_total = static_cast<int>(j.getInt("held_out_total", 0));
            out.outcome.ledger_cats = parseLedgerCats(j.get("ledger_cats"));
            if (const Json* ns = j.get("notes"); ns && ns->isArr()) {
                for (const auto& n : ns->arr) if (n.isStr()) out.outcome.notes.push_back(n.str);
            }
        }
    }
    return true;
}

} // namespace v2viz
