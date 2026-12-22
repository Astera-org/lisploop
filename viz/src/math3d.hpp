#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>

namespace v2viz {

struct Vec2 {
    float x = 0.0f, y = 0.0f;
    Vec2() = default;
    Vec2(float x_, float y_) : x(x_), y(y_) {}
    Vec2 operator+(const Vec2& o) const { return {x + o.x, y + o.y}; }
    Vec2 operator-(const Vec2& o) const { return {x - o.x, y - o.y}; }
    Vec2 operator*(float s) const { return {x * s, y * s}; }
};

struct Vec3 {
    float x = 0.0f, y = 0.0f, z = 0.0f;
    Vec3() = default;
    Vec3(float x_, float y_, float z_) : x(x_), y(y_), z(z_) {}
    Vec3 operator+(const Vec3& o) const { return {x + o.x, y + o.y, z + o.z}; }
    Vec3 operator-(const Vec3& o) const { return {x - o.x, y - o.y, z - o.z}; }
    Vec3 operator-() const { return {-x, -y, -z}; }
    Vec3 operator*(float s) const { return {x * s, y * s, z * s}; }
    Vec3 operator/(float s) const { return {x / s, y / s, z / s}; }
    Vec3& operator+=(const Vec3& o) { x += o.x; y += o.y; z += o.z; return *this; }
    Vec3& operator-=(const Vec3& o) { x -= o.x; y -= o.y; z -= o.z; return *this; }
};

struct Vec4 {
    float x = 0.0f, y = 0.0f, z = 0.0f, w = 1.0f;
    Vec4() = default;
    Vec4(float x_, float y_, float z_, float w_ = 1.0f) : x(x_), y(y_), z(z_), w(w_) {}
    Vec4(const Vec3& v, float w_ = 1.0f) : x(v.x), y(v.y), z(v.z), w(w_) {}
};

inline float dot(const Vec3& a, const Vec3& b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
inline Vec3 cross(const Vec3& a, const Vec3& b) {
    return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x};
}
inline float length(const Vec3& v) { return std::sqrt(dot(v, v)); }
inline Vec3 normalize(const Vec3& v) {
    float l = length(v);
    return l > 1e-7f ? v / l : Vec3{0.0f, 1.0f, 0.0f};
}
inline Vec3 lerp(const Vec3& a, const Vec3& b, float t) { return a + (b - a) * t; }
inline Vec4 lerp(const Vec4& a, const Vec4& b, float t) {
    return {a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t,
            a.z + (b.z - a.z) * t, a.w + (b.w - a.w) * t};
}

// Column-major 4x4 matrix matching OpenGL conventions.
struct Mat4 {
    float m[16] = {0};

    static Mat4 identity() {
        Mat4 r;
        r.m[0] = r.m[5] = r.m[10] = r.m[15] = 1.0f;
        return r;
    }

    static Mat4 perspective(float fovy_rad, float aspect, float znear, float zfar) {
        Mat4 r;
        float f = 1.0f / std::tan(fovy_rad * 0.5f);
        r.m[0] = f / std::max(aspect, 0.01f);
        r.m[5] = f;
        r.m[10] = (zfar + znear) / (znear - zfar);
        r.m[11] = -1.0f;
        r.m[14] = (2.0f * zfar * znear) / (znear - zfar);
        return r;
    }

    static Mat4 ortho(float l, float r, float b, float t, float n = -1.0f, float f = 1.0f) {
        Mat4 res = identity();
        res.m[0] = 2.0f / (r - l);
        res.m[5] = 2.0f / (t - b);
        res.m[10] = -2.0f / (f - n);
        res.m[12] = -(r + l) / (r - l);
        res.m[13] = -(t + b) / (t - b);
        res.m[14] = -(f + n) / (f - n);
        return res;
    }

    static Mat4 lookAt(const Vec3& eye, const Vec3& center, const Vec3& up) {
        Vec3 f = normalize(center - eye);
        Vec3 s = normalize(cross(f, up));
        Vec3 u = cross(s, f);
        Mat4 r = identity();
        r.m[0] = s.x;  r.m[4] = s.y;  r.m[8]  = s.z;
        r.m[1] = u.x;  r.m[5] = u.y;  r.m[9]  = u.z;
        r.m[2] = -f.x; r.m[6] = -f.y; r.m[10] = -f.z;
        r.m[12] = -dot(s, eye);
        r.m[13] = -dot(u, eye);
        r.m[14] = dot(f, eye);
        return r;
    }

    Mat4 operator*(const Mat4& b) const {
        Mat4 r;
        for (int c = 0; c < 4; ++c) {
            for (int row = 0; row < 4; ++row) {
                float sum = 0.0f;
                for (int k = 0; k < 4; ++k) sum += m[k * 4 + row] * b.m[c * 4 + k];
                r.m[c * 4 + row] = sum;
            }
        }
        return r;
    }

    Vec4 operator*(const Vec4& v) const {
        return {
            m[0] * v.x + m[4] * v.y + m[8]  * v.z + m[12] * v.w,
            m[1] * v.x + m[5] * v.y + m[9]  * v.z + m[13] * v.w,
            m[2] * v.x + m[6] * v.y + m[10] * v.z + m[14] * v.w,
            m[3] * v.x + m[7] * v.y + m[11] * v.z + m[15] * v.w,
        };
    }
};

struct OrbitCamera {
    Vec3 target{0.0f, 0.0f, 4.0f};
    float yaw = 0.62f;       // radians
    float pitch = 0.38f;     // radians
    float distance = 22.0f;
    float fov_deg = 44.0f;

    Vec3 eye() const {
        float cp = std::cos(pitch), sp = std::sin(pitch);
        float cy = std::cos(yaw), sy = std::sin(yaw);
        return target + Vec3{distance * cp * sy, distance * sp, distance * cp * cy};
    }

    Vec3 forward() const { return normalize(target - eye()); }
    Vec3 right() const { return normalize(cross(forward(), Vec3{0.0f, 1.0f, 0.0f})); }
    Vec3 up() const { return cross(right(), forward()); }

    Mat4 view() const { return Mat4::lookAt(eye(), target, Vec3{0.0f, 1.0f, 0.0f}); }
    Mat4 proj(float aspect) const {
        return Mat4::perspective(fov_deg * 3.14159265f / 180.0f, aspect, 0.1f, 800.0f);
    }

    void orbit(float dx, float dy) {
        yaw -= dx * 0.0065f;
        pitch = std::clamp(pitch + dy * 0.0065f, -1.48f, 1.48f);
    }

    void pan(float dx, float dy) {
        float scale = distance * 0.0014f;
        target -= right() * (dx * scale);
        target += up() * (dy * scale);
    }

    void zoom(float delta) {
        distance = std::clamp(distance * std::exp(-delta * 0.12f), 1.5f, 320.0f);
    }

    // Ray from eye through screen pixel (mx, my) in viewport [0..w, 0..h] (top-left origin).
    void screenRay(float mx, float my, float w, float h, Vec3& out_orig, Vec3& out_dir) const {
        float ndc_x = (2.0f * mx / std::max(w, 1.0f)) - 1.0f;
        float ndc_y = 1.0f - (2.0f * my / std::max(h, 1.0f));
        float aspect = w / std::max(h, 1.0f);
        float tan_half = std::tan(fov_deg * 0.5f * 3.14159265f / 180.0f);
        Vec3 dir = normalize(forward() + right() * (ndc_x * aspect * tan_half) + up() * (ndc_y * tan_half));
        out_orig = eye();
        out_dir = dir;
    }

    // Project 3D point into screen pixel coords (top-left origin); returns false if behind camera.
    bool project(const Vec3& p, float w, float h, Vec2& out_px, float& out_depth) const {
        Mat4 vp = proj(w / std::max(h, 1.0f)) * view();
        Vec4 clip = vp * Vec4(p, 1.0f);
        if (clip.w <= 0.05f) return false;
        float nx = clip.x / clip.w;
        float ny = clip.y / clip.w;
        float nz = clip.z / clip.w;
        if (nz < -1.0f || nz > 1.0f) return false;
        out_px.x = (nx * 0.5f + 0.5f) * w;
        out_px.y = (0.5f - ny * 0.5f) * h;
        out_depth = nz;
        return true;
    }
};

inline bool raySphereHit(const Vec3& ro, const Vec3& rd, const Vec3& center, float radius, float& t_hit) {
    Vec3 oc = ro - center;
    float b = dot(oc, rd);
    float c = dot(oc, oc) - radius * radius;
    float disc = b * b - c;
    if (disc < 0.0f) return false;
    float t = -b - std::sqrt(disc);
    if (t < 0.0f) t = -b + std::sqrt(disc);
    if (t < 0.0f) return false;
    t_hit = t;
    return true;
}

// Smooth signed-log compression for arbitrary integers in the ring Z.
inline float ringScale(double v) {
    return static_cast<float>(std::asinh(v * 0.35) * 1.45);
}

// Standard 10-color ARC-AGI palette tuned for crisp legibility on a white Light Mode canvas.
inline Vec4 arcColor(int v, float alpha = 1.0f) {
    static const Vec3 pal[10] = {
        {0.78f, 0.82f, 0.88f}, // 0: cool light-slate zero tile (distinct against paper-white background)
        {0.10f, 0.42f, 0.86f}, // 1: cobalt blue
        {0.84f, 0.17f, 0.18f}, // 2: crimson red
        {0.11f, 0.64f, 0.27f}, // 3: emerald green
        {0.88f, 0.66f, 0.04f}, // 4: rich golden amber
        {0.45f, 0.49f, 0.56f}, // 5: medium slate gray
        {0.78f, 0.15f, 0.60f}, // 6: deep magenta
        {0.88f, 0.42f, 0.06f}, // 7: burnt orange
        {0.06f, 0.62f, 0.76f}, // 8: deep teal-cyan
        {0.52f, 0.12f, 0.18f}, // 9: maroon
    };
    if (v >= 0 && v < 10) return Vec4(pal[v], alpha);
    float h = std::fmod(std::abs(v) * 0.6180339f, 1.0f);
    float r = std::clamp(std::abs(h * 6.0f - 3.0f) - 1.0f, 0.0f, 1.0f);
    float g = std::clamp(2.0f - std::abs(h * 6.0f - 2.0f), 0.0f, 1.0f);
    float b = std::clamp(2.0f - std::abs(h * 6.0f - 4.0f), 0.0f, 1.0f);
    return {0.14f + 0.64f * r, 0.14f + 0.64f * g, 0.14f + 0.64f * b, alpha};
}

// Diverging cool-warm ink palette for integer ring values on white paper.
inline Vec4 ringColor(double v, float alpha = 1.0f) {
    float s = std::tanh(static_cast<float>(v) * 0.15f); // [-1, 1]
    if (s >= 0.0f) {
        return lerp(Vec4{0.12f, 0.54f, 0.68f, alpha}, Vec4{0.86f, 0.36f, 0.08f, alpha}, s);
    } else {
        return lerp(Vec4{0.12f, 0.54f, 0.68f, alpha}, Vec4{0.18f, 0.28f, 0.82f, alpha}, -s);
    }
}

// Saturated ink heat gradient for Lawvere quasi-metric distance (0 = deep emerald hit, high = ochre/crimson).
inline Vec4 lawvereColor(float norm_dist, float alpha = 1.0f) {
    float t = std::clamp(norm_dist, 0.0f, 1.0f);
    if (t < 0.01f) return {0.06f, 0.66f, 0.34f, alpha};
    if (t < 0.5f) {
        return lerp(Vec4{0.10f, 0.64f, 0.42f, alpha}, Vec4{0.84f, 0.52f, 0.06f, alpha}, t * 2.0f);
    }
    return lerp(Vec4{0.84f, 0.52f, 0.06f, alpha}, Vec4{0.76f, 0.14f, 0.36f, alpha}, (t - 0.5f) * 2.0f);
}

} // namespace v2viz
