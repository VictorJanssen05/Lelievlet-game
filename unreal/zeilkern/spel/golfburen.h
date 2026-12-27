// De golven van de boten om je heen: te zien op het water, en je eigen vlet deint erop mee (scripts/physics/golf_sporen.gd).
#pragma once
#include "hekgolf.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Golfburen {
	explicit Golfburen(Binnen& binnen) : b(binnen) {}
	/// Elk beeld: volgt de boten in de buurt. Geeft de golf van de boot waar je zelf in zit, met die van de buren erbij.
	Hekgolf& volg();
	/// Voor elke rekenstap: hoeveel hoger het water onder de vlet staat.
	void til();

private:
	static constexpr int PUNTEN = 15;          // van de romp, zie HullHydrostatics::patch_point
	struct Boot { Hekgolf hek; double x = 0.0, z = 0.0, vx = 0.0, vz = 0.0, t = -1.0; };
	Binnen& b;
	std::vector<Boot> boten;                   // zelfde volgorde als Binnen::anderen
	std::vector<const Hekgolf*> onder_vlet;    // wiens golven de vlet voelt
	double was[PUNTEN] = {}, naar[PUNTEN] = {};
	int stap = 0;
	bool vlak = true;
};

}  // namespace vletspel
