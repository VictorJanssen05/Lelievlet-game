// De vaarroute van de Kralingse Plas naar de Coolhaven: de oever, en de golven en de luwte per plek. Naar scripts/world/route/vaarroute.gd.
// Hoogte 0 is het water van de plas; de Boezem en de Schie staan hoger (sluizen.h).
#pragma once
#include <functional>
#include <vector>

#include "bruggen.h"
#include "sluizen.h"

namespace route {

constexpr double RAND_X = -1200.0;      // ten westen hiervan geldt deze kaart, daarbinnen die van de plas

class Vaarroute {
public:
	using Oever = std::function<double(double, double)>;      // m tot de oever, onder 0 is water; ook op de plas
	/// Bron/route.json (al ingelezen) en Bron/route.bin, gemaakt met gereedschap/export_route.gd.
	bool lees(const Variant& kop, const std::string& bin);
	double land_sdf(double x, double z) const;
	/// Kanaal 0 deining, 1 luwte, 2 golfhoogte, 3 golftijd.
	double lees_amp(double x, double z, int kanaal) const;
	void reken_luwte(const Oever& oever, double wind_van);
	void reken_golven(const Oever& oever, double u10, const Vector2& bereik, double wind_van);

	Sluizen sluizen;
	Bruggen bruggen;
	Variant geul;                                  // vakjes van de plas die hier dieper zijn: [nummer, m]
	std::vector<Vector2> lijn;                     // het midden van de vaarweg
	double x0 = 0.0, z0 = 0.0, cel = 1.0, golf_cel = 20.0;
	int nx = 0, nz = 0, gx = 0, gz = 0;            // vakjes van de oever en van de golven
	std::vector<float> sdf, amp;                   // amp: 4 getallen per vak

private:
	struct Cel { int i, j; double x, z; };         // golfvak met water erin
	std::vector<Cel> cellen;
	void naar_land();
};

}  // namespace route
