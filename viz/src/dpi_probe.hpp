#pragma once
#include <string>

struct GLFWmonitor;

namespace v2viz {

// Determine effective display DPI for UI/font/line scaling.
// Priority order (see viz/README.md § "HiDPI / 4K Display Scaling"):
//   1. Explicit CLI --dpi <N> override (if cli_dpi > 0)
//   2. Linux desktop environment hints (QT_FONT_DPI, GDK_SCALE / GDK_DPI_SCALE, QT_SCALE_FACTOR)
//   3. Xorg resource database (XResourceManagerString "Xft.dpi")
//   4. GLFW monitor content scale (Wayland fractional scale / XSettings)
//   5. Monitor physical EDID dimensions via XRandR/GLFW (e.g. 17.3" 3840x2160 laptop -> ~255 DPI)
//   6. Fallback 96.0 DPI (1.0x scale)
float probeSystemDPI(float cli_dpi, GLFWmonitor* primary_monitor, std::string& out_source);

} // namespace v2viz
