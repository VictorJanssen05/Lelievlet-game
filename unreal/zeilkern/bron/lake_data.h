// De plas: waar is land en hoe diep is het. De berekening vraagt dit op; het spel (stap 3 van OVERSTAP.md) vult het in.
// Zonder plas (nullptr) vaar je op open water.
#pragma once
#include "gd.h"

namespace zeil {

class LakeData {
public:
	virtual ~LakeData() = default;
	/// Afstand tot de oever in m: onder 0 is water.
	virtual double land_sdf(double x, double z) const = 0;
	/// Richting waarin het land dichterbij komt.
	virtual Vector2 land_grad(double x, double z) const = 0;
	virtual bool heeft_diepte() const { return false; }
	/// Hoogte van de bodem (m, onder 0) op een plek met deze afstand tot de oever.
	virtual double bodem_op(double, double, double) const { return -2.6; }
};

}  // namespace zeil
