// Wat er behalve boten en water in beeld is: spetters en windstrepen. Berekend in vlet_effect.cpp, getekend in VletEffect.cpp.
#pragma once
#include <vector>

#include "uitleg.h"

namespace vletspel {

/// Een druppel: een rond vlekje van maat m doorsnee dat altijd naar de camera kijkt.
struct Spat {
	Punt plek;
	double maat = 0.0, dekking = 0.0;
};
/// Een dun streepje in de lucht, met de wind mee.
struct Windstreep {
	Punt a, b;
};

struct EffectBeeld {
	std::vector<Spat> spatten;          // alleen wat er nu is
	std::vector<Windstreep> strepen;    // leeg als ze uit staan
	double streep_dekking = 0.0;
};

/// De bamischijven van het balkon (frituur.h), op de kaart: in handen en in de lucht, en de vlekken die ze achterlaten.
struct FrituurBeeld { std::vector<Houding> schijven, vlekken; };

}  // namespace vletspel
