// De golven van de boten om je heen: te zien op het water, en de vlet en de motorboten deinen erop mee (scripts/physics/golf_sporen.gd).
#pragma once
#include "hekgolf.h"
#include "vlet_binnen.h"

namespace vletspel {

/// Het water onder een motorboot op de golven van anderen. Hij is klein naast die golven, dus een vlak stuk volgt uit vijf punten.
/// achter, voor, breed: zijn romp, zie Motorplek.
boten::Motorboot::Golfvlak golf_onder(const std::vector<const Hekgolf*>& golven, const Vector3& plek, const Basis& stand, double achter, double voor, double breed);

struct VletSpel::Binnen::Golfburen {
	explicit Golfburen(Binnen& binnen) : b(binnen) {}
	/// Elk beeld: volgt de boten in de buurt. Geeft de golf van de boot waar je zelf in zit, met die van de buren erbij.
	Hekgolf& volg();
	/// Voor elke rekenstap: hoeveel hoger het water onder de vlet staat, en hoe hoog en schuin onder de motorboten.
	void til();

private:
	static constexpr int PUNTEN = 15;          // van de romp, zie HullHydrostatics::patch_point
	struct Boot { Hekgolf hek; double x = 0.0, z = 0.0, vx = 0.0, vz = 0.0, t = -1.0; };
	struct Golf { const Hekgolf* hek; double x, z; };      // van wie, en waar die boot is
	/// Een motorboot die golven van anderen voelt.
	struct Drijver {
		std::vector<const Hekgolf*> onder;
		boten::Motorboot::Golfvlak was, naar;
		int stap = 0, elke = 1;                // hoeveelste stap sinds het meten, en na hoeveel weer
	};
	void til_vlet();
	void til_motorboot(size_t nr);
	Binnen& b;
	std::vector<Drijver> drijvers;             // zelfde volgorde als Binnen::motorboten
	std::vector<Boot> boten;                   // zelfde volgorde als Binnen::anderen
	std::vector<const Hekgolf*> onder_vlet;    // wiens golven de vlet voelt
	double was[PUNTEN] = {}, naar[PUNTEN] = {};
	int stap = 0;
	bool vlak = true;
};

}  // namespace vletspel
