#include "gl_renderer.hpp"
#include <cmath>
#include <cstdio>
#include <cstring>

namespace v2viz {

static GLuint compileShader(GLenum type, const char* src) {
    GLuint sh = glCreateShader(type);
    glShaderSource(sh, 1, &src, nullptr);
    glCompileShader(sh);
    GLint ok = 0;
    glGetShaderiv(sh, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        char log[1024];
        glGetShaderInfoLog(sh, sizeof(log), nullptr, log);
        std::fprintf(stderr, "[gl_renderer] shader compile error: %s\n", log);
        glDeleteShader(sh);
        return 0;
    }
    return sh;
}

static GLuint linkProgram(const char* vs_src, const char* fs_src) {
    GLuint vs = compileShader(GL_VERTEX_SHADER, vs_src);
    GLuint fs = compileShader(GL_FRAGMENT_SHADER, fs_src);
    if (!vs || !fs) return 0;
    GLuint p = glCreateProgram();
    glAttachShader(p, vs);
    glAttachShader(p, fs);
    glLinkProgram(p);
    glDeleteShader(vs);
    glDeleteShader(fs);
    GLint ok = 0;
    glGetProgramiv(p, GL_LINK_STATUS, &ok);
    if (!ok) {
        char log[1024];
        glGetProgramInfoLog(p, sizeof(log), nullptr, log);
        std::fprintf(stderr, "[gl_renderer] program link error: %s\n", log);
        glDeleteProgram(p);
        return 0;
    }
    return p;
}

static const char* kNodeVS = R"GLSL(
#version 450 core
layout(location=0) in vec3 aPos;
layout(location=1) in vec3 aNorm;
layout(location=2) in vec4 iPosRad;
layout(location=3) in vec4 iColor;
layout(location=4) in vec4 iFlags; // x=selected, y=ghost

uniform mat4 uVP;
uniform float uTime;

out vec3 vWorldPos;
out vec3 vNorm;
out vec4 vColor;
out float vSelected;
out float vGhost;

void main() {
    float scale = iPosRad.w * (1.0 + 0.14 * iFlags.x * (0.5 + 0.5 * sin(uTime * 5.0)));
    vec3 wp = iPosRad.xyz + aPos * scale;
    vWorldPos = wp;
    vNorm = normalize(aNorm);
    vColor = iColor;
    vSelected = iFlags.x;
    vGhost = iFlags.y;
    gl_Position = uVP * vec4(wp, 1.0);
}
)GLSL";

static const char* kNodeFS = R"GLSL(
#version 450 core
in vec3 vWorldPos;
in vec3 vNorm;
in vec4 vColor;
in float vSelected;
in float vGhost;

uniform vec3 uEye;
out vec4 FragColor;

void main() {
    vec3 N = normalize(vNorm);
    vec3 V = normalize(uEye - vWorldPos);
    vec3 L1 = normalize(vec3(0.55, 0.85, 0.45));
    vec3 L2 = normalize(vec3(-0.60, -0.25, -0.75));
    float d1 = max(dot(N, L1), 0.0);
    float d2 = max(dot(N, L2), 0.0) * 0.30;
    vec3 H = normalize(L1 + V);
    float spec = pow(max(dot(N, H), 0.0), 36.0) * 0.42;
    float fresnel = pow(1.0 - max(dot(N, V), 0.0), 2.4);

    vec3 base = vColor.rgb * (0.34 + 0.72 * d1 + d2) + vec3(spec);
    vec3 rim = mix(vColor.rgb * 0.65 + vec3(0.18), vec3(1.0, 0.96, 0.55), vSelected);
    vec3 col = base + rim * fresnel * (0.45 + 0.75 * vSelected);
    if (vSelected > 0.5) {
        col = mix(col, vec3(1.0, 0.97, 0.72), 0.22);
    }
    FragColor = vec4(col, vColor.a);
}
)GLSL";

static const char* kLineVS = R"GLSL(
#version 450 core
layout(location=0) in vec3 aPos;
layout(location=1) in vec4 aColor;
layout(location=2) in vec2 aMeta; // x=u, y=style

uniform mat4 uVP;
out vec4 vColor;
out vec2 vMeta;

void main() {
    vColor = aColor;
    vMeta = aMeta;
    gl_Position = uVP * vec4(aPos, 1.0);
}
)GLSL";

static const char* kLineFS = R"GLSL(
#version 450 core
in vec4 vColor;
in vec2 vMeta;
uniform float uTime;
out vec4 FragColor;

void main() {
    float u = vMeta.x;
    float st = vMeta.y;
    vec4 col = vColor;
    if (st > 1.5 && st < 2.5) {
        // Pulsing crimson coboundary conflict anti-edge
        float pulse = 0.65 + 0.35 * sin(u * 26.0 - uTime * 8.0);
        if (fract(u * 10.0 - uTime * 1.4) > 0.72) discard;
        col.rgb *= (0.85 + 0.45 * pulse);
    } else if (st > 0.5 && st < 1.5) {
        // Dashed refuted/dropped edge
        if (fract(u * 12.0) > 0.55) discard;
    } else if (st > 2.5) {
        // Flowing residual extrusion arrow
        float flow = 0.75 + 0.35 * sin(u * 14.0 - uTime * 6.0);
        col.rgb *= flow;
    } else {
        // Subtle directional pulse along active topological edges
        float wave = 0.90 + 0.14 * sin(u * 9.0 - uTime * 3.0);
        col.rgb *= wave;
    }
    FragColor = col;
}
)GLSL";

static const char* kPlaneVS = R"GLSL(
#version 450 core
layout(location=0) in vec3 aPos;
layout(location=1) in vec4 aColor;
uniform mat4 uVP;
out vec4 vColor;
void main() {
    vColor = aColor;
    gl_Position = uVP * vec4(aPos, 1.0);
}
)GLSL";

static const char* kPlaneFS = R"GLSL(
#version 450 core
in vec4 vColor;
out vec4 FragColor;
void main() {
    FragColor = vColor;
}
)GLSL";

void GLRenderer::uploadMesh(MeshGL& m, const std::vector<float>& verts, const std::vector<uint32_t>& idx) {
    m.index_count = static_cast<GLsizei>(idx.size());
    glGenVertexArrays(1, &m.vao);
    glGenBuffers(1, &m.vbo);
    glGenBuffers(1, &m.ebo);
    glGenBuffers(1, &m.inst_vbo);

    glBindVertexArray(m.vao);
    glBindBuffer(GL_ARRAY_BUFFER, m.vbo);
    glBufferData(GL_ARRAY_BUFFER, static_cast<GLsizeiptr>(verts.size() * sizeof(float)), verts.data(), GL_STATIC_DRAW);
    glBindBuffer(GL_ELEMENT_ARRAY_BUFFER, m.ebo);
    glBufferData(GL_ELEMENT_ARRAY_BUFFER, static_cast<GLsizeiptr>(idx.size() * sizeof(uint32_t)), idx.data(), GL_STATIC_DRAW);

    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, 6 * sizeof(float), (void*)0);
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 3, GL_FLOAT, GL_FALSE, 6 * sizeof(float), (void*)(3 * sizeof(float)));

    glBindBuffer(GL_ARRAY_BUFFER, m.inst_vbo);
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, sizeof(InstanceData), (void*)0);
    glVertexAttribDivisor(2, 1);
    glEnableVertexAttribArray(3);
    glVertexAttribPointer(3, 4, GL_FLOAT, GL_FALSE, sizeof(InstanceData), (void*)(4 * sizeof(float)));
    glVertexAttribDivisor(3, 1);
    glEnableVertexAttribArray(4);
    glVertexAttribPointer(4, 4, GL_FLOAT, GL_FALSE, sizeof(InstanceData), (void*)(8 * sizeof(float)));
    glVertexAttribDivisor(4, 1);
    glBindVertexArray(0);
}

void GLRenderer::buildSphereMesh(MeshGL& m, int stacks, int slices) {
    std::vector<float> v;
    std::vector<uint32_t> idx;
    const float pi = 3.14159265f;
    for (int i = 0; i <= stacks; ++i) {
        float phi = pi * static_cast<float>(i) / stacks;
        float y = std::cos(phi), r = std::sin(phi);
        for (int j = 0; j <= slices; ++j) {
            float th = 2.0f * pi * static_cast<float>(j) / slices;
            float x = r * std::cos(th), z = r * std::sin(th);
            v.insert(v.end(), {x, y, z, x, y, z});
        }
    }
    int stride = slices + 1;
    for (int i = 0; i < stacks; ++i) {
        for (int j = 0; j < slices; ++j) {
            uint32_t a = i * stride + j;
            uint32_t b = a + stride;
            idx.insert(idx.end(), {a, b, a + 1, a + 1, b, b + 1});
        }
    }
    uploadMesh(m, v, idx);
}

static void pushFlatTri(std::vector<float>& v, std::vector<uint32_t>& idx,
                        const Vec3& a, const Vec3& b, const Vec3& c) {
    Vec3 n = normalize(cross(b - a, c - a));
    uint32_t base = static_cast<uint32_t>(v.size() / 6);
    v.insert(v.end(), {a.x, a.y, a.z, n.x, n.y, n.z,
                       b.x, b.y, b.z, n.x, n.y, n.z,
                       c.x, c.y, c.z, n.x, n.y, n.z});
    idx.insert(idx.end(), {base, base + 1, base + 2});
}

void GLRenderer::buildOctahedronMesh(MeshGL& m) {
    std::vector<float> v;
    std::vector<uint32_t> idx;
    Vec3 top{0, 1.25f, 0}, bot{0, -1.25f, 0};
    Vec3 p[4] = {{1, 0, 0}, {0, 0, 1}, {-1, 0, 0}, {0, 0, -1}};
    for (int i = 0; i < 4; ++i) {
        pushFlatTri(v, idx, top, p[(i + 1) % 4], p[i]);
        pushFlatTri(v, idx, bot, p[i], p[(i + 1) % 4]);
    }
    uploadMesh(m, v, idx);
}

void GLRenderer::buildCubeMesh(MeshGL& m) {
    std::vector<float> v;
    std::vector<uint32_t> idx;
    const float s = 0.85f;
    auto quad = [&](Vec3 a, Vec3 b, Vec3 c, Vec3 d) {
        pushFlatTri(v, idx, a, b, c);
        pushFlatTri(v, idx, a, c, d);
    };
    quad({-s,-s, s}, { s,-s, s}, { s, s, s}, {-s, s, s});
    quad({ s,-s,-s}, {-s,-s,-s}, {-s, s,-s}, { s, s,-s});
    quad({-s, s, s}, { s, s, s}, { s, s,-s}, {-s, s,-s});
    quad({-s,-s,-s}, { s,-s,-s}, { s,-s, s}, {-s,-s, s});
    quad({ s,-s, s}, { s,-s,-s}, { s, s,-s}, { s, s, s});
    quad({-s,-s,-s}, {-s,-s, s}, {-s, s, s}, {-s, s,-s});
    uploadMesh(m, v, idx);
}

void GLRenderer::buildHexPrismMesh(MeshGL& m) {
    std::vector<float> v;
    std::vector<uint32_t> idx;
    const float h = 0.72f, r = 1.05f;
    const float pi = 3.14159265f;
    Vec3 tc{0, h, 0}, bc{0, -h, 0};
    Vec3 top[6], bot[6];
    for (int i = 0; i < 6; ++i) {
        float a = 2.0f * pi * i / 6.0f;
        top[i] = {r * std::cos(a), h, r * std::sin(a)};
        bot[i] = {r * std::cos(a), -h, r * std::sin(a)};
    }
    for (int i = 0; i < 6; ++i) {
        int j = (i + 1) % 6;
        pushFlatTri(v, idx, tc, top[j], top[i]);
        pushFlatTri(v, idx, bc, bot[i], bot[j]);
        pushFlatTri(v, idx, bot[i], top[i], top[j]);
        pushFlatTri(v, idx, bot[i], top[j], bot[j]);
    }
    uploadMesh(m, v, idx);
}

bool GLRenderer::init() {
    node_prog_ = linkProgram(kNodeVS, kNodeFS);
    line_prog_ = linkProgram(kLineVS, kLineFS);
    plane_prog_ = linkProgram(kPlaneVS, kPlaneFS);
    if (!node_prog_ || !line_prog_ || !plane_prog_) return false;

    buildSphereMesh(glyphs_[0], 14, 20);
    buildOctahedronMesh(glyphs_[1]);
    buildCubeMesh(glyphs_[2]);
    buildHexPrismMesh(glyphs_[3]);

    glGenVertexArrays(1, &line_vao_);
    glGenBuffers(1, &line_vbo_);
    glBindVertexArray(line_vao_);
    glBindBuffer(GL_ARRAY_BUFFER, line_vbo_);
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, sizeof(LineVertex), (void*)0);
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, sizeof(LineVertex), (void*)(3 * sizeof(float)));
    glEnableVertexAttribArray(2);
    glVertexAttribPointer(2, 2, GL_FLOAT, GL_FALSE, sizeof(LineVertex), (void*)(7 * sizeof(float)));
    glBindVertexArray(0);

    glGenVertexArrays(1, &plane_vao_);
    glGenBuffers(1, &plane_vbo_);
    glBindVertexArray(plane_vao_);
    glBindBuffer(GL_ARRAY_BUFFER, plane_vbo_);
    glEnableVertexAttribArray(0);
    glVertexAttribPointer(0, 3, GL_FLOAT, GL_FALSE, sizeof(PlaneVertex), (void*)0);
    glEnableVertexAttribArray(1);
    glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, sizeof(PlaneVertex), (void*)(3 * sizeof(float)));
    glBindVertexArray(0);

    return true;
}

void GLRenderer::shutdown() {
    if (node_prog_) glDeleteProgram(node_prog_);
    if (line_prog_) glDeleteProgram(line_prog_);
    if (plane_prog_) glDeleteProgram(plane_prog_);
    for (auto& g : glyphs_) {
        if (g.vao) glDeleteVertexArrays(1, &g.vao);
        if (g.vbo) glDeleteBuffers(1, &g.vbo);
        if (g.ebo) glDeleteBuffers(1, &g.ebo);
        if (g.inst_vbo) glDeleteBuffers(1, &g.inst_vbo);
    }
    if (line_vao_) glDeleteVertexArrays(1, &line_vao_);
    if (line_vbo_) glDeleteBuffers(1, &line_vbo_);
    if (plane_vao_) glDeleteVertexArrays(1, &plane_vao_);
    if (plane_vbo_) glDeleteBuffers(1, &plane_vbo_);
}

void GLRenderer::renderScene(const SceneGeometry& scene, const OrbitCamera& cam,
                             int fb_w, int fb_h, float anim_time) {
    glViewport(0, 0, fb_w, fb_h);
    glClearColor(0.047f, 0.059f, 0.090f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);

    glEnable(GL_DEPTH_TEST);
    glDepthFunc(GL_LEQUAL);
    glEnable(GL_BLEND);
    glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
    glEnable(GL_MULTISAMPLE);
    glEnable(GL_LINE_SMOOTH);

    float aspect = static_cast<float>(fb_w) / std::max(1.0f, static_cast<float>(fb_h));
    Mat4 vp = cam.proj(aspect) * cam.view();
    Vec3 eye = cam.eye();

    // 1. Subtle world coordinate grid + glowing X/Y/Z axes
    std::vector<LineVertex> lines;
    lines.reserve(scene.edges.size() * 28 + 256);

    auto pushSeg = [&](const Vec3& a, const Vec3& b, const Vec4& ca, const Vec4& cb,
                       float ua, float ub, float st) {
        lines.push_back({a.x, a.y, a.z, ca.x, ca.y, ca.z, ca.w, ua, st});
        lines.push_back({b.x, b.y, b.z, cb.x, cb.y, cb.z, cb.w, ub, st});
    };

    float gy = std::min(-4.6f, scene.bounds_min.y - 1.2f);
    Vec4 gcol{0.14f, 0.19f, 0.28f, 0.36f};
    for (int i = -14; i <= 14; i += 2) {
        pushSeg({static_cast<float>(i), gy, -12.0f}, {static_cast<float>(i), gy, 24.0f}, gcol, gcol, 0, 1, 0);
    }
    for (int k = -12; k <= 24; k += 2) {
        pushSeg({-14.0f, gy, static_cast<float>(k)}, {14.0f, gy, static_cast<float>(k)}, gcol, gcol, 0, 1, 0);
    }
    // World X/Y/Z axis triad anchored cleanly at the lower-left bound corner
    Vec3 ax0{scene.bounds_min.x - 2.2f, gy + 0.05f, scene.bounds_min.z - 2.2f};
    pushSeg(ax0, ax0 + Vec3{4.2f, 0, 0}, {0.96f, 0.36f, 0.38f, 0.92f}, {0.96f, 0.36f, 0.38f, 0.92f}, 0, 1, 0);
    pushSeg(ax0, ax0 + Vec3{0, 4.2f, 0}, {0.30f, 0.94f, 0.56f, 0.92f}, {0.30f, 0.94f, 0.56f, 0.92f}, 0, 1, 0);
    pushSeg(ax0, ax0 + Vec3{0, 0, 4.2f}, {0.36f, 0.72f, 0.98f, 0.92f}, {0.36f, 0.72f, 0.98f, 0.92f}, 0, 1, 0);

    // 2. Tessellate all topological edges, multi-fiber curves, conflicts, and residual arrows
    const int kSegs = 12;
    for (const auto& e : scene.edges) {
        Vec3 prev = e.p0;
        Vec4 prev_c = e.color0;
        float prev_u = 0.0f;
        for (int s = 1; s <= kSegs; ++s) {
            float u = static_cast<float>(s) / kSegs;
            float omt = 1.0f - u;
            Vec3 cur = e.p0 * (omt * omt) + e.ctrl * (2.0f * omt * u) + e.p1 * (u * u);
            Vec4 cur_c = lerp(e.color0, e.color1, u);
            pushSeg(prev, cur, prev_c, cur_c, prev_u, u, static_cast<float>(e.style));
            prev = cur;
            prev_c = cur_c;
            prev_u = u;
        }
        // Arrowhead chevron for residual extrusion vectors (style == 3)
        if (e.style == 3) {
            Vec3 dir = normalize(e.p1 - e.ctrl);
            Vec3 side = cross(dir, Vec3{0, 1, 0});
            if (length(side) < 1e-4f) side = Vec3{1, 0, 0};
            side = normalize(side);
            Vec3 back = e.p1 - dir * 0.24f;
            pushSeg(e.p1, back + side * 0.12f, e.color1, e.color1, 0.9f, 1.0f, 0.0f);
            pushSeg(e.p1, back - side * 0.12f, e.color1, e.color1, 0.9f, 1.0f, 0.0f);
        }
    }

    // Space plate borders into the same line buffer
    std::vector<PlaneVertex> pverts;
    pverts.reserve(scene.planes.size() * 6);
    for (const auto& pl : scene.planes) {
        Vec3 c0 = pl.center - pl.half_u - pl.half_v;
        Vec3 c1 = pl.center + pl.half_u - pl.half_v;
        Vec3 c2 = pl.center + pl.half_u + pl.half_v;
        Vec3 c3 = pl.center - pl.half_u + pl.half_v;
        auto pv = [&](const Vec3& p) {
            pverts.push_back({p.x, p.y, p.z, pl.fill_color.x, pl.fill_color.y, pl.fill_color.z, pl.fill_color.w});
        };
        pv(c0); pv(c1); pv(c2);
        pv(c0); pv(c2); pv(c3);
        pushSeg(c0, c1, pl.border_color, pl.border_color, 0, 1, 0);
        pushSeg(c1, c2, pl.border_color, pl.border_color, 0, 1, 0);
        pushSeg(c2, c3, pl.border_color, pl.border_color, 0, 1, 0);
        pushSeg(c3, c0, pl.border_color, pl.border_color, 0, 1, 0);
    }

    // Draw opaque/solid instanced 3D nodes first for clean depth ordering!
    std::vector<InstanceData> buckets[4];
    for (const auto& n : scene.nodes) {
        int g = std::clamp(n.glyph, 0, 3);
        buckets[g].push_back({n.pos.x, n.pos.y, n.pos.z, n.radius,
                              n.color.x, n.color.y, n.color.z, n.color.w,
                              n.selected ? 1.0f : 0.0f, n.is_ghost ? 1.0f : 0.0f, 0.0f, 0.0f});
    }

    glUseProgram(node_prog_);
    glUniformMatrix4fv(glGetUniformLocation(node_prog_, "uVP"), 1, GL_FALSE, vp.m);
    glUniform3f(glGetUniformLocation(node_prog_, "uEye"), eye.x, eye.y, eye.z);
    glUniform1f(glGetUniformLocation(node_prog_, "uTime"), anim_time);

    for (int g = 0; g < 4; ++g) {
        if (buckets[g].empty()) continue;
        glBindVertexArray(glyphs_[g].vao);
        glBindBuffer(GL_ARRAY_BUFFER, glyphs_[g].inst_vbo);
        glBufferData(GL_ARRAY_BUFFER, static_cast<GLsizeiptr>(buckets[g].size() * sizeof(InstanceData)),
                     buckets[g].data(), GL_STREAM_DRAW);
        glDrawElementsInstanced(GL_TRIANGLES, glyphs_[g].index_count, GL_UNSIGNED_INT, nullptr,
                                static_cast<GLsizei>(buckets[g].size()));
    }
    glBindVertexArray(0);

    // Draw translucent Space plates (depth write off so nodes & edges behind stay luminous)
    glDepthMask(GL_FALSE);
    if (!pverts.empty()) {
        glUseProgram(plane_prog_);
        glUniformMatrix4fv(glGetUniformLocation(plane_prog_, "uVP"), 1, GL_FALSE, vp.m);
        glBindVertexArray(plane_vao_);
        glBindBuffer(GL_ARRAY_BUFFER, plane_vbo_);
        glBufferData(GL_ARRAY_BUFFER, static_cast<GLsizeiptr>(pverts.size() * sizeof(PlaneVertex)),
                     pverts.data(), GL_STREAM_DRAW);
        glDrawArrays(GL_TRIANGLES, 0, static_cast<GLsizei>(pverts.size()));
    }

    // Draw edges & borders
    if (!lines.empty()) {
        glUseProgram(line_prog_);
        glUniformMatrix4fv(glGetUniformLocation(line_prog_, "uVP"), 1, GL_FALSE, vp.m);
        glUniform1f(glGetUniformLocation(line_prog_, "uTime"), anim_time);
        glLineWidth(1.6f);
        glBindVertexArray(line_vao_);
        glBindBuffer(GL_ARRAY_BUFFER, line_vbo_);
        glBufferData(GL_ARRAY_BUFFER, static_cast<GLsizeiptr>(lines.size() * sizeof(LineVertex)),
                     lines.data(), GL_STREAM_DRAW);
        glDrawArrays(GL_LINES, 0, static_cast<GLsizei>(lines.size()));
    }
    glBindVertexArray(0);
    glDepthMask(GL_TRUE);
}

} // namespace v2viz
