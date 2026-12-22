#include "dpi_probe.hpp"
#include "gl_renderer.hpp"
#include "layout.hpp"
#include "live_client.hpp"
#include "math3d.hpp"
#include "trace.hpp"
#include "ui.hpp"

#include <EGL/egl.h>
#define GLFW_INCLUDE_NONE
#include <GLFW/glfw3.h>
#include <png.h>

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <filesystem>
#include <memory>
#include <string>
#include <vector>

namespace fs = std::filesystem;
using namespace v2viz;

static bool savePngFlipped(const std::string& path, int w, int h, const std::vector<uint8_t>& rgba) {
    FILE* fp = std::fopen(path.c_str(), "wb");
    if (!fp) return false;
    png_structp png = png_create_write_struct(PNG_LIBPNG_VER_STRING, nullptr, nullptr, nullptr);
    if (!png) { std::fclose(fp); return false; }
    png_infop info = png_create_info_struct(png);
    if (!info || setjmp(png_jmpbuf(png))) {
        png_destroy_write_struct(&png, info ? &info : nullptr);
        std::fclose(fp);
        return false;
    }
    png_init_io(png, fp);
    png_set_IHDR(png, info, static_cast<png_uint_32>(w), static_cast<png_uint_32>(h),
                 8, PNG_COLOR_TYPE_RGBA, PNG_INTERLACE_NONE,
                 PNG_COMPRESSION_TYPE_DEFAULT, PNG_FILTER_TYPE_DEFAULT);
    png_write_info(png, info);
    std::vector<png_bytep> rows(h);
    for (int y = 0; y < h; ++y) {
        rows[y] = const_cast<png_bytep>(&rgba[(h - 1 - y) * w * 4]);
    }
    png_write_image(png, rows.data());
    png_write_end(png, nullptr);
    png_destroy_write_struct(&png, &info);
    std::fclose(fp);
    return true;
}

static void fitCameraToScene(OrbitCamera& cam, const SceneGeometry& scene, ViewPreset preset) {
    Vec3 center = (scene.bounds_min + scene.bounds_max) * 0.5f;
    Vec3 ext = scene.bounds_max - scene.bounds_min;
    float radius = std::max(3.5f, 0.55f * length(ext));
    cam.target = center;
    cam.distance = std::clamp(radius * 2.45f, 9.0f, 130.0f);
    switch (preset) {
        case ViewPreset::Grid2D:     cam.yaw = 0.28f; cam.pitch = 0.20f; break;
        case ViewPreset::FiberLens:  cam.yaw = 0.92f; cam.pitch = 0.22f; break;
        case ViewPreset::BankFunnel: cam.yaw = 0.36f; cam.pitch = 0.26f; break;
        case ViewPreset::PhaseSpace: cam.yaw = 0.68f; cam.pitch = 0.36f; break;
        default:                     cam.yaw = 0.58f; cam.pitch = 0.34f; break;
    }
    // Offset slightly right in world space so the open viewport between left Deck (226px)
    // and right Inspector (342px) frames the 3D scene centered without overlap.
    cam.target += cam.right() * (radius * 0.14f);
}

static void pickNodeAtCursor(const SceneGeometry& scene, const OrbitCamera& cam,
                             float mx, float my, float w, float h, LayoutOptions& opts) {
    Vec3 ro, rd;
    cam.screenRay(mx, my, w, h, ro, rd);
    float best_t = 1e9f;
    int best_idx = -1;
    for (int i = 0; i < static_cast<int>(scene.nodes.size()); ++i) {
        const auto& n = scene.nodes[i];
        if (n.is_ghost) continue;
        float t = 0.0f;
        if (raySphereHit(ro, rd, n.pos, std::max(n.radius * 1.35f, 0.22f), t)) {
            if (t < best_t) { best_t = t; best_idx = i; }
        }
    }
    if (best_idx >= 0) {
        const auto& n = scene.nodes[best_idx];
        opts.selected_kind = n.kind;
        opts.selected_entity_id = n.entity_id;
        opts.selected_sub_idx = n.sub_idx;
        if (n.kind == EntityKind::Problem || n.kind == EntityKind::SpaceRow || n.kind == EntityKind::BankClass) {
            opts.selected_problem_id = n.entity_id;
        }
        if (n.kind == EntityKind::BankClass) opts.selected_class_id = n.sub_idx;
    }
}

struct AppArgs {
    std::vector<std::string> trace_files;
    std::string ghost_file;
    std::string screenshot_path;
    int width = 1600;
    int height = 960;
    bool width_set = false;
    bool height_set = false;
    float dpi = 0.0f; // 0 = auto-detect from Linux / Xorg / monitor EDID
    int preset = 0;
    float time_frac = 1.0f;
    int live_port = 0;
};

static bool parseArgs(int argc, char** argv, AppArgs& out) {
    for (int i = 1; i < argc; ++i) {
        std::string a = argv[i];
        if (a == "--ghost" && i + 1 < argc) out.ghost_file = argv[++i];
        else if (a == "--screenshot" && i + 1 < argc) out.screenshot_path = argv[++i];
        else if (a == "--preset" && i + 1 < argc) out.preset = std::clamp(std::atoi(argv[++i]), 0, 5);
        else if (a == "--time" && i + 1 < argc) out.time_frac = std::clamp(static_cast<float>(std::atof(argv[++i])), 0.0f, 1.0f);
        else if (a == "--width" && i + 1 < argc) { out.width = std::max(640, std::atoi(argv[++i])); out.width_set = true; }
        else if (a == "--height" && i + 1 < argc) { out.height = std::max(480, std::atoi(argv[++i])); out.height_set = true; }
        else if (a == "--dpi" && i + 1 < argc) out.dpi = static_cast<float>(std::atof(argv[++i]));
        else if (a.rfind("--dpi=", 0) == 0) out.dpi = static_cast<float>(std::atof(a.c_str() + 6));
        else if (a == "--live") out.live_port = 7420;
        else if (a == "--port" && i + 1 < argc) out.live_port = std::atoi(argv[++i]);
        else if (a == "-h" || a == "--help") {
            std::printf("Usage: v2viz [trace1.v2trace ...] [--ghost other.v2trace] [--dpi N] [--live | --port 7420]\n"
                        "             [--screenshot out.png --preset 0..5 --time 0..1 --width W --height H]\n");
            return false;
        } else {
            out.trace_files.push_back(a);
        }
    }
    if (out.trace_files.empty()) {
        // Auto-discover recorded traces under viz/traces/ or ./traces/
        for (const char* dir : {"traces", "viz/traces"}) {
            if (fs::exists(dir) && fs::is_directory(dir)) {
                for (const auto& entry : fs::directory_iterator(dir)) {
                    if (entry.path().extension() == ".v2trace") {
                        out.trace_files.push_back(entry.path().string());
                    }
                }
                if (!out.trace_files.empty()) break;
            }
        }
        std::sort(out.trace_files.begin(), out.trace_files.end());
    }
    return true;
}

static int runHeadlessScreenshot(const AppArgs& args, const TraceData& trace, const TraceData* ghost) {
    std::string dpi_src;
    float dpi = probeSystemDPI(args.dpi, nullptr, dpi_src);
    float dpi_scale = dpi / 96.0f;
    int render_w = args.width_set ? args.width : static_cast<int>(std::round(1600.0f * dpi_scale));
    int render_h = args.height_set ? args.height : static_cast<int>(std::round(960.0f * dpi_scale));

    EGLDisplay dpy = eglGetDisplay(EGL_DEFAULT_DISPLAY);
    if (dpy == EGL_NO_DISPLAY) { std::fprintf(stderr, "[egl] eglGetDisplay failed\n"); return 1; }
    if (!eglInitialize(dpy, nullptr, nullptr)) { std::fprintf(stderr, "[egl] eglInitialize failed\n"); return 1; }

    const EGLint cfg_attr[] = {
        EGL_SURFACE_TYPE, EGL_PBUFFER_BIT,
        EGL_BLUE_SIZE, 8, EGL_GREEN_SIZE, 8, EGL_RED_SIZE, 8, EGL_ALPHA_SIZE, 8,
        EGL_DEPTH_SIZE, 24,
        EGL_RENDERABLE_TYPE, EGL_OPENGL_BIT,
        EGL_NONE
    };
    EGLConfig cfg; EGLint ncfg = 0;
    if (!eglChooseConfig(dpy, cfg_attr, &cfg, 1, &ncfg) || ncfg == 0) {
        std::fprintf(stderr, "[egl] eglChooseConfig failed\n"); return 1;
    }
    eglBindAPI(EGL_OPENGL_API);
    const EGLint pb_attr[] = { EGL_WIDTH, render_w, EGL_HEIGHT, render_h, EGL_NONE };
    EGLSurface surf = eglCreatePbufferSurface(dpy, cfg, pb_attr);
    const EGLint ctx_attr[] = {
        EGL_CONTEXT_MAJOR_VERSION, 4, EGL_CONTEXT_MINOR_VERSION, 5,
        EGL_CONTEXT_OPENGL_PROFILE_MASK, EGL_CONTEXT_OPENGL_CORE_PROFILE_BIT,
        EGL_NONE
    };
    EGLContext ctx = eglCreateContext(dpy, cfg, EGL_NO_CONTEXT, ctx_attr);
    if (ctx == EGL_NO_CONTEXT || !eglMakeCurrent(dpy, surf, surf, ctx)) {
        std::fprintf(stderr, "[egl] context creation failed\n"); return 1;
    }

    if (!loadGLFunctions([](const char* name) -> void* {
            return reinterpret_cast<void*>(eglGetProcAddress(name));
        })) {
        std::fprintf(stderr, "[gl_loader] EGL OpenGL 4.5 function load failed\n"); return 1;
    }

    GLRenderer renderer;
    HUDRenderer hud;
    if (!renderer.init() || !hud.init(dpi_scale)) {
        std::fprintf(stderr, "[v2viz] OpenGL/HUD init failed\n"); return 1;
    }

    LayoutOptions opts;
    opts.preset = static_cast<ViewPreset>(args.preset);
    if (!trace.problems.empty()) opts.selected_problem_id = trace.problems[0].id;

    UIState ui;
    ui.current_dpi = dpi;
    ui.cur_t = std::max(1, static_cast<int>(std::round(1.0f + args.time_frac * std::max(0, trace.max_t - 1))));
    ui.cur_t_f = static_cast<float>(ui.cur_t);

    SceneBuilder builder;
    SceneGeometry scene;
    builder.build(trace, ghost, ui.cur_t, opts, scene);

    OrbitCamera cam;
    fitCameraToScene(cam, scene, opts.preset);

    UIInput in;
    in.win_w = render_w;
    in.win_h = render_h;

    renderer.renderScene(scene, cam, render_w, render_h, dpi_scale);
    hud.renderHUD(trace, ghost, scene, cam, opts, ui, in, 0, std::max(1, static_cast<int>(args.trace_files.size())));
    glFinish();

    std::vector<uint8_t> pixels(render_w * render_h * 4);
    glPixelStorei(GL_PACK_ALIGNMENT, 1);
    glReadPixels(0, 0, render_w, render_h, GL_RGBA, GL_UNSIGNED_BYTE, pixels.data());
    bool saved = savePngFlipped(args.screenshot_path, render_w, render_h, pixels);
    std::printf("[v2viz] headless screenshot (%dx%d, dpi=%.0f [%.2fx, %s], preset=%s, t=%d/%d, nodes=%zu, edges=%zu) -> %s (%s)\n",
                render_w, render_h, dpi, dpi_scale, dpi_src.c_str(),
                presetName(opts.preset), ui.cur_t, trace.max_t,
                scene.nodes.size(), scene.edges.size(), args.screenshot_path.c_str(),
                saved ? "OK" : "FAILED");

    hud.shutdown();
    renderer.shutdown();
    eglDestroyContext(dpy, ctx);
    eglDestroySurface(dpy, surf);
    eglTerminate(dpy);
    return saved ? 0 : 1;
}

struct GlfwInputBridge {
    double scroll_y = 0.0;
};

static void scrollCb(GLFWwindow* win, double, double yoff) {
    auto* b = static_cast<GlfwInputBridge*>(glfwGetWindowUserPointer(win));
    if (b) b->scroll_y += yoff;
}

int main(int argc, char** argv) {
    AppArgs args;
    if (!parseArgs(argc, argv, args)) return 0;
    if (args.trace_files.empty()) {
        std::fprintf(stderr, "No .v2trace files found. Run `make -C viz traces` first or pass a .v2trace path.\n");
        return 1;
    }

    int trace_idx = 0;
    TraceData trace;
    std::string err;
    if (!loadTraceFile(args.trace_files[trace_idx], trace, err)) {
        std::fprintf(stderr, "%s\n", err.c_str());
        return 1;
    }

    std::unique_ptr<TraceData> ghost;
    if (!args.ghost_file.empty()) {
        auto g = std::make_unique<TraceData>();
        if (loadTraceFile(args.ghost_file, *g, err)) ghost = std::move(g);
        else std::fprintf(stderr, "[warn] %s\n", err.c_str());
    }

    if (!args.screenshot_path.empty()) {
        return runHeadlessScreenshot(args, trace, ghost.get());
    }

    // Interactive native GLFW3 + OpenGL 4.5 Desktop Application
    if (!glfwInit()) {
        std::fprintf(stderr, "[glfw] init failed (no DISPLAY/WAYLAND_DISPLAY? Use --screenshot for headless EGL).\n");
        return 1;
    }

    GLFWmonitor* primary = glfwGetPrimaryMonitor();
    std::string dpi_source;
    float dpi = probeSystemDPI(args.dpi, primary, dpi_source);
    float dpi_scale = dpi / 96.0f;

    int init_w = args.width;
    int init_h = args.height;
    if (!args.width_set || !args.height_set) {
        int max_w = 3840, max_h = 2160;
        if (primary) {
            int wx = 0, wy = 0, ww = 0, wh = 0;
            glfwGetMonitorWorkarea(primary, &wx, &wy, &ww, &wh);
            if (ww >= 800 && wh >= 600) {
                max_w = static_cast<int>(ww * 0.92f);
                max_h = static_cast<int>(wh * 0.90f);
            } else if (const GLFWvidmode* vm = glfwGetVideoMode(primary)) {
                max_w = static_cast<int>(vm->width * 0.92f);
                max_h = static_cast<int>(vm->height * 0.90f);
            }
        }
        if (!args.width_set)  init_w = std::min(max_w, static_cast<int>(std::round(1600.0f * dpi_scale)));
        if (!args.height_set) init_h = std::min(max_h, static_cast<int>(std::round(960.0f * dpi_scale)));
    }
    std::printf("[v2viz] DPI: %.1f (scale %.2fx, source: %s), window: %dx%d\n",
                dpi, dpi_scale, dpi_source.c_str(), init_w, init_h);

    glfwWindowHint(GLFW_CONTEXT_VERSION_MAJOR, 4);
    glfwWindowHint(GLFW_CONTEXT_VERSION_MINOR, 5);
    glfwWindowHint(GLFW_OPENGL_PROFILE, GLFW_OPENGL_CORE_PROFILE);
    glfwWindowHint(GLFW_SAMPLES, 4);

    GLFWwindow* win = glfwCreateWindow(init_w, init_h, "v2viz — Topology-Geometry Kernel Observatory", nullptr, nullptr);
    if (!win) {
        std::fprintf(stderr, "[glfw] failed to create OpenGL 4.5 window.\n");
        glfwTerminate();
        return 1;
    }
    glfwMakeContextCurrent(win);
    glfwSwapInterval(1);

    GlfwInputBridge bridge;
    glfwSetWindowUserPointer(win, &bridge);
    glfwSetScrollCallback(win, scrollCb);

    if (!loadGLFunctions([](const char* name) -> void* {
            return reinterpret_cast<void*>(glfwGetProcAddress(name));
        })) {
        std::fprintf(stderr, "[gl_loader] GLFW OpenGL 4.5 function load failed.\n");
        glfwDestroyWindow(win);
        glfwTerminate();
        return 1;
    }

    GLRenderer renderer;
    HUDRenderer hud;
    if (!renderer.init() || !hud.init(dpi_scale)) {
        std::fprintf(stderr, "[v2viz] OpenGL/FreeType initialization failed.\n");
        glfwDestroyWindow(win);
        glfwTerminate();
        return 1;
    }

    LiveClient live;
    UIState ui;
    ui.current_dpi = dpi;
    if (args.live_port > 0) {
        ui.live_connected = live.connectTo("127.0.0.1", args.live_port);
        ui.live_status = ui.live_connected ? ("Connected :" + std::to_string(args.live_port)) : "Connect failed";
    }

    LayoutOptions opts;
    opts.preset = static_cast<ViewPreset>(args.preset);
    if (!trace.problems.empty()) opts.selected_problem_id = trace.problems[0].id;
    ui.cur_t = std::max(1, static_cast<int>(std::round(1.0f + args.time_frac * std::max(0, trace.max_t - 1))));
    ui.cur_t_f = static_cast<float>(ui.cur_t);

    SceneBuilder builder;
    SceneGeometry scene;
    builder.build(trace, ghost.get(), ui.cur_t, opts, scene);

    OrbitCamera cam;
    fitCameraToScene(cam, scene, opts.preset);

    double last_time = glfwGetTime();
    bool prev_lmb = false, dragging_orbit = false, dragging_pan = false;
    double press_mx = 0, press_my = 0, prev_mx = 0, prev_my = 0;
    bool prev_keys[512] = {false};

    auto keyPressed = [&](int key) {
        bool cur = glfwGetKey(win, key) == GLFW_PRESS;
        bool edge = cur && !prev_keys[key];
        prev_keys[key] = cur;
        return edge;
    };

    auto applyNewDpi = [&](float next_dpi) {
        dpi = std::clamp(next_dpi, 60.0f, 480.0f);
        dpi_scale = dpi / 96.0f;
        ui.current_dpi = dpi;
        hud.setDpiScale(dpi_scale);
        std::printf("[v2viz] DPI adjusted: %.0f (scale %.2fx)\n", dpi, dpi_scale);
    };

    while (!glfwWindowShouldClose(win)) {
        glfwPollEvents();
        double now = glfwGetTime();
        float dt = std::clamp(static_cast<float>(now - last_time), 0.001f, 0.1f);
        last_time = now;

        int fb_w = 1, fb_h = 1, win_w = 1, win_h = 1;
        glfwGetFramebufferSize(win, &fb_w, &fb_h);
        glfwGetWindowSize(win, &win_w, &win_h);
        double raw_mx = 0, raw_my = 0;
        glfwGetCursorPos(win, &raw_mx, &raw_my);
        // Convert logical window cursor coords to physical framebuffer pixel coords (handles both X11 & Wayland HiDPI)
        double mx = raw_mx * (static_cast<double>(fb_w) / std::max(1, win_w));
        double my = raw_my * (static_cast<double>(fb_h) / std::max(1, win_h));

        bool lmb = glfwGetMouseButton(win, GLFW_MOUSE_BUTTON_LEFT) == GLFW_PRESS;
        bool rmb = glfwGetMouseButton(win, GLFW_MOUSE_BUTTON_RIGHT) == GLFW_PRESS;
        bool shift = (glfwGetKey(win, GLFW_KEY_LEFT_SHIFT) == GLFW_PRESS ||
                      glfwGetKey(win, GLFW_KEY_RIGHT_SHIFT) == GLFW_PRESS);

        // Keyboard shortcuts
        if (keyPressed(GLFW_KEY_ESCAPE) || keyPressed(GLFW_KEY_Q)) glfwSetWindowShouldClose(win, 1);
        if (keyPressed(GLFW_KEY_SPACE)) ui.playing = !ui.playing;
        if (keyPressed(GLFW_KEY_R)) ui.req_reset_cam = true;
        if (keyPressed(GLFW_KEY_F)) ui.req_fit_cam = true;
        if (keyPressed(GLFW_KEY_H)) ui.show_left_panel = !ui.show_left_panel;
        if (keyPressed(GLFW_KEY_I)) ui.show_right_panel = !ui.show_right_panel;
        if (keyPressed(GLFW_KEY_EQUAL) || keyPressed(GLFW_KEY_KP_ADD)) applyNewDpi(dpi + 12.0f);
        if (keyPressed(GLFW_KEY_MINUS) || keyPressed(GLFW_KEY_KP_SUBTRACT)) applyNewDpi(dpi - 12.0f);
        if (ui.req_dpi_delta != 0) {
            applyNewDpi(dpi + static_cast<float>(ui.req_dpi_delta) * 12.0f);
            ui.req_dpi_delta = 0;
        }
        if (keyPressed(GLFW_KEY_LEFT))  { ui.playing = false; ui.cur_t = std::max(1, ui.cur_t - 1); ui.cur_t_f = static_cast<float>(ui.cur_t); }
        if (keyPressed(GLFW_KEY_RIGHT)) { ui.playing = false; ui.cur_t = std::min(trace.max_t, ui.cur_t + 1); ui.cur_t_f = static_cast<float>(ui.cur_t); }
        if (keyPressed(GLFW_KEY_LEFT_BRACKET)) {
            ui.playing = false;
            for (int i = static_cast<int>(trace.ticks.size()) - 1; i >= 0; --i) {
                if (trace.ticks[i].major && trace.ticks[i].t < ui.cur_t) {
                    ui.cur_t = trace.ticks[i].t; ui.cur_t_f = static_cast<float>(ui.cur_t); break;
                }
            }
        }
        if (keyPressed(GLFW_KEY_RIGHT_BRACKET)) {
            ui.playing = false;
            for (const auto& tk : trace.ticks) {
                if (tk.major && tk.t > ui.cur_t) {
                    ui.cur_t = tk.t; ui.cur_t_f = static_cast<float>(ui.cur_t); break;
                }
            }
        }
        for (int k = 0; k < 6; ++k) {
            if (keyPressed(GLFW_KEY_1 + k)) {
                opts.preset = static_cast<ViewPreset>(k);
                opts.axis_x = opts.axis_y = opts.axis_z = AxisDim::PresetAuto;
            }
        }

        if (ui.playing) {
            ui.cur_t_f += dt * 18.0f * ui.play_speed;
            if (ui.cur_t_f >= static_cast<float>(trace.max_t)) {
                ui.cur_t_f = static_cast<float>(trace.max_t);
                ui.playing = false;
            }
            ui.cur_t = std::clamp(static_cast<int>(std::round(ui.cur_t_f)), 1, trace.max_t);
        }

        // Handle trace switching & live ghost re-run requests
        if (ui.req_switch_trace_delta != 0 && args.trace_files.size() > 1) {
            trace_idx = (trace_idx + ui.req_switch_trace_delta + static_cast<int>(args.trace_files.size())) %
                        static_cast<int>(args.trace_files.size());
            ui.req_switch_trace_delta = 0;
            TraceData next_t;
            if (loadTraceFile(args.trace_files[trace_idx], next_t, err)) {
                trace = std::move(next_t);
                opts.selected_kind = EntityKind::None;
                opts.selected_problem_id = trace.problems.empty() ? -1 : trace.problems[0].id;
                ui.cur_t = trace.max_t;
                ui.cur_t_f = static_cast<float>(ui.cur_t);
                ui.playing = false;
                builder.build(trace, ghost.get(), ui.cur_t, opts, scene);
                fitCameraToScene(cam, scene, opts.preset);
            }
        }

        if (ui.req_live_ghost_run && live.connected()) {
            ui.req_live_ghost_run = false;
            std::string tmp_out = "/tmp/v2viz_live_ghost.v2trace";
            std::string cmd = "(:record-form :dataset \"" + trace.task.dataset +
                              "\" :name \"" + trace.task.name +
                              "\" :budget 6000000 :out \"" + tmp_out +
                              "\" :switches ((:sym . " + (ui.live_sym ? "t" : "nil") +
                              ") (:laws . " + (ui.live_laws ? ":auto" : "nil") +
                              ") (:endomaps . " + (ui.live_endomaps ? "t" : "nil") +
                              ") (:hora . " + (ui.live_hora ? "t" : "nil") + ")))";
            Json resp;
            if (live.sendSexpCommand(cmd, resp, err) && resp.getBool("ok", false)) {
                auto g = std::make_unique<TraceData>();
                if (loadTraceFile(tmp_out, *g, err)) {
                    ghost = std::move(g);
                    opts.show_ghost = true;
                    ui.live_status = "Ghost: " + resp.getStr("status");
                }
            } else {
                ui.live_status = "Err: " + err;
                ui.live_connected = live.connected();
            }
        }

        builder.build(trace, ghost.get(), ui.cur_t, opts, scene);

        if (ui.req_reset_cam || ui.req_fit_cam) {
            fitCameraToScene(cam, scene, opts.preset);
            ui.req_reset_cam = ui.req_fit_cam = false;
        }

        // Render 3D scene first, then HUD (purely static — no idle shader/morph animations)
        renderer.renderScene(scene, cam, fb_w, fb_h, dpi_scale);

        UIInput uin;
        uin.mx = static_cast<float>(mx);
        uin.my = static_cast<float>(my);
        uin.mouse_clicked = lmb && !prev_lmb;
        uin.mouse_held = lmb;
        uin.mouse_down = lmb;
        uin.win_w = fb_w;
        uin.win_h = fb_h;

        bool hud_used = hud.renderHUD(trace, ghost.get(), scene, cam, opts, ui, uin,
                                      trace_idx, static_cast<int>(args.trace_files.size()));

        // 3D viewport camera & ray-picking interactions
        if (!hud_used) {
            if (std::abs(bridge.scroll_y) > 1e-4) {
                cam.zoom(static_cast<float>(bridge.scroll_y));
            }
            if (lmb && !prev_lmb) {
                press_mx = mx; press_my = my;
                if (shift) dragging_pan = true;
                else dragging_orbit = true;
            }
            if (rmb) dragging_pan = true;
        }
        bridge.scroll_y = 0.0;

        if (!lmb && prev_lmb) {
            double dist = std::hypot(mx - press_mx, my - press_my);
            if (!hud_used && dist < 5.0) {
                pickNodeAtCursor(scene, cam, static_cast<float>(mx), static_cast<float>(my),
                                 static_cast<float>(fb_w), static_cast<float>(fb_h), opts);
            }
            dragging_orbit = false;
            if (!rmb) dragging_pan = false;
        }
        if (!rmb && !shift && !lmb) dragging_pan = false;

        if (dragging_orbit && lmb) cam.orbit(static_cast<float>(mx - prev_mx), static_cast<float>(my - prev_my));
        if (dragging_pan && (rmb || (lmb && shift))) cam.pan(static_cast<float>(mx - prev_mx), static_cast<float>(my - prev_my));

        prev_lmb = lmb;
        prev_mx = mx;
        prev_my = my;

        glfwSwapBuffers(win);
    }

    hud.shutdown();
    renderer.shutdown();
    glfwDestroyWindow(win);
    glfwTerminate();
    return 0;
}
