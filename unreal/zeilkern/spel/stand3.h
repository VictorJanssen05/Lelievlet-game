// Omrekenen tussen de getallen van de zeilkern en die van beeld.h, en een plek met een stand erbij (Transform3D in Godot).
#pragma once
#include "../bron/gd.h"
#include "beeld.h"

namespace vletspel {

using namespace zeil;

inline Punt punt(const Vector3& v) { return {v.x, v.y, v.z}; }
inline Vector3 vec(const Variant& v) { return Vector3(getal(v[0]), getal(v[1]), getal(v[2])); }

struct Stand3 {      // Transform3D
	Basis basis;
	Vector3 plek;
	Vector3 operator*(const Vector3& p) const { return basis * p + plek; }
	Stand3 operator*(const Stand3& o) const { return {basis * o.basis, basis * o.plek + plek}; }
};
inline Houding houding(const Stand3& s) { return {punt(s.basis.kolom(0)), punt(s.basis.kolom(1)), punt(s.basis.kolom(2)), punt(s.plek), true}; }
inline Vector3 vec(const Punt& p) { return Vector3(p.x, p.y, p.z); }
inline Stand3 stand(const Houding& h) { return {Basis(vec(h.x), vec(h.y), vec(h.z)), vec(h.plek)}; }
inline Basis draai_y(double h) { return Basis(Vector3(0.0, 1.0, 0.0), h); }
inline Basis draai_z(double h) { return Basis(Vector3(0.0, 0.0, 1.0), h); }

inline Punt meng(const Punt& a, const Punt& b, double t) { return {lerpf(a.x, b.x, t), lerpf(a.y, b.y, t), lerpf(a.z, b.z, t)}; }
inline Houding meng(const Houding& a, const Houding& b, double t) {
	return {meng(a.x, b.x, t), meng(a.y, b.y, t), meng(a.z, b.z, t), meng(a.plek, b.plek, t), b.zichtbaar};
}

}  // namespace vletspel
