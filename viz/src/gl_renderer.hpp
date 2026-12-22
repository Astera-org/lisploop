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

struct LineVertex {
    float x, y, z;
    float r, g, b, a;
    float u;     // parameter along edge [0..1]
    float style; // 0=solid, 1=dashed, 2=conflict, 3=residual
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
                     int fb_w, int fb_h, float anim_time);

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
