// Het houtwerk in de botenloods waar je zelf aan kunt klussen: de giek op de schragen en de riem op de werkbank (scripts/world/loods_hout.gd).
// Assen van een stuk: x langs het hout, y omhoog, z naar de kant waar je staat; 0 is het midden.
#pragma once
#include "romp_vorm.h"

namespace eigen {

enum HoutStuk { HOUT_GIEK, HOUT_RIEM, HOUTSTUKKEN };

struct HoutInfo {
	const char* naam;                  // het model heet loods_<naam>
	uint32_t kleur;                    // sRGB, van gelakt hout
	double a, d, hoog, half;           // m: het midden op het terrein, hoogte boven de kade, en de halve lengte
	double oud[2];                     // m langs het hout: daar is bij het begin de lak kapot
};
extern const HoutInfo HOUT_INFO[HOUTSTUKKEN];

/// De buitenkant, als losse driehoeken voor Romp::zet.
Vel hout_vorm(HoutStuk stuk);
/// Wat er bij het begin aan te doen is. zaad: elke keer anders.
Schade oud_hout(HoutStuk stuk, int zaad);

}  // namespace eigen
