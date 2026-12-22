#pragma once
#include "math3d.hpp"
#include "trace.hpp"
#include <cstdint>
#include <string>
#include <unordered_map>
#include <vector>

namespace v2viz {

enum class ViewPreset : int {
    Spacetime = 0,       // [1] Hyperdoctrine Spacetime (Spaces x Lineage x Compute Time)
    SpatialRing = 1,     // [2] Spatial v0 x Integer Ring x Lineage/Hora Residuals
    Grid2D = 2,          // [3] 2D Grid Slabs x Lineage (ARC-2D / 1D-ARC)
    PhaseSpace = 3,      // [4] Phase Space / Conservation & Chart Manifold
    BankFunnel = 4,      // [5] Bank Lawvere Funnel + Hash-Consed AST DAG
    FiberLens = 5,       // [6] Opposing-Plane Fiber, Morphism & Conflict Lens
    Count = 6
};

enum class AxisDim : int {
    PresetAuto = 0,
    SpatialV0,
    SpatialV1,
    RowIndex,
    RingTarget,
    RingLeaf0,
    RingLeaf1,
    ResidualDelta,
    AstSize,
    LawvereBits,
    LineageDepth,
    ComputeTimeLog,
    Count
};

enum class ColorMode : int {
    Semantic = 0,
    Route,
    RingOrArc,
    LawvereHeat,
    Lineage,
    Count
};

enum class EntityKind : uint8_t {
    None = 0,
    Problem,
    SpaceRow,
    BankClass,
    DagVertex,
    Morphism,
    Fiber,
    OpEvent,
    GridCell,
    LawBridge,
};

struct SceneNode {
    uint64_t key = 0;
    Vec3 pos;
    float radius = 0.25f;
    Vec4 color{0.7f, 0.8f, 1.0f, 1.0f};
    int glyph = 0; // 0=sphere(row), 1=diamond(class/expr), 2=cube(problem/grid), 3=hex(law/event/dag)
    EntityKind kind = EntityKind::None;
    int entity_id = -1;
    int sub_idx = -1;
    std::string label;
    bool selected = false;
    bool is_ghost = false;
    bool show_label = false;
};

struct SceneEdge {
    Vec3 p0, p1, ctrl;
    Vec4 color0, color1;
    float width = 1.5f;
    int style = 0; // 0=solid, 1=dashed(refuted/dropped), 2=conflict(crimson pulse), 3=residual(amber arrow)
    int fiber_mult = 1;
    int strand_idx = 0;
    EntityKind kind = EntityKind::None;
    int entity_id = -1;
    std::string label;
    bool is_ghost = false;
};

struct ScenePlane {
    Vec3 center;
    Vec3 half_u;
    Vec3 half_v;
    Vec4 fill_color;
    Vec4 border_color;
    std::string label;
    int space_id = -1;
    int problem_id = -1;
    bool is_ghost = false;
};

struct LayoutOptions {
    ViewPreset preset = ViewPreset::Spacetime;
    AxisDim axis_x = AxisDim::PresetAuto;
    AxisDim axis_y = AxisDim::PresetAuto;
    AxisDim axis_z = AxisDim::PresetAuto;
    ColorMode color_mode = ColorMode::Semantic;

    bool show_rows = true;
    bool show_classes = true;
    bool show_morphisms = true;
    bool show_fibers = true;
    bool show_conflicts = true;
    bool show_residuals = true;
    bool show_laws = true;
    bool show_ast_dag = true;
    bool show_ghost = true;
    bool show_labels = true;

    int selected_problem_id = -1;
    int selected_class_id = -1;
    EntityKind selected_kind = EntityKind::None;
    int selected_entity_id = -1;
    int selected_sub_idx = -1;
};

struct SceneGeometry {
    std::vector<SceneNode> nodes;
    std::vector<SceneEdge> edges;
    std::vector<ScenePlane> planes;
    Vec3 bounds_min{-10.0f, -6.0f, -6.0f};
    Vec3 bounds_max{10.0f, 6.0f, 12.0f};
    std::string x_axis_label = "X";
    std::string y_axis_label = "Y";
    std::string z_axis_label = "Z";
};

const char* presetName(ViewPreset p);
const char* axisDimName(AxisDim d);
const char* colorModeName(ColorMode c);

class SceneBuilder {
public:
    void build(const TraceData& trace, const TraceData* ghost, int cur_t,
               const LayoutOptions& opts, float dt, SceneGeometry& out);
    void resetMorphCache() { prev_pos_.clear(); }

private:
    std::unordered_map<uint64_t, Vec3> prev_pos_;
    std::unordered_map<uint64_t, Vec3> smooth_pos_;

    void buildSingleTrace(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                          bool is_ghost, SceneGeometry& out);
    void buildSpacetime(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                        bool is_ghost, SceneGeometry& out);
    void buildSpatialRing(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                          bool is_ghost, SceneGeometry& out);
    void buildGrid2D(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                     bool is_ghost, SceneGeometry& out);
    void buildPhaseSpace(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                         bool is_ghost, SceneGeometry& out);
    void buildBankFunnel(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                         bool is_ghost, SceneGeometry& out);
    void buildFiberLens(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                        bool is_ghost, SceneGeometry& out);

    void appendAstDag(const DagData& dag, const Vec3& origin, const std::string& title,
                      int entity_id, bool is_ghost, SceneGeometry& out);
    void applyCustomAxisOverrides(const TraceData& trace, int cur_t, const LayoutOptions& opts,
                                  SceneGeometry& out);
    void applySmoothMorph(float dt, SceneGeometry& out);
};

} // namespace v2viz
