// Goldgestein: Erdphysik nach dem Vorbild des Bagger Simulators, erweitert um Steinbruch, Gold und mehrere Maschinen.
// Reines C++ ohne Godot, damit es ohne Spiel getestet werden kann (test/test_erde.cpp).
//
// Erde: Höhenfeld 256 x 256 m aus gewachsenem Boden (solid) und lockerer Schicht (loose). Je Zelle steht fest, wie tief
//       Abraum und Goldkies reichen, darunter liegt Fels. Jede lockere Menge trägt ihr Gold in Gramm mit sich: beim
//       Rutschen, im Korn, in der Mulde und im Bunker. Gerechnet werden nur aktive Kacheln aus 32 x 32 Zellen.
#pragma once
#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstring>
#include <vector>

namespace gg {

struct V3 {
	float x = 0, y = 0, z = 0;
	V3 operator+(const V3 &o) const { return { x + o.x, y + o.y, z + o.z }; }
	V3 operator-(const V3 &o) const { return { x - o.x, y - o.y, z - o.z }; }
	V3 operator*(float s) const { return { x * s, y * s, z * s }; }
	V3 &operator+=(const V3 &o) { x += o.x; y += o.y; z += o.z; return *this; }
};
inline float dot(const V3 &a, const V3 &b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
inline V3 cross(const V3 &a, const V3 &b) { return { a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x }; }
inline float len(const V3 &a) { return std::sqrt(dot(a, a)); }
inline V3 norm(const V3 &a) { float l = len(a); return l > 1e-9f ? a * (1.f / l) : V3{ 0, 1, 0 }; }
inline float clampf(float v, float a, float b) { return v < a ? a : (v > b ? b : v); }
inline float lerpf(float a, float b, float t) { return a + (b - a) * t; }
inline float smooth(float a, float b, float x) { float t = clampf((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t); }

// Spaltenweise Orientierungsmatrix (x = rechts, y = oben, z = hinten)
struct M3 {
	V3 x{ 1, 0, 0 }, y{ 0, 1, 0 }, z{ 0, 0, 1 };
	V3 mul(const V3 &v) const { return x * v.x + y * v.y + z * v.z; }
	V3 tmul(const V3 &v) const { return { dot(x, v), dot(y, v), dot(z, v) }; }
	void rotate(const V3 &w) { // kleine Drehung (Welt)
		x += cross(w, x); y += cross(w, y); z += cross(w, z);
		x = norm(x); z = norm(cross(x, y)); y = cross(z, x);
	}
};

struct Rng {
	uint32_t s = 0x9e3779b9u;
	uint32_t next() { s ^= s << 13; s ^= s >> 17; s ^= s << 5; return s; }
	float f() { return (next() >> 8) * (1.f / 16777216.f); }
	float r(float a, float b) { return a + (b - a) * f(); }
};


struct Quat {
	float x = 0, y = 0, z = 0, w = 1;
	static Quat axis(const V3 &v) { float a = len(v); if (a < 1e-7f) return {}; float s = std::sin(a * .5f) / a; return { v.x * s, v.y * s, v.z * s, std::cos(a * .5f) }; }
	Quat operator*(const Quat &o) const {
		Quat q{ w * o.x + x * o.w + y * o.z - z * o.y, w * o.y - x * o.z + y * o.w + z * o.x, w * o.z + x * o.y - y * o.x + z * o.w, w * o.w - x * o.x - y * o.y - z * o.z };
		float l = 1.f / std::sqrt(q.x * q.x + q.y * q.y + q.z * q.z + q.w * q.w); return { q.x * l, q.y * l, q.z * l, q.w * l };
	}
	static Quat mix(const Quat &a, const Quat &b, float f) { float s = a.x * b.x + a.y * b.y + a.z * b.z + a.w * b.w < 0 ? -f : f, g = 1 - f; return Quat{ a.x * g + b.x * s, a.y * g + b.y * s, a.z * g + b.z * s, a.w * g + b.w * s } * Quat{}; }
	M3 mat() const { return { { 1 - 2 * (y * y + z * z), 2 * (x * y + w * z), 2 * (x * z - w * y) }, { 2 * (x * y - w * z), 1 - 2 * (x * x + z * z), 2 * (y * z + w * x) }, { 2 * (x * z + w * y), 2 * (y * z - w * x), 1 - 2 * (x * x + y * y) } }; }
};
struct Col { float r = 0.35f, g = 0.25f, b = 0.17f; };


} // namespace gg
