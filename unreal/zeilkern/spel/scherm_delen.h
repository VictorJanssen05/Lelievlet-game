// Stukken die op meer schermen terugkomen: sterren en de pijl naar het doel.
#pragma once
#include "tekenlijst.h"

namespace vletspel {

/// Drie sterren, x = midden van de eerste. t >= 0: ze verschijnen één voor één, t s na het openen.
void sterren_rij(Doek& doek, double x, double y, double r, int aantal, double t = -1.0);
/// Rondje met een pijl; graden 0 = rechtdoor in beeld. De meters staan eronder.
void doel_pijl(Doek& doek, double x, double y, double graden, double meters);

}  // namespace vletspel
