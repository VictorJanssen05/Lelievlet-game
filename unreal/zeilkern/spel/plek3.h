// Een plek met een stand erbij (Transform3D in Godot). Omrekenen naar beeld.h staat in stand3.h.
#pragma once
#include "../bron/gd.h"

namespace vletspel {

using namespace zeil;

struct Stand3 {
	Basis basis;
	Vector3 plek;
	Vector3 operator*(const Vector3& p) const { return basis * p + plek; }
	Stand3 operator*(const Stand3& o) const { return {basis * o.basis, basis * o.plek + plek}; }
};

}  // namespace vletspel
