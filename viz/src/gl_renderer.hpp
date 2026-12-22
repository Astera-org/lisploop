#pragma once
#include "gl_loader.hpp"
#include "layout.hpp"
#include "math3d.hpp"
#include <vector>

namespace v2viz {

struct MeshGL {
    GLuint vao = 0;
    GLuint vbo = 0;
    GLuint ebo = 0;
    GLuint inst_vbo = 0;
    GLsizei index_count = 0;
};

struct InstanceData {
    float px, py, pz, radius;
    float r, g, b, a;
    float selected, is_ghost, pad0, pad1;
};

// Screen-space extruded anti-aliased quad vertex for DPI-scaled variable-width 3D edges.
// OpenGL Core Profile clamps glLineWidth to 1.0px on Mesa/Intel/AMD; quad ribbons render
// crisp ink weights at any DPI (96..384+) across all drivers.
struct LineQuadVert {
    float x0, y0, z0;
    float x1, y1, z1;
    float r, g, b, a;
    float u;        // parameter along edge [0..1]
    float style;    // 0=solid, 1=dashed, 2=conflict, 3=residual
    float side;     // -1.0 or +1.0 across ribbon normal
    float width_px; // physical pixel width (edge.width * dpi_scale)
    float end_t;    // 0.0 at p0, 1.0 at p1
};

struct PlaneVertex {
    float x, y, z;
    float r, g, b, a;
};

class GLRenderer {
public:
    bool init();
    void shutdown();

    void renderScene(const SceneGeometry& scene, const OrbitCamera& cam,
                     int fb_w, int fb_h, float dpi_scale = 1.0f);

private:
    GLuint node_prog_ = 0;
    GLuint line_prog_ = 0;
    GLuint plane_prog_ = 0;

    MeshGL glyphs_[4]; // 0=sphere, 1=octahedron, 2=cube, 3=hex_prism

    GLuint line_vao_ = 0, line_vbo_ = 0;
    GLuint plane_vao_ = 0, plane_vbo_ = 0;

    void buildSphereMesh(MeshGL& m, int stacks, int slices);
    void buildOctahedronMesh(MeshGL& m);
    void buildCubeMesh(MeshGL& m);
    void buildHexPrismMesh(MeshGL& m);
    void uploadMesh(MeshGL& m, const std::vector<float>& verts, const std::vector<uint32_t>& idx);
};

} // namespace v2viz
