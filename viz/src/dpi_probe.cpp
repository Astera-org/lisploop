#include "dpi_probe.hpp"

#define GLFW_INCLUDE_NONE
#include <GLFW/glfw3.h>

// Isolated in its own translation unit so X11 macros (None, Bool, Status)
// never collide with C++ enums in layout.hpp / trace.hpp.
#include <X11/Xlib.h>

#include <algorithm>
#include <cctype>
#include <cmath>
#include <cstdlib>
#include <cstring>
#include <sstream>
#include <string>

namespace v2viz {

static float parseEnvFloat(const char* name) {
    const char* val = std::getenv(name);
    if (!val || !*val) return 0.0f;
    char* end = nullptr;
    float f = std::strtof(val, &end);
    if (end == val || !std::isfinite(f)) return 0.0f;
    return f;
}

// Parse "Xft.dpi:\t192" from Xorg root window RESOURCE_MANAGER string.
static float queryXorgXftDpi() {
    const char* disp_env = std::getenv("DISPLAY");
    if (!disp_env || !*disp_env) return 0.0f;

    Display* dpy = XOpenDisplay(nullptr);
    if (!dpy) return 0.0f;

    float found_dpi = 0.0f;
    const char* rms = XResourceManagerString(dpy);
    if (rms && *rms) {
        std::istringstream iss(rms);
        std::string line;
        while (std::getline(iss, line)) {
            // Trim leading whitespace
            size_t p = 0;
            while (p < line.size() && std::isspace(static_cast<unsigned char>(line[p]))) ++p;
            const char* key = "Xft.dpi:";
            size_t klen = std::strlen(key);
            if (line.compare(p, klen, key) == 0) {
                p += klen;
                while (p < line.size() && std::isspace(static_cast<unsigned char>(line[p]))) ++p;
                float v = std::strtof(line.c_str() + p, nullptr);
                if (std::isfinite(v) && v >= 48.0f && v <= 480.0f) {
                    found_dpi = v;
                    break;
                }
            }
        }
    }

    // Fallback check: if Xorg was launched with explicit -dpi (so core screen mm reflects >110 DPI)
    if (found_dpi <= 0.0f) {
        int scr = DefaultScreen(dpy);
        int px_w = DisplayWidth(dpy, scr);
        int mm_w = DisplayWidthMM(dpy, scr);
        if (px_w > 0 && mm_w >= 100) {
            float core_dpi = static_cast<float>(px_w) * 25.4f / static_cast<float>(mm_w);
            // Bare Xorg defaults core screen DPI to ~96.0 even on 4K panels unless configured;
            // only accept core_dpi here if Xorg explicitly reports a non-default (>115) value.
            if (core_dpi >= 115.0f && core_dpi <= 480.0f) {
                found_dpi = core_dpi;
            }
        }
    }

    XCloseDisplay(dpy);
    return found_dpi;
}

float probeSystemDPI(float cli_dpi, GLFWmonitor* primary_monitor, std::string& out_source) {
    // 1. Explicit command-line --dpi <N>
    if (cli_dpi > 0.0f) {
        out_source = "CLI --dpi";
        return std::clamp(cli_dpi, 60.0f, 480.0f);
    }

    // 2. Standard Linux desktop environment DPI / scale hints
    if (float qdpi = parseEnvFloat("QT_FONT_DPI"); qdpi >= 48.0f && qdpi <= 480.0f) {
        out_source = "env QT_FONT_DPI";
        return qdpi;
    }
    {
        float gdk_scale = parseEnvFloat("GDK_SCALE");
        float gdk_dpi_scale = parseEnvFloat("GDK_DPI_SCALE");
        if (gdk_scale > 0.25f || gdk_dpi_scale > 0.25f) {
            float s = (gdk_scale > 0.25f ? gdk_scale : 1.0f) *
                      (gdk_dpi_scale > 0.25f ? gdk_dpi_scale : 1.0f);
            if (std::abs(s - 1.0f) > 0.03f) {
                out_source = "env GDK_SCALE/GDK_DPI_SCALE";
                return std::clamp(96.0f * s, 60.0f, 480.0f);
            }
        }
    }
    if (float qscale = parseEnvFloat("QT_SCALE_FACTOR"); qscale > 0.25f && std::abs(qscale - 1.0f) > 0.03f) {
        out_source = "env QT_SCALE_FACTOR";
        return std::clamp(96.0f * qscale, 60.0f, 480.0f);
    }

    // 3. Xorg RESOURCE_MANAGER Xft.dpi (standard on X11 desktops / ~/.Xresources)
    if (float xdpi = queryXorgXftDpi(); xdpi > 0.0f) {
        out_source = "Xorg Xft.dpi";
        return std::clamp(xdpi, 60.0f, 480.0f);
    }

    // 4. GLFW monitor content scale (Wayland fractional scale / XSettings)
    if (primary_monitor) {
        float sx = 1.0f, sy = 1.0f;
        glfwGetMonitorContentScale(primary_monitor, &sx, &sy);
        float s = std::max(sx, sy);
        if (std::isfinite(s) && s > 0.5f && std::abs(s - 1.0f) > 0.04f) {
            out_source = "GLFW monitor content scale";
            return std::clamp(96.0f * s, 60.0f, 480.0f);
        }

        // 5. Physical monitor EDID dimensions via XRandR / Wayland output (e.g. 17.3" 4K laptop = ~255 DPI
        //    when running bare Xorg without Xft.dpi configured).
        int w_mm = 0, h_mm = 0;
        glfwGetMonitorPhysicalSize(primary_monitor, &w_mm, &h_mm);
        const GLFWvidmode* mode = glfwGetVideoMode(primary_monitor);
        if (mode && w_mm >= 120 && h_mm >= 70 && mode->width >= 1600) {
            float phys_dpi = static_cast<float>(mode->width) * 25.4f / static_cast<float>(w_mm);
            // Trigger HiDPI scaling automatically for true high-density panels (>= 135 physical PPI),
            // leaving standard 24" 1080p (~92 PPI) and 27" 1440p (~109 PPI) desktop monitors at 96 DPI.
            if (std::isfinite(phys_dpi) && phys_dpi >= 135.0f && phys_dpi <= 480.0f) {
                // Laptop viewing distance is closer than desktop; clamp slightly so 17.3" 4K (~255 PPI)
                // lands at a comfortable ~216-240 effective UI DPI unless overridden with --dpi.
                float eff_dpi = std::clamp(std::round(phys_dpi * 0.90f / 6.0f) * 6.0f, 120.0f, 336.0f);
                out_source = "XRandR/EDID physical panel size";
                return eff_dpi;
            }
        }
    }

    out_source = "default 96 DPI";
    return 96.0f;
}

} // namespace v2viz
