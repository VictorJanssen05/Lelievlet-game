// Andere boten verstoren de wind: harder en ruimer aan lijboeg, vuil en zwakker erachter (scripts/physics4/p4_fleet_wind.gd).
#pragma once
#include <vector>

#include "lichte_boot.h"

namespace boten {

/// De wind bij een boot op x (noord), y (oost) met koers psi; wx, wy = snelheid waar de wind heen waait.
Vector2 vuile_wind(double wx, double wy, double x, double y, double psi, const std::vector<Buur>& buren);

}  // namespace boten
