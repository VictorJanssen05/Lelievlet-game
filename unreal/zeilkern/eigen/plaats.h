// Rekenen met plekken en richtingen (Plaats uit eigen_staat.h), voor de bestanden in deze map.
#pragma once
#include <algorithm>
#include <cmath>

#include "eigen_staat.h"

namespace eigen {

inline Plaats operator+(const Plaats& a, const Plaats& b) { return {a.x + b.x, a.y + b.y, a.z + b.z}; }
inline Plaats operator-(const Plaats& a, const Plaats& b) { return {a.x - b.x, a.y - b.y, a.z - b.z}; }
inline Plaats operator*(const Plaats& a, double f) { return {a.x * f, a.y * f, a.z * f}; }
inline double punt(const Plaats& a, const Plaats& b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
inline Plaats kruis(const Plaats& a, const Plaats& b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
inline double lang2(const Plaats& a) { return punt(a, a); }
inline double lang(const Plaats& a) { return std::sqrt(punt(a, a)); }
inline double ver(const Plaats& a, const Plaats& b) { return lang(a - b); }
inline Plaats een_lang(const Plaats& a) {
	const double l = lang(a);
	return l > 0.0 ? a * (1.0 / l) : a;
}
inline double trap(double van, double tot, double x) {      // vloeiend van 0 naar 1; van mag groter zijn dan tot
	const double t = std::clamp((x - van) / (tot - van), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}
inline Plaats op_stuk(const Plaats& p, const Plaats& a, const Plaats& b) {      // dichtst bij p op de lijn van a naar b
	const Plaats d = b - a;
	const double l = lang2(d);
	return l > 1e-20 ? a + d * std::clamp(punt(p - a, d) / l, 0.0, 1.0) : a;
}

}  // namespace eigen
