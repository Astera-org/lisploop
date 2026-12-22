#pragma once
#include "gl_loader.hpp"
#include "layout.hpp"
#include "math3d.hpp"
#include "trace.hpp"
#include <string>
#include <vector>

namespace v2viz {

struct UIInput {
    float mx = 0.0f, my = 0.0f;
    bool mouse_down = false;
    bool mouse_clicked = false; // rising edge
    bool mouse_held = false;
    int win_w = 1600, win_h = 960;
};

struct UIState {
    bool playing = false;
    float play_speed = 1.0f;
    float cur_t_f = 1.0f;
    int cur_t = 1;
    bool show_left_panel = true;
    bool show_right_panel = true;
    bool scrubbing = false;
    bool live_connected = false;
    std::string live_status;
    float current_dpi = 96.0f;

    // Interactive requests raised by HUD buttons (handled by main loop)
    bool req_reset_cam = false;
    bool req_fit_cam = false;
    int req_switch_trace_delta = 0; // -1 prev, +1 next
    int req_dpi_delta = 0;          // -1 (-12 DPI), +1 (+12 DPI)
    bool req_live_ghost_run = false;
    bool live_sym = true;
    bool live_laws = true;
    bool live_endomaps = true;
    bool live_hora = true;
};

struct GlyphInfo {
    float u0 = 0, v0 = 0, u1 = 0, v1 = 0;
    float w = 0, h = 0;
    float bx = 0, by = 0;
    float adv = 0;
};

class HUDRenderer {
public:
    bool init(float dpi_scale = 1.0f);
    bool setDpiScale(float dpi_scale);
    float dpiScale() const { return dpi_scale_; }
    void shutdown();

    // Renders 3D projected labels + full interactive 2D scientific Light Mode HUD.
    // Returns true if the mouse interacted with a HUD widget (suppressing 3D orbit/pick).
    bool renderHUD(const TraceData& trace, const TraceData* ghost,
                   const SceneGeometry& scene, const OrbitCamera& cam,
                   LayoutOptions& opts, UIState& ui, const UIInput& in,
                   int trace_idx, int total_traces);

private:
    GLuint rect_prog_ = 0;
    GLuint text_prog_ = 0;
    GLuint font_tex_ = 0;
    GLuint vao_ = 0, vbo_ = 0;
    float dpi_scale_ = 1.0f;
    int atlas_w_ = 512, atlas_h_ = 256;
    float font_px_ = 15.0f;
    GlyphInfo glyphs_[128];

    struct RectVert { float x, y, r, g, b, a; };
    struct TextVert { float x, y, u, v, r, g, b, a; };
    std::vector<RectVert> rect_buf_;
    std::vector<TextVert> text_buf_;
    int fb_w_ = 1600, fb_h_ = 960;

    bool loadFontAtlas();
    void pushRect(float x, float y, float w, float h, const Vec4& col);
    void pushBorder(float x, float y, float w, float h, float t, const Vec4& col);
    float measureText(const std::string& s, float scale = 1.0f) const;
    void pushText(float x, float y, const std::string& s, const Vec4& col, float scale = 1.0f);
    bool button(float x, float y, float w, float h, const std::string& lbl,
                bool active, const UIInput& in, const Vec4& accent = {0.10f, 0.42f, 0.84f, 1.0f});
    void flush();
};

} // namespace v2viz
