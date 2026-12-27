// Een boot die voorbij het midden van een steiger steekt, komt er zelf niet meer uit. Dit duwt hem rustig terug (vlet_laden.cpp).
#pragma once
#include <vector>

#include "../bron/boat_physics.h"

namespace vletspel {

struct Klemmen {
	struct Klem { zeil::Vector2 a, b; double kant; };      // de steiger, en aan welke zijde de boot eruit moet
	std::vector<Klem> nu;
	zeil::Variant hier = zeil::Variant::lijst({});         // de vormen dicht bij de boot, zoals ze op de kaart staan
	void duw_uit_steiger(zeil::BoatPhysics& vlet);
};

}  // namespace vletspel
