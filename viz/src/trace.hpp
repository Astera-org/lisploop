#pragma once
#include "json_mini.hpp"
#include "math3d.hpp"
#include <cstdint>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

namespace v2viz {

struct ColSummary {
    int n = 0;
    std::vector<double> nums;
    std::vector<bool> has_num;
    std::vector<std::string> strs;
    std::vector<std::string> statuses;
};

struct SeqPayload {
    int rank = 0; // 0 = none, 1 = 1D seqs, 2 = 2D grids
    std::vector<std::vector<double>> seq1d;              // [row][col]
    std::vector<std::vector<std::vector<double>>> grid2d; // [row][y][x]
};

struct LeafCol {
    std::string name;
    std::string type;
    double size = 1.0;
    ColSummary col;
    SeqPayload seq_data;
};

struct DagNode {
    int id = 0;
    int tid = 0;
    std::string kind;
    std::string label;
    std::string type;
};

struct DagEdge {
    int from = 0;
    int to = 0;
    int arg_pos = 0;
};

struct DagData {
    std::vector<DagNode> nodes;
    std::vector<DagEdge> edges;
};

struct ClassRec {
    int cls_id = 0;
    double size = 1.0;
    std::string type;
    std::string term;
    bool cat = false;
    int diffs = -1;
    double hora_bits = -1.0;
    bool exact_hit = false;
    int wake_h = -1;
    bool asleep = false;
    std::vector<std::string> alternates;
    DagData dag;
    ColSummary col;
};

struct BankSnapRec {
    int t = 0;
    int64_t ledger = 0;
    int bank_id = 0;
    int space_id = -1;
    int problem_id = -1;
    std::string reason;
    double level_done = 1.0;
    int n_classes = 0;
    int n_candidates = 0;
    int n_collisions = 0;
    int n_pruned = 0;
    int n_dropped = 0;
    double wake_bound = -1.0;
    int wake_asleep = 0;
    int wake_sleeping_cands = 0;
    std::vector<ClassRec> classes;
};

struct SpaceRec {
    int id = 0;
    std::string name;
    int n = 0;
    int parent_space = -1;
    int problem_id = -1;
    int birth_t = 0;
    int64_t birth_ledger = 0;
};

struct MorphismRec {
    int id = 0;
    int birth_t = 0;
    int64_t birth_ledger = 0;
    std::string mtype; // explode, subspace, quotient, home, endomap, space_map, dual_chart
    int src_space = -1;
    int dst_space = -1;
    int problem_id = -1;
    std::string label;
    std::vector<int> map;
    std::vector<int> index_col;
    std::vector<int> mask;
    int max_fiber = 1;
    int f0 = 0, f1 = 0, fgt1 = 0;
    std::vector<std::string> chart_terms;
};

struct FiberConflict {
    std::vector<int> rows;
    std::string kind;
};

struct FiberRec {
    int id = 0;
    int birth_t = 0;
    int64_t birth_ledger = 0;
    int space_id = -1;
    int problem_id = -1;
    std::string label;
    std::string type;
    bool empty = false;
    int exact_rows = 0;
    int multi_rows = 0;
    int max_mult = 0;
    ColSummary exact;
    std::vector<std::vector<double>> candidates; // per row, list of candidate values/indices
    std::vector<std::pair<int, int>> intervals;
    std::vector<bool> has_interval;
    std::vector<FiberConflict> conflicts;
    std::string motif_hit;
};

struct ProblemRec {
    int id = 0;
    int parent_id = -1;
    int space_id = -1;
    int birth_t = 0;
    int64_t birth_ledger = 0;
    int close_t = -1;
    std::string label;
    std::string type;
    int depth = 0;
    int tree_depth = 0;
    int n = 0;
    bool projected = false;
    bool has_target = false;
    double baseline = 0.0;
    std::string hole;
    std::string req;
    std::string construct;
    std::string dataset;
    std::vector<LeafCol> leaves;
    ColSummary target;
    SeqPayload target_seq;
    std::string latest_held;
    std::string solution;
    std::string winner;
    double evidence = 0.0;
    std::vector<int> bank_snap_indices;
};

struct StepRec {
    int t = 0;
    int64_t ledger = 0;
    int wall_ms = 0;
    int problem_id = -1;
    int space_id = -1;
    std::string route;
    int64_t predicted = -1;
    int64_t spent = 0;
    int stack_depth = 0;
    int classes_added = 0;
    int total_classes = 0;
    std::string route_status;
    std::string held;
    std::string solution;
    bool closed = false;
    std::vector<std::pair<std::string, int64_t>> ledger_cats;
};

struct DepTestRec {
    int t = 0;
    int64_t ledger = 0;
    int problem_id = -1;
    int space_id = -1;
    std::string mode;
    std::vector<std::string> keys;
    int n_groups = 0;
    int n_rows = 0;
    double share = 0.0;
    std::vector<int> groups;
    bool accepted = false;
};

struct OpEventRec {
    int t = 0;
    int64_t ledger = 0;
    std::string op;
    int problem_id = -1;
    int space_id = -1;
    std::string term;
    std::string lhs;
    std::string rhs;
    std::string solver;
    std::string partner;
    std::string m1;
    std::string ast_op;
    std::string entry;
    double size = 0.0;
    double evidence = 0.0;
    double total_bits = 0.0;
    int diffs = -1;
    bool strict = false;
    bool accepted = false;
    bool upgraded = false;
    ColSummary col;
    std::vector<int> diff_mask;
    DagData dag;
};

struct TaskInfo {
    std::string name;
    std::string dataset;
    std::string family;
    std::string made_from;
    std::string returns;
    int n_rows = 0;
    std::vector<std::pair<std::string, std::string>> params;
};

struct CatalogInfo {
    std::vector<std::pair<std::string, std::string>> kr; // (op, rung)
    std::vector<std::string> comm;
    std::vector<std::string> idem;
    std::vector<std::pair<std::string, std::vector<std::string>>> invs;
    std::vector<std::pair<std::string, std::string>> dual_charts; // (phi, psi)
    std::vector<std::pair<std::string, std::string>> qsolvers;    // (op, kind)
    std::vector<std::string> analogies;
    int n_law_solvers = 0;
    int n_op_fibers = 0;
};

struct OutcomeRec {
    int t = 0;
    std::string status;
    std::string program;
    DagData program_dag;
    double evidence = 0.0;
    int64_t work = 0;
    int64_t search_work = 0;
    double seconds = 0.0;
    std::string held;
    std::string rival;
    int held_out_score = -1;
    int held_out_total = 0;
    std::vector<std::pair<std::string, int64_t>> ledger_cats;
    std::vector<std::string> notes;
};

struct TimelineTick {
    int t = 0;
    int64_t ledger = 0;
    std::string kind;
    std::string label;
    Vec4 color;
    int problem_id = -1;
    int space_id = -1;
    bool major = false; // structural jump target for [ / ] keys
};

struct TraceData {
    std::string source_path;
    TaskInfo task;
    CatalogInfo catalog;
    OutcomeRec outcome;

    std::vector<SpaceRec> spaces;
    std::vector<MorphismRec> morphisms;
    std::vector<FiberRec> fibers;
    std::vector<ProblemRec> problems;
    std::vector<BankSnapRec> bank_snaps;
    std::vector<StepRec> steps;
    std::vector<DepTestRec> dep_tests;
    std::vector<OpEventRec> op_events;
    std::vector<TimelineTick> ticks;

    std::unordered_map<int, int> space_idx_by_id;
    std::unordered_map<int, int> problem_idx_by_id;

    int max_t = 1;
    int64_t max_ledger = 1;
    bool is_categorical_arc = false;

    const SpaceRec* findSpace(int id) const {
        auto it = space_idx_by_id.find(id);
        return it == space_idx_by_id.end() ? nullptr : &spaces[it->second];
    }
    const ProblemRec* findProblem(int id) const {
        auto it = problem_idx_by_id.find(id);
        return it == problem_idx_by_id.end() ? nullptr : &problems[it->second];
    }
    const BankSnapRec* latestBankSnapForProblem(int pid, int cur_t) const;
    int64_t ledgerAtTime(int cur_t) const;
    std::string currentRouteAtTime(int cur_t) const;
};

bool loadTraceFile(const std::string& path, TraceData& out, std::string& err);

Vec4 routeColor(const std::string& route);
Vec4 morphismColor(const std::string& mtype);
Vec4 opEventColor(const std::string& op);

} // namespace v2viz
