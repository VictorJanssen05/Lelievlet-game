// De plas: waar is land en hoe diep is het. De berekening vraagt dit op; het spel vult het in met spel/plas.h.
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
	/// m water op deze plek, en hoe breed het vaarwater dwars op het schip is. dwars: richting naar stuurboord, half: m halve breedte van het schip.
	virtual void vaarwater(double, double, const Vector2&, double, double, double&, double&) const {}
	/// De vaarroute achter de sluis (route/vaarroute.h): kan het water hier op een andere hoogte staan, en zijn er lage bruggen?
	virtual bool op_route(double) const { return false; }
	/// Hoogte van het water zonder golven op tijd t.
	virtual double peil(double, double, double) const { return 0.0; }
	/// N waarmee het water van een sluis die werkt een boot meetrekt.
	virtual Vector2 stroom(const Vector2&, double) const { return Vector2(); }
	virtual bool onder_brug(const Vector2&) const { return false; }
	/// Kracht van een lage brug op een staande mast op deze plek, met deze snelheid.
	virtual Vector2 mast_kracht(const Vector2&, const Vector2&) const { return Vector2(); }
};

}  // namespace zeil
