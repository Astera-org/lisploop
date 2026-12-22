#include "ui.hpp"
#include <ft2build.h>
#include FT_FREETYPE_H
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <sstream>

namespace v2viz {

static GLuint compileHudShader(GLenum type, const char* src) {
    GLuint s = glCreateShader(type);
    glShaderSource(s, 1, &src, nullptr);
    glCompileShader(s);
    GLint ok = 0;
    glGetShaderiv(s, GL_COMPILE_STATUS, &ok);
    if (!ok) {
        char log[512];
        glGetShaderInfoLog(s, sizeof(log), nullptr, log);
        std::fprintf(stderr, "[ui] shader error: %s\n", log);
        return 0;
    }
    return s;
}

static GLuint linkHudProg(const char* vs, const char* fs) {
    GLuint a = compileHudShader(GL_VERTEX_SHADER, vs);
    GLuint b = compileHudShader(GL_FRAGMENT_SHADER, fs);
    if (!a || !b) return 0;
    GLuint p = glCreateProgram();
    glAttachShader(p, a);
    glAttachShader(p, b);
    glLinkProgram(p);
    glDeleteShader(a);
    glDeleteShader(b);
    return p;
}

static const char* kRectVS = R"GLSL(
#version 450 core
layout(location=0) in vec2 aPos;
layout(location=1) in vec4 aCol;
uniform vec2 uScreen;
out vec4 vCol;
void main() {
    vec2 ndc = vec2((aPos.x / uScreen.x) * 2.0 - 1.0, 1.0 - (aPos.y / uScreen.y) * 2.0);
    vCol = aCol;
    gl_Position = vec4(ndc, 0.0, 1.0);
}
)GLSL";

static const char* kRectFS = R"GLSL(
#version 450 core
in vec4 vCol;
out vec4 FragColor;
void main() { FragColor = vCol; }
)GLSL";

static const char* kTextVS = R"GLSL(
#version 450 core
layout(location=0) in vec2 aPos;
layout(location=1) in vec2 aUV;
layout(location=2) in vec4 aCol;
uniform vec2 uScreen;
out vec2 vUV;
out vec4 vCol;
void main() {
    vec2 ndc = vec2((aPos.x / uScreen.x) * 2.0 - 1.0, 1.0 - (aPos.y / uScreen.y) * 2.0);
    vUV = aUV;
    vCol = aCol;
    gl_Position = vec4(ndc, 0.0, 1.0);
}
)GLSL";

static const char* kTextFS = R"GLSL(
#version 450 core
in vec2 vUV;
in vec4 vCol;
uniform sampler2D uFont;
out vec4 FragColor;
void main() {
    float a = texture(uFont, vUV).r;
    FragColor = vec4(vCol.rgb, vCol.a * a);
}
)GLSL";

bool HUDRenderer::loadFontAtlas() {
    FT_Library ft = nullptr;
    if (FT_Init_FreeType(&ft)) return false;

    const char* candidates[] = {
        "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
        "/usr/share/fonts/truetype/noto/NotoSansMono-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "/usr/share/fonts/truetype/paratype/PTM55F.ttf",
    };
    FT_Face face = nullptr;
    for (const char* path : candidates) {
        if (FT_New_Face(ft, path, 0, &face) == 0) break;
    }
    if (!face) { FT_Done_FreeType(ft); return false; }

    // Rasterize glyphs at native physical pixel size for razor-sharp 4K/HiDPI typography.
    font_px_ = std::max(9.0f, std::round(15.0f * dpi_scale_));
    int mult = std::clamp(static_cast<int>(std::ceil(dpi_scale_ * 1.15f)), 1, 8);
    atlas_w_ = 512 * mult;
    atlas_h_ = 256 * mult;
    int pad = std::max(2, static_cast<int>(std::ceil(2.0f * dpi_scale_)));

    std::fill(std::begin(glyphs_), std::end(glyphs_), GlyphInfo{});
    FT_Set_Pixel_Sizes(face, 0, static_cast<FT_UInt>(font_px_));
    std::vector<uint8_t> atlas(atlas_w_ * atlas_h_, 0);
    int pen_x = pad, pen_y = pad, row_h = 0;

    for (int ch = 32; ch < 127; ++ch) {
        if (FT_Load_Char(face, static_cast<FT_ULong>(ch), FT_LOAD_RENDER)) continue;
        FT_GlyphSlot g = face->glyph;
        int gw = static_cast<int>(g->bitmap.width);
        int gh = static_cast<int>(g->bitmap.rows);
        if (pen_x + gw + pad >= atlas_w_) {
            pen_x = pad;
            pen_y += row_h + pad;
            row_h = 0;
        }
        if (pen_y + gh + pad >= atlas_h_) break;
        for (int r = 0; r < gh; ++r) {
            for (int c = 0; c < gw; ++c) {
                atlas[(pen_y + r) * atlas_w_ + (pen_x + c)] = g->bitmap.buffer[r * g->bitmap.pitch + c];
            }
        }
        GlyphInfo& gi = glyphs_[ch];
        gi.u0 = static_cast<float>(pen_x) / atlas_w_;
        gi.v0 = static_cast<float>(pen_y) / atlas_h_;
        gi.u1 = static_cast<float>(pen_x + gw) / atlas_w_;
        gi.v1 = static_cast<float>(pen_y + gh) / atlas_h_;
        gi.w = static_cast<float>(gw);
        gi.h = static_cast<float>(gh);
        gi.bx = static_cast<float>(g->bitmap_left);
        gi.by = static_cast<float>(g->bitmap_top);
        gi.adv = static_cast<float>(g->advance.x >> 6);

        pen_x += gw + pad;
        row_h = std::max(row_h, gh);
    }

    if (font_tex_) {
        glDeleteTextures(1, &font_tex_);
        font_tex_ = 0;
    }
    glGenTextures(1, &font_tex_);
    glBindTexture(GL_TEXTURE_2D, font_tex_);
    glPixelStorei(GL_UNPACK_ALIGNMENT, 1);
    glTexImage2D(GL_TEXTURE_2D, 0, GL_R8, atlas_w_, atlas_h_, 0, GL_RED, GL_UNSIGNED_BYTE, atlas.data());
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MAG_FILTER, GL_LINEAR);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_S, GL_CLAMP_TO_EDGE);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_WRAP_T, GL_CLAMP_TO_EDGE);
    glBindTexture(GL_TEXTURE_2D, 0);

    FT_Done_Face(face);
    FT_Done_FreeType(ft);
    return true;
}

bool HUDRenderer::init(float dpi_scale) {
    dpi_scale_ = std::clamp(dpi_scale, 0.6f, 5.0f);
    rect_prog_ = linkHudProg(kRectVS, kRectFS);
    text_prog_ = linkHudProg(kTextVS, kTextFS);
    if (!rect_prog_ || !text_prog_) return false;
    glGenVertexArrays(1, &vao_);
    glGenBuffers(1, &vbo_);
    return loadFontAtlas();
}

bool HUDRenderer::setDpiScale(float dpi_scale) {
    float clamped = std::clamp(dpi_scale, 0.6f, 5.0f);
    if (std::abs(clamped - dpi_scale_) < 0.01f && font_tex_ != 0) return true;
    dpi_scale_ = clamped;
    return loadFontAtlas();
}

void HUDRenderer::shutdown() {
    if (rect_prog_) glDeleteProgram(rect_prog_);
    if (text_prog_) glDeleteProgram(text_prog_);
    if (font_tex_) glDeleteTextures(1, &font_tex_);
    if (vao_) glDeleteVertexArrays(1, &vao_);
    if (vbo_) glDeleteBuffers(1, &vbo_);
}

void HUDRenderer::pushRect(float x, float y, float w, float h, const Vec4& c) {
    rect_buf_.push_back({x, y, c.x, c.y, c.z, c.w});
    rect_buf_.push_back({x + w, y, c.x, c.y, c.z, c.w});
    rect_buf_.push_back({x + w, y + h, c.x, c.y, c.z, c.w});
    rect_buf_.push_back({x, y, c.x, c.y, c.z, c.w});
    rect_buf_.push_back({x + w, y + h, c.x, c.y, c.z, c.w});
    rect_buf_.push_back({x, y + h, c.x, c.y, c.z, c.w});
}

void HUDRenderer::pushBorder(float x, float y, float w, float h, float t, const Vec4& c) {
    pushRect(x, y, w, t, c);
    pushRect(x, y + h - t, w, t, c);
    pushRect(x, y, t, h, c);
    pushRect(x + w - t, y, t, h, c);
}

float HUDRenderer::measureText(const std::string& s, float scale) const {
    float x = 0.0f;
    for (unsigned char ch : s) {
        if (ch >= 32 && ch < 127) x += glyphs_[ch].adv * scale;
    }
    return x;
}

void HUDRenderer::pushText(float x, float y, const std::string& s, const Vec4& c, float scale) {
    float cx = x;
    float base_y = y + font_px_ * 0.85f * scale;
    for (unsigned char ch : s) {
        if (ch < 32 || ch >= 127) continue;
        const GlyphInfo& g = glyphs_[ch];
        if (g.w > 0 && g.h > 0) {
            float x0 = std::floor(cx + g.bx * scale);
            float y0 = std::floor(base_y - g.by * scale);
            float x1 = x0 + g.w * scale;
            float y1 = y0 + g.h * scale;
            text_buf_.push_back({x0, y0, g.u0, g.v0, c.x, c.y, c.z, c.w});
            text_buf_.push_back({x1, y0, g.u1, g.v0, c.x, c.y, c.z, c.w});
            text_buf_.push_back({x1, y1, g.u1, g.v1, c.x, c.y, c.z, c.w});
            text_buf_.push_back({x0, y0, g.u0, g.v0, c.x, c.y, c.z, c.w});
            text_buf_.push_back({x1, y1, g.u1, g.v1, c.x, c.y, c.z, c.w});
            text_buf_.push_back({x0, y1, g.u0, g.v1, c.x, c.y, c.z, c.w});
        }
        cx += g.adv * scale;
    }
}

static bool hitRect(float mx, float my, float x, float y, float w, float h) {
    return mx >= x && mx <= x + w && my >= y && my <= y + h;
}

// Light Mode interactive button with DPI-scaled borders and high-contrast ink label.
bool HUDRenderer::button(float x, float y, float w, float h, const std::string& lbl,
                         bool active, const UIInput& in, const Vec4& accent) {
    bool hov = hitRect(in.mx, in.my, x, y, w, h);
    Vec4 bg = active ? Vec4{0.94f * 0.78f + accent.x * 0.22f,
                            0.96f * 0.78f + accent.y * 0.22f,
                            0.99f * 0.78f + accent.z * 0.22f, 0.98f}
                     : (hov ? Vec4{0.88f, 0.93f, 0.99f, 0.98f}
                            : Vec4{0.992f, 0.995f, 1.0f, 0.96f});
    Vec4 bd = active ? Vec4{accent.x, accent.y, accent.z, 0.96f}
                     : (hov ? Vec4{0.24f, 0.48f, 0.82f, 0.92f}
                            : Vec4{0.68f, 0.74f, 0.83f, 0.92f});
    float bt = std::max(1.0f, std::round((active ? 1.6f : 1.0f) * dpi_scale_));
    pushRect(x, y, w, h, bg);
    pushBorder(x, y, w, h, bt, bd);
    float tw = measureText(lbl, 0.86f);
    Vec4 fg = active ? Vec4{0.05f, 0.11f, 0.22f, 1.0f} : Vec4{0.16f, 0.21f, 0.30f, 1.0f};
    pushText(x + std::max(5.0f * dpi_scale_, (w - tw) * 0.5f),
             y + (h - font_px_ * 0.86f) * 0.5f, lbl, fg, 0.86f);
    return hov && in.mouse_clicked;
}

void HUDRenderer::flush() {
    glDisable(GL_DEPTH_TEST);
    glEnable(GL_BLEND);
    glBlendFuncSeparate(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA, GL_ONE, GL_ONE_MINUS_SRC_ALPHA);

    glBindVertexArray(vao_);
    glBindBuffer(GL_ARRAY_BUFFER, vbo_);

    if (!rect_buf_.empty()) {
        glUseProgram(rect_prog_);
        glUniform2f(glGetUniformLocation(rect_prog_, "uScreen"), static_cast<float>(fb_w_), static_cast<float>(fb_h_));
        glBufferData(GL_ARRAY_BUFFER, static_cast<GLsizeiptr>(rect_buf_.size() * sizeof(RectVert)),
                     rect_buf_.data(), GL_STREAM_DRAW);
        glEnableVertexAttribArray(0);
        glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(RectVert), (void*)0);
        glEnableVertexAttribArray(1);
        glVertexAttribPointer(1, 4, GL_FLOAT, GL_FALSE, sizeof(RectVert), (void*)(2 * sizeof(float)));
        glDisableVertexAttribArray(2);
        glDrawArrays(GL_TRIANGLES, 0, static_cast<GLsizei>(rect_buf_.size()));
    }

    if (!text_buf_.empty()) {
        glUseProgram(text_prog_);
        glUniform2f(glGetUniformLocation(text_prog_, "uScreen"), static_cast<float>(fb_w_), static_cast<float>(fb_h_));
        glActiveTexture(GL_TEXTURE0);
        glBindTexture(GL_TEXTURE_2D, font_tex_);
        glUniform1i(glGetUniformLocation(text_prog_, "uFont"), 0);
        glBufferData(GL_ARRAY_BUFFER, static_cast<GLsizeiptr>(text_buf_.size() * sizeof(TextVert)),
                     text_buf_.data(), GL_STREAM_DRAW);
        glEnableVertexAttribArray(0);
        glVertexAttribPointer(0, 2, GL_FLOAT, GL_FALSE, sizeof(TextVert), (void*)0);
        glEnableVertexAttribArray(1);
        glVertexAttribPointer(1, 2, GL_FLOAT, GL_FALSE, sizeof(TextVert), (void*)(2 * sizeof(float)));
        glEnableVertexAttribArray(2);
        glVertexAttribPointer(2, 4, GL_FLOAT, GL_FALSE, sizeof(TextVert), (void*)(4 * sizeof(float)));
        glDrawArrays(GL_TRIANGLES, 0, static_cast<GLsizei>(text_buf_.size()));
        glBindTexture(GL_TEXTURE_2D, 0);
    }

    glBindVertexArray(0);
    glEnable(GL_DEPTH_TEST);
    rect_buf_.clear();
    text_buf_.clear();
}

static std::string fmtCells(int64_t n) {
    char buf[64];
    if (n >= 1000000) std::snprintf(buf, sizeof(buf), "%.2fM", static_cast<double>(n) / 1e6);
    else if (n >= 1000) std::snprintf(buf, sizeof(buf), "%.1fk", static_cast<double>(n) / 1e3);
    else std::snprintf(buf, sizeof(buf), "%lld", static_cast<long long>(n));
    return buf;
}

static std::string truncStr(const std::string& s, size_t max_len) {
    if (s.size() <= max_len) return s;
    return s.substr(0, max_len - 3) + "...";
}

bool HUDRenderer::renderHUD(const TraceData& trace, const TraceData* ghost,
                            const SceneGeometry& scene, const OrbitCamera& cam,
                            LayoutOptions& opts, UIState& ui, const UIInput& in,
                            int trace_idx, int total_traces) {
    fb_w_ = in.win_w;
    fb_h_ = in.win_h;
    rect_buf_.clear();
    text_buf_.clear();
    bool consumed = false;

    const float W = static_cast<float>(fb_w_);
    const float H = static_cast<float>(fb_h_);
    const float S = dpi_scale_;
    const float B = std::max(1.0f, std::round(1.0f * S));

    // Light Mode semantic UI palette
    const Vec4 kBarBg{0.942f, 0.950f, 0.966f, 0.96f};
    const Vec4 kPanelBg{0.952f, 0.959f, 0.973f, 0.94f};
    const Vec4 kBorder{0.69f, 0.75f, 0.83f, 0.95f};
    const Vec4 kDivider{0.75f, 0.80f, 0.87f, 0.90f};
    const Vec4 kHeaderInk{0.08f, 0.34f, 0.72f, 1.0f};
    const Vec4 kTextMain{0.08f, 0.11f, 0.17f, 1.0f};
    const Vec4 kTextSub{0.26f, 0.33f, 0.44f, 1.0f};
    const Vec4 kTextMuted{0.46f, 0.52f, 0.62f, 0.92f};
    const Vec4 kEmeraldInk{0.05f, 0.56f, 0.28f, 1.0f};
    const Vec4 kAmberInk{0.72f, 0.42f, 0.04f, 1.0f};

    const float top_h = 46.0f * S;
    const float bot_h = 78.0f * S;
    const float left_w = 228.0f * S;
    const float right_w = 346.0f * S;

    // 0. 3D Projected Callout Labels (non-overlapping screen-space de-cluttered pass)
    if (opts.show_labels) {
        float min_lx = ui.show_left_panel ? (left_w + 18.0f * S) : (14.0f * S);
        float max_lx = ui.show_right_panel ? (W - right_w - 22.0f * S) : (W - 14.0f * S);
        float min_ly = top_h + 8.0f * S;
        float max_ly = H - bot_h - 14.0f * S;

        struct Box2D { float x0, y0, x1, y1; };
        std::vector<Box2D> placed;
        placed.reserve(30);
        auto overlaps = [&](float x0, float y0, float x1, float y1) {
            for (const auto& b : placed) {
                if (x0 < b.x1 && x1 > b.x0 && y0 < b.y1 && y1 > b.y0) return true;
            }
            return false;
        };

        int drawn = 0;
        for (const auto& n : scene.nodes) {
            if (!n.show_label || n.label.empty() || n.is_ghost || drawn >= 26) continue;
            Vec2 px; float depth = 0.0f;
            if (!cam.project(n.pos + Vec3{0.0f, n.radius + 0.16f, 0.0f}, W, H, px, depth)) continue;
            std::string lbl = truncStr(n.label, 38);
            float tw = measureText(lbl, 0.78f);
            float bx0 = px.x - 4.0f * S;
            float by0 = px.y - 13.0f * S;
            float bw0 = tw + 8.0f * S;
            float bh0 = 16.5f * S;
            if (bx0 < min_lx || bx0 + bw0 > max_lx || by0 < min_ly || by0 + bh0 > max_ly) continue;
            if (overlaps(bx0 - 2.0f * S, by0 - 2.0f * S, bx0 + bw0 + 2.0f * S, by0 + bh0 + 2.0f * S)) continue;

            placed.push_back({bx0, by0, bx0 + bw0, by0 + bh0});
            pushRect(bx0, by0, bw0, bh0, {0.988f, 0.992f, 0.998f, 0.92f});
            pushBorder(bx0, by0, bw0, bh0, B, {n.color.x, n.color.y, n.color.z, 0.80f});
            pushText(px.x, by0 + 1.5f * S, lbl, kTextMain, 0.78f);
            ++drawn;
        }

        // World X/Y/Z axis triad tags (matching foreground-left grid corner & de-overlapped)
        float gy = std::min(-4.6f, scene.bounds_min.y - 1.2f);
        int gx0 = std::clamp(static_cast<int>(std::floor((scene.bounds_min.x - 4.0f) * 0.5f)) * 2, -48, -10);
        int gz1 = std::clamp(static_cast<int>(std::ceil((scene.bounds_max.z + 4.0f) * 0.5f)) * 2, 12, 56);
        Vec3 ax0{static_cast<float>(gx0), gy + 0.05f, static_cast<float>(gz1) - 4.2f};
        auto axisTag = [&](const Vec3& p, const std::string& lbl, const Vec4& col) {
            Vec2 px; float d = 0;
            if (cam.project(p, W, H, px, d)) {
                float tw = measureText(lbl, 0.80f);
                float bx0 = px.x + 2.0f * S, by0 = px.y - 9.0f * S, bw0 = tw + 7.0f * S, bh0 = 16.0f * S;
                if (bx0 > min_lx && bx0 + bw0 < max_lx && by0 > min_ly && by0 + bh0 < max_ly &&
                    !overlaps(bx0 - 2.0f * S, by0 - 2.0f * S, bx0 + bw0 + 2.0f * S, by0 + bh0 + 2.0f * S)) {
                    placed.push_back({bx0, by0, bx0 + bw0, by0 + bh0});
                    pushRect(bx0, by0, bw0, bh0, {0.985f, 0.990f, 0.998f, 0.92f});
                    pushBorder(bx0, by0, bw0, bh0, B, {col.x, col.y, col.z, 0.68f});
                    pushText(bx0 + 3.5f * S, by0 + 1.5f * S, lbl, col, 0.80f);
                }
            }
        };
        axisTag(ax0 + Vec3{4.4f, 0, 0}, "X: " + scene.x_axis_label, {0.78f, 0.14f, 0.18f, 1.0f});
        axisTag(ax0 + Vec3{0, 4.4f, 0}, "Y: " + scene.y_axis_label, {0.06f, 0.54f, 0.28f, 1.0f});
        axisTag(ax0 + Vec3{0, 0, 4.4f}, "Z: " + scene.z_axis_label, {0.08f, 0.36f, 0.80f, 1.0f});
    }

    // 1. Top Header Bar
    pushRect(0, 0, W, top_h, kBarBg);
    pushRect(0, top_h - B, W, B, kBorder);
    if (hitRect(in.mx, in.my, 0, 0, W, top_h) && (in.mouse_clicked || in.mouse_held)) consumed = true;

    std::string title = "v2viz | " + (trace.task.dataset.empty() ? "task" : trace.task.dataset) +
                        "/" + trace.task.name;
    pushText(12.0f * S, 6.0f * S, title, kTextMain, 1.00f);

    bool is_solved = (trace.outcome.status == "solved" || trace.outcome.status == "solved-with-residual");
    Vec4 badge_col = is_solved ? kEmeraldInk : Vec4{0.82f, 0.26f, 0.12f, 1.0f};
    std::string badge = (trace.outcome.status.empty() ? "RUNNING" : trace.outcome.status) +
                        "  " + fmtCells(trace.outcome.work) + " cells";
    if (trace.outcome.held_out_total > 0 && trace.outcome.held_out_score >= 0) {
        badge += "  held " + std::to_string(trace.outcome.held_out_score) + "/" +
                 std::to_string(trace.outcome.held_out_total);
    }
    pushText(12.0f * S, 25.0f * S, badge, badge_col, 0.82f);

    // Preset selector buttons across center of top bar (adaptively sized so they never collide with right bar)
    float left_title_end = 312.0f * S;
    float right_ctrl_start = W - 266.0f * S;
    float avail_presets = std::max(460.0f * S, right_ctrl_start - left_title_end - 8.0f * S);
    float pbtn_step = std::min(118.0f * S, avail_presets / 6.0f);
    float pbtn_w = pbtn_step - 4.0f * S;
    float px_btn = left_title_end;
    const char* short_presets[6] = {"[1] Spacetime", "[2] Ring+Hora", "[3] 2D Grid",
                                    "[4] Phase/Law", "[5] Bank+DAG", "[6] Fibers"};
    for (int i = 0; i < 6; ++i) {
        bool act = (static_cast<int>(opts.preset) == i);
        if (button(px_btn, 9.0f * S, pbtn_w, 28.0f * S, short_presets[i], act, in)) {
            opts.preset = static_cast<ViewPreset>(i);
            opts.axis_x = opts.axis_y = opts.axis_z = AxisDim::PresetAuto;
            consumed = true;
        }
        px_btn += pbtn_step;
    }

    // Trace switcher & panel toggles on top right
    float rx = W - 260.0f * S;
    if (total_traces > 1) {
        if (button(rx, 9.0f * S, 32.0f * S, 28.0f * S, "<", false, in)) { ui.req_switch_trace_delta = -1; consumed = true; }
        std::string tcnt = std::to_string(trace_idx + 1) + "/" + std::to_string(total_traces);
        pushText(rx + 38.0f * S, 15.0f * S, tcnt, kTextSub, 0.86f);
        if (button(rx + 84.0f * S, 9.0f * S, 32.0f * S, 28.0f * S, ">", false, in)) { ui.req_switch_trace_delta = 1; consumed = true; }
    }
    if (button(W - 134.0f * S, 9.0f * S, 60.0f * S, 28.0f * S, "Deck", ui.show_left_panel, in)) {
        ui.show_left_panel = !ui.show_left_panel; consumed = true;
    }
    if (button(W - 70.0f * S, 9.0f * S, 62.0f * S, 28.0f * S, "Insp", ui.show_right_panel, in)) {
        ui.show_right_panel = !ui.show_right_panel; consumed = true;
    }

    // 2. Left Dimension Deck & Layer Panel
    if (ui.show_left_panel) {
        const float lx = 10.0f * S, ly = top_h + 10.0f * S, lw = left_w, lh = H - top_h - bot_h - 20.0f * S;
        pushRect(lx, ly, lw, lh, kPanelBg);
        pushBorder(lx, ly, lw, lh, B, kBorder);
        if (hitRect(in.mx, in.my, lx, ly, lw, lh) && (in.mouse_clicked || in.mouse_held)) consumed = true;

        float cy = ly + 10.0f * S;
        pushText(lx + 10.0f * S, cy, "DIMENSION DECK", kHeaderInk, 0.90f);
        cy += 22.0f * S;

        auto cycleDim = [&](const char* lbl, AxisDim& dim, const Vec4& acc) {
            std::string txt = std::string(lbl) + ": " + axisDimName(dim);
            if (button(lx + 10.0f * S, cy, lw - 20.0f * S, 24.0f * S, txt, dim != AxisDim::PresetAuto, in, acc)) {
                dim = static_cast<AxisDim>((static_cast<int>(dim) + 1) % static_cast<int>(AxisDim::Count));
                consumed = true;
            }
            cy += 28.0f * S;
        };
        cycleDim("X Axis", opts.axis_x, {0.82f, 0.16f, 0.20f, 1.0f});
        cycleDim("Y Axis", opts.axis_y, {0.08f, 0.58f, 0.30f, 1.0f});
        cycleDim("Z Axis", opts.axis_z, {0.10f, 0.42f, 0.84f, 1.0f});
        {
            std::string ctxt = std::string("Color: ") + colorModeName(opts.color_mode);
            if (button(lx + 10.0f * S, cy, lw - 20.0f * S, 24.0f * S, ctxt, opts.color_mode != ColorMode::Semantic, in,
                       {0.82f, 0.50f, 0.06f, 1.0f})) {
                opts.color_mode = static_cast<ColorMode>((static_cast<int>(opts.color_mode) + 1) % static_cast<int>(ColorMode::Count));
                consumed = true;
            }
            cy += 32.0f * S;
        }

        pushText(lx + 10.0f * S, cy, "TOPOLOGICAL LAYERS", kHeaderInk, 0.88f);
        cy += 20.0f * S;
        auto togglePair = [&](const char* l1, bool& b1, const char* l2, bool& b2) {
            float bw = (lw - 26.0f * S) * 0.5f;
            if (button(lx + 10.0f * S, cy, bw, 23.0f * S, l1, b1, in)) { b1 = !b1; consumed = true; }
            if (button(lx + 16.0f * S + bw, cy, bw, 23.0f * S, l2, b2, in)) { b2 = !b2; consumed = true; }
            cy += 27.0f * S;
        };
        togglePair("Rows", opts.show_rows, "Classes", opts.show_classes);
        togglePair("Maps", opts.show_morphisms, "Fibers", opts.show_fibers);
        togglePair("Conflicts", opts.show_conflicts, "Residuals", opts.show_residuals);
        togglePair("Laws", opts.show_laws, "AST DAG", opts.show_ast_dag);
        togglePair("Labels", opts.show_labels, ghost ? "Ghost Diff" : "No Ghost", opts.show_ghost);

        cy += 6.0f * S;
        pushText(lx + 10.0f * S, cy, "CAMERA & DISPLAY", kHeaderInk, 0.88f);
        cy += 20.0f * S;
        float bw = (lw - 26.0f * S) * 0.5f;
        if (button(lx + 10.0f * S, cy, bw, 24.0f * S, "Fit (F)", false, in)) { ui.req_fit_cam = true; consumed = true; }
        if (button(lx + 16.0f * S + bw, cy, bw, 24.0f * S, "Reset (R)", false, in)) { ui.req_reset_cam = true; consumed = true; }
        cy += 28.0f * S;

        // Interactive DPI adjuster (- / + keys or buttons)
        {
            char dbuf[32];
            std::snprintf(dbuf, sizeof(dbuf), "DPI %.0f", ui.current_dpi);
            float btn_s = 36.0f * S;
            float mid_w = lw - 20.0f * S - 2.0f * btn_s;
            if (button(lx + 10.0f * S, cy, btn_s, 23.0f * S, "-", false, in)) { ui.req_dpi_delta = -1; consumed = true; }
            float tw = measureText(dbuf, 0.80f);
            pushText(lx + 10.0f * S + btn_s + (mid_w - tw) * 0.5f, cy + 4.0f * S, dbuf, kTextSub, 0.80f);
            if (button(lx + lw - 10.0f * S - btn_s, cy, btn_s, 23.0f * S, "+", false, in)) { ui.req_dpi_delta = 1; consumed = true; }
            cy += 30.0f * S;
        }

        // Live SBCL Sandbox / Ghost Re-Run controls
        pushText(lx + 10.0f * S, cy, ui.live_connected ? "LIVE SBCL (CONNECTED)" : "LIVE SBCL (OFFLINE)",
                 ui.live_connected ? kEmeraldInk : kTextMuted, 0.84f);
        cy += 20.0f * S;
        togglePair("Sym", ui.live_sym, "Laws", ui.live_laws);
        togglePair("Endomap", ui.live_endomaps, "Hora", ui.live_hora);
        if (ui.live_connected) {
            if (button(lx + 10.0f * S, cy, lw - 20.0f * S, 26.0f * S, "Run Ghost Diff", true, in, {0.58f, 0.16f, 0.78f, 1.0f})) {
                ui.req_live_ghost_run = true;
                consumed = true;
            }
            cy += 30.0f * S;
        }
        if (!ui.live_status.empty()) {
            pushText(lx + 10.0f * S, cy, truncStr(ui.live_status, 27), kTextSub, 0.76f);
            cy += 18.0f * S;
        }

        // Legend at bottom of left panel (only when vertical space permits cleanly)
        float leg_y = ly + lh - 96.0f * S;
        if (leg_y > cy + 6.0f * S) {
            pushRect(lx + 8.0f * S, leg_y - 6.0f * S, lw - 16.0f * S, B, kDivider);
            pushText(lx + 10.0f * S, leg_y,             "o Sphere   Row in Space", {0.10f, 0.42f, 0.82f, 1.0f}, 0.78f);
            pushText(lx + 10.0f * S, leg_y + 17.0f * S, "<> Diamond Bank Class",   {0.78f, 0.46f, 0.04f, 1.0f}, 0.78f);
            pushText(lx + 10.0f * S, leg_y + 34.0f * S, "[] Cube    Problem/Grid",  kEmeraldInk, 0.78f);
            pushText(lx + 10.0f * S, leg_y + 51.0f * S, "O Hex      Law/Hora/DAG",  {0.68f, 0.16f, 0.62f, 1.0f}, 0.78f);
            pushText(lx + 10.0f * S, leg_y + 68.0f * S, "Multi-Arc  |Fiber| > 1",   {0.06f, 0.54f, 0.66f, 1.0f}, 0.78f);
        }
    }

    // 3. Right Inspector Panel
    if (ui.show_right_panel) {
        const float rw = right_w, rx0 = W - rw - 10.0f * S, ry = top_h + 10.0f * S, rh = H - top_h - bot_h - 20.0f * S;
        pushRect(rx0, ry, rw, rh, kPanelBg);
        pushBorder(rx0, ry, rw, rh, B, kBorder);
        if (hitRect(in.mx, in.my, rx0, ry, rw, rh) && (in.mouse_clicked || in.mouse_held)) consumed = true;

        float cy = ry + 10.0f * S;
        pushText(rx0 + 10.0f * S, cy, "HYPERDOCTRINE INSPECTOR", kHeaderInk, 0.90f);
        cy += 20.0f * S;

        int64_t cur_l = trace.ledgerAtTime(ui.cur_t);
        int vis_sp = 0, vis_pr = 0, vis_mo = 0, vis_fb = 0;
        for (const auto& s : trace.spaces)    if (s.birth_t <= ui.cur_t) ++vis_sp;
        for (const auto& p : trace.problems)  if (p.birth_t <= ui.cur_t) ++vis_pr;
        for (const auto& m : trace.morphisms) if (m.birth_t <= ui.cur_t) ++vis_mo;
        for (const auto& f : trace.fibers)    if (f.birth_t <= ui.cur_t) ++vis_fb;

        char sbuf[160];
        std::snprintf(sbuf, sizeof(sbuf), "t=%d/%d  cells=%s  route=%s",
                      ui.cur_t, trace.max_t, fmtCells(cur_l).c_str(),
                      truncStr(trace.currentRouteAtTime(ui.cur_t), 12).c_str());
        pushText(rx0 + 10.0f * S, cy, sbuf, kTextMain, 0.80f);
        cy += 17.0f * S;
        std::snprintf(sbuf, sizeof(sbuf), "Spaces:%d  Probs:%d  Maps:%d  Fibers:%d",
                      vis_sp, vis_pr, vis_mo, vis_fb);
        pushText(rx0 + 10.0f * S, cy, sbuf, kTextSub, 0.80f);
        cy += 18.0f * S;

        if (ghost && opts.show_ghost) {
            std::snprintf(sbuf, sizeof(sbuf), "Ghost: %s (%s cells)",
                          ghost->outcome.status.c_str(), fmtCells(ghost->outcome.work).c_str());
            pushText(rx0 + 10.0f * S, cy, sbuf, {0.52f, 0.20f, 0.72f, 1.0f}, 0.80f);
            cy += 18.0f * S;
        }

        // Program / Made-from box
        pushRect(rx0 + 8.0f * S, cy, rw - 16.0f * S, B, kDivider);
        cy += 6.0f * S;
        if (!trace.task.made_from.empty()) {
            pushText(rx0 + 10.0f * S, cy, "Spec: " + truncStr(trace.task.made_from, 36), kTextSub, 0.78f);
            cy += 16.0f * S;
        }
        if (!trace.outcome.program.empty()) {
            pushText(rx0 + 10.0f * S, cy, "Program:", kEmeraldInk, 0.82f);
            cy += 16.0f * S;
            const std::string& prg = trace.outcome.program;
            for (size_t off = 0; off < prg.size() && off < 126; off += 42) {
                pushText(rx0 + 12.0f * S, cy, prg.substr(off, 42), kTextMain, 0.78f);
                cy += 15.0f * S;
            }
        }

        // Selected Entity Detail Box
        cy += 4.0f * S;
        pushRect(rx0 + 8.0f * S, cy, rw - 16.0f * S, B, kDivider);
        cy += 7.0f * S;
        pushText(rx0 + 10.0f * S, cy, "SELECTED NODE / PROBLEM", kAmberInk, 0.84f);
        cy += 18.0f * S;

        int inspect_pid = (opts.selected_problem_id >= 0) ? opts.selected_problem_id
                        : (!trace.problems.empty() ? trace.problems[0].id : -1);
        const ProblemRec* pr = (inspect_pid >= 0) ? trace.findProblem(inspect_pid) : nullptr;
        if (opts.selected_kind == EntityKind::BankClass && pr) {
            const BankSnapRec* snap = trace.latestBankSnapForProblem(pr->id, ui.cur_t);
            const ClassRec* hit = nullptr;
            if (snap) {
                for (const auto& c : snap->classes) if (c.cls_id == opts.selected_sub_idx) { hit = &c; break; }
            }
            if (hit) {
                pushText(rx0 + 10.0f * S, cy, "Class #" + std::to_string(hit->cls_id) + " (" + hit->type + ")",
                         kAmberInk, 0.82f); cy += 16.0f * S;
                pushText(rx0 + 10.0f * S, cy, truncStr(hit->term, 42), kTextMain, 0.80f); cy += 16.0f * S;
                std::snprintf(sbuf, sizeof(sbuf), "size=%.2f  diffs=%d  hora=%.1f bits",
                              hit->size, hit->diffs, hit->hora_bits);
                pushText(rx0 + 10.0f * S, cy, sbuf, kTextSub, 0.78f); cy += 16.0f * S;
                if (!hit->alternates.empty()) {
                    pushText(rx0 + 10.0f * S, cy, "Alt: " + truncStr(hit->alternates[0], 37),
                             {0.48f, 0.22f, 0.72f, 1.0f}, 0.78f); cy += 16.0f * S;
                }
            }
        } else if (opts.selected_kind == EntityKind::OpEvent && opts.selected_entity_id >= 0 &&
                   opts.selected_entity_id < static_cast<int>(trace.op_events.size())) {
            const auto& ev = trace.op_events[opts.selected_entity_id];
            pushText(rx0 + 10.0f * S, cy, "Event: " + ev.op + " @ t=" + std::to_string(ev.t),
                     opEventColor(ev.op), 0.82f); cy += 16.0f * S;
            if (!ev.lhs.empty()) {
                pushText(rx0 + 10.0f * S, cy, "LHS: " + truncStr(ev.lhs, 37), kAmberInk, 0.78f); cy += 15.0f * S;
                pushText(rx0 + 10.0f * S, cy, "RHS: " + truncStr(ev.rhs, 37), kEmeraldInk, 0.78f); cy += 15.0f * S;
            }
            if (!ev.term.empty()) {
                pushText(rx0 + 10.0f * S, cy, "Term: " + truncStr(ev.term, 36), kTextMain, 0.78f); cy += 15.0f * S;
            }
        } else if (pr) {
            pushText(rx0 + 10.0f * S, cy, "P" + std::to_string(pr->id) + ": " + pr->label + "  [" + pr->type + "]",
                     kHeaderInk, 0.82f); cy += 16.0f * S;
            std::snprintf(sbuf, sizeof(sbuf), "rows=%d  depth=%d/%d  base=%.1f bits",
                          pr->n, pr->depth, pr->tree_depth, pr->baseline);
            pushText(rx0 + 10.0f * S, cy, sbuf, kTextSub, 0.78f); cy += 16.0f * S;
            if (!pr->construct.empty()) {
                pushText(rx0 + 10.0f * S, cy, "C: " + truncStr(pr->construct, 39), kTextSub, 0.76f); cy += 15.0f * S;
            }
            if (!pr->solution.empty()) {
                pushText(rx0 + 10.0f * S, cy, "Sol: " + truncStr(pr->solution, 37), kEmeraldInk, 0.78f); cy += 15.0f * S;
            }
            if (const auto* snap = trace.latestBankSnapForProblem(pr->id, ui.cur_t)) {
                std::snprintf(sbuf, sizeof(sbuf), "Bank L%.0f: %d cls | %d coll | %d pruned",
                              snap->level_done, snap->n_classes, snap->n_collisions, snap->n_pruned);
                pushText(rx0 + 10.0f * S, cy, sbuf, kAmberInk, 0.78f); cy += 16.0f * S;
            }
            if (opts.selected_kind == EntityKind::SpaceRow && opts.selected_sub_idx >= 0) {
                int r = opts.selected_sub_idx;
                std::string rv = "Row " + std::to_string(r) + ": ";
                if (!pr->leaves.empty() && r < static_cast<int>(pr->leaves[0].col.strs.size()))
                    rv += pr->leaves[0].name + "=" + pr->leaves[0].col.strs[r];
                if (r < static_cast<int>(pr->target.strs.size()))
                    rv += " -> Y=" + pr->target.strs[r];
                pushText(rx0 + 10.0f * S, cy, truncStr(rv, 42), kTextMain, 0.78f); cy += 16.0f * S;
            }
        }

        // Catalog & Ledger Breakdown
        cy += 6.0f * S;
        pushRect(rx0 + 8.0f * S, cy, rw - 16.0f * S, B, kDivider);
        cy += 7.0f * S;
        pushText(rx0 + 10.0f * S, cy, "SYMMETRY ATLAS & LEDGER", kHeaderInk, 0.84f);
        cy += 17.0f * S;
        std::snprintf(sbuf, sizeof(sbuf), "KR:%zu  LawSolv:%d  Dual:%zu  QSol:%zu  Fib:%d",
                      trace.catalog.kr.size(), trace.catalog.n_law_solvers,
                      trace.catalog.dual_charts.size(), trace.catalog.qsolvers.size(),
                      trace.catalog.n_op_fibers);
        pushText(rx0 + 10.0f * S, cy, sbuf, kTextSub, 0.76f);
        cy += 18.0f * S;

        int64_t total_cat = 1;
        for (const auto& kv : trace.outcome.ledger_cats) total_cat += kv.second;
        int shown_cats = 0;
        for (const auto& kv : trace.outcome.ledger_cats) {
            if (shown_cats++ >= 5) break;
            float frac = static_cast<float>(kv.second) / static_cast<float>(total_cat);
            pushText(rx0 + 10.0f * S, cy, truncStr(kv.first, 11), kTextSub, 0.76f);
            float bx = rx0 + 104.0f * S, bw_bar = rw - 176.0f * S;
            pushRect(bx, cy + 3.0f * S, bw_bar, 9.0f * S, {0.85f, 0.88f, 0.93f, 0.96f});
            pushRect(bx, cy + 3.0f * S, bw_bar * frac, 9.0f * S, routeColor(kv.first));
            pushText(bx + bw_bar + 6.0f * S, cy, fmtCells(kv.second), kTextMain, 0.76f);
            cy += 16.0f * S;
        }

        // Clickable Major Structural Events Feed (jump straight to any event!)
        cy += 6.0f * S;
        pushRect(rx0 + 8.0f * S, cy, rw - 16.0f * S, B, kDivider);
        cy += 7.0f * S;
        pushText(rx0 + 10.0f * S, cy, "STRUCTURAL EVENTS (CLICK TO JUMP)", kHeaderInk, 0.82f);
        cy += 18.0f * S;

        std::vector<int> majors;
        for (int i = 0; i < static_cast<int>(trace.ticks.size()); ++i) {
            if (trace.ticks[i].major) majors.push_back(i);
        }
        float row_step = 18.0f * S;
        int max_rows = std::max(1, static_cast<int>((ry + rh - cy - 10.0f * S) / row_step));
        int start_m = std::max(0, static_cast<int>(majors.size()) - max_rows);
        for (int i = 0; i < static_cast<int>(majors.size()); ++i) {
            if (trace.ticks[majors[i]].t >= ui.cur_t) {
                start_m = std::max(0, i - max_rows / 2);
                break;
            }
        }
        for (int i = start_m; i < static_cast<int>(majors.size()) && (i - start_m) < max_rows; ++i) {
            const auto& tk = trace.ticks[majors[i]];
            bool is_now = (tk.t == ui.cur_t);
            bool hov = hitRect(in.mx, in.my, rx0 + 8.0f * S, cy - 1.0f * S, rw - 16.0f * S, 17.0f * S);
            if (is_now || hov) {
                pushRect(rx0 + 8.0f * S, cy - 1.0f * S, rw - 16.0f * S, 17.0f * S,
                         is_now ? Vec4{0.80f, 0.88f, 0.98f, 0.96f} : Vec4{0.88f, 0.92f, 0.98f, 0.92f});
            }
            pushRect(rx0 + 10.0f * S, cy + 3.0f * S, 6.0f * S, 9.0f * S, tk.color);
            std::snprintf(sbuf, sizeof(sbuf), "t=%-4d %-16s %s",
                          tk.t, truncStr(tk.label, 16).c_str(), fmtCells(tk.ledger).c_str());
            pushText(rx0 + 22.0f * S, cy, sbuf, tk.t <= ui.cur_t ? kTextMain : kTextMuted, 0.76f);
            if (hov && in.mouse_clicked) {
                ui.cur_t = tk.t;
                ui.cur_t_f = static_cast<float>(tk.t);
                ui.playing = false;
                if (tk.problem_id >= 0) {
                    opts.selected_problem_id = tk.problem_id;
                    opts.selected_kind = EntityKind::Problem;
                    opts.selected_entity_id = tk.problem_id;
                }
                consumed = true;
            }
            cy += row_step;
        }
    }

    // 4. Bottom Compute-Time / Lineage Timeline Scrubber Bar
    const float bh = bot_h, by = H - bh;
    pushRect(0, by, W, bh, kBarBg);
    pushRect(0, by, W, B, kBorder);
    if (hitRect(in.mx, in.my, 0, by, W, bh) && (in.mouse_clicked || in.mouse_held)) consumed = true;

    float bx = 12.0f * S, btop = by + 10.0f * S;
    if (button(bx, btop, 70.0f * S, 26.0f * S, ui.playing ? "Pause" : "Play", ui.playing, in, kEmeraldInk)) {
        ui.playing = !ui.playing;
        consumed = true;
    }
    bx += 76.0f * S;
    if (button(bx, btop, 38.0f * S, 26.0f * S, "-1", false, in)) {
        ui.playing = false; ui.cur_t = std::max(1, ui.cur_t - 1); ui.cur_t_f = static_cast<float>(ui.cur_t); consumed = true;
    }
    bx += 42.0f * S;
    if (button(bx, btop, 38.0f * S, 26.0f * S, "+1", false, in)) {
        ui.playing = false; ui.cur_t = std::min(trace.max_t, ui.cur_t + 1); ui.cur_t_f = static_cast<float>(ui.cur_t); consumed = true;
    }
    bx += 44.0f * S;
    if (button(bx, btop, 56.0f * S, 26.0f * S, "<< [", false, in)) {
        ui.playing = false;
        for (int i = static_cast<int>(trace.ticks.size()) - 1; i >= 0; --i) {
            if (trace.ticks[i].major && trace.ticks[i].t < ui.cur_t) {
                ui.cur_t = trace.ticks[i].t; ui.cur_t_f = static_cast<float>(ui.cur_t); break;
            }
        }
        consumed = true;
    }
    bx += 60.0f * S;
    if (button(bx, btop, 56.0f * S, 26.0f * S, "] >>", false, in)) {
        ui.playing = false;
        for (const auto& tk : trace.ticks) {
            if (tk.major && tk.t > ui.cur_t) {
                ui.cur_t = tk.t; ui.cur_t_f = static_cast<float>(ui.cur_t); break;
            }
        }
        consumed = true;
    }
    bx += 64.0f * S;
    char spdbuf[32];
    std::snprintf(spdbuf, sizeof(spdbuf), "%.1fx", ui.play_speed);
    if (button(bx, btop, 52.0f * S, 26.0f * S, spdbuf, false, in)) {
        ui.play_speed = (ui.play_speed >= 8.0f) ? 0.5f : ui.play_speed * 2.0f;
        consumed = true;
    }
    bx += 58.0f * S;

    // Scrubber Track with Colored Event Ticks
    float tx = 16.0f * S, ty = by + 44.0f * S, tw = W - 32.0f * S, th = 22.0f * S;
    pushRect(tx, ty, tw, th, {0.88f, 0.905f, 0.945f, 0.98f});
    pushBorder(tx, ty, tw, th, B, {0.64f, 0.71f, 0.81f, 0.95f});

    float frac = (trace.max_t > 1) ? static_cast<float>(ui.cur_t - 1) / static_cast<float>(trace.max_t - 1) : 1.0f;
    pushRect(tx + B, ty + B, (tw - 2.0f * B) * std::clamp(frac, 0.0f, 1.0f), th - 2.0f * B,
             {0.14f, 0.46f, 0.86f, 0.18f});

    for (const auto& tk : trace.ticks) {
        float tf = (trace.max_t > 1) ? static_cast<float>(tk.t - 1) / static_cast<float>(trace.max_t - 1) : 0.0f;
        float x = tx + 2.0f * S + tf * (tw - 4.0f * S);
        float h_tick = tk.major ? (th - 4.0f * S) : (th * 0.44f);
        float y_tick = ty + (th - h_tick) * 0.5f;
        pushRect(x, y_tick, (tk.major ? 2.5f : 1.3f) * S, h_tick,
                 {tk.color.x, tk.color.y, tk.color.z, tk.major ? 0.95f : 0.52f});
    }

    // Playhead handle (crisp dark navy bar)
    float hx = tx + std::clamp(frac, 0.0f, 1.0f) * tw;
    pushRect(hx - 2.6f * S, ty - 3.0f * S, 5.2f * S, th + 6.0f * S, {0.07f, 0.14f, 0.28f, 0.98f});

    // Scrubber mouse drag interaction
    if (in.mouse_clicked && hitRect(in.mx, in.my, tx - 4.0f * S, ty - 4.0f * S, tw + 8.0f * S, th + 8.0f * S)) {
        ui.scrubbing = true;
        ui.playing = false;
        consumed = true;
    }
    if (!in.mouse_held) ui.scrubbing = false;
    if (ui.scrubbing) {
        float f = std::clamp((in.mx - tx) / std::max(1.0f, tw), 0.0f, 1.0f);
        ui.cur_t = 1 + static_cast<int>(std::round(f * std::max(0, trace.max_t - 1)));
        ui.cur_t_f = static_cast<float>(ui.cur_t);
        consumed = true;
    }

    // Right-aligned key hints cleanly inside bottom bar
    const std::string hints = "Drag:Orbit  Shift/RMB:Pan  Wheel:Zoom  Click:Inspect  1-6:Presets  -/+:DPI  Space:Play";
    float hw = measureText(hints, 0.78f);
    if (W - hw - 16.0f * S > bx + 8.0f * S) {
        pushText(W - hw - 16.0f * S, btop + 5.0f * S, hints, kTextSub, 0.78f);
    }

    flush();
    return consumed;
}

} // namespace v2viz
