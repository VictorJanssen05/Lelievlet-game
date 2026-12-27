// Wat er tijdens het varen op het scherm staat, als lijst van lijnen, vlakken en teksten. Unreal tekent de lijst (VletMeters.cpp).
#pragma once
#include <cstdint>
#include <string>
#include <vector>

#include "vlet_spel.h"

namespace vletspel {

/// Het scherm is altijd 1080 hoog; x en y tellen vanaf linksboven.
struct MeterDing {
	enum Soort { LIJN, VLAK, VAK, TEKST } soort = LIJN;
	uint32_t kleur = 0xFFFFFFFF;      // 0xRRGGBBAA
	std::vector<float> punten;        // x, y, ...; VLAK is bol, VAK is [x, y, breed, hoog]
	float maat = 2.0f;                // dikte, ronding van de hoeken of hoogte van de letters
	int uitlijnen = -1;               // tekst: -1 begint bij x, 0 staat midden op x, 1 eindigt bij x
	std::string tekst;                // UTF-8; y is de bovenkant
};

struct MeterVraag {
	double breed = 1920.0;
	bool uitleg = false;              // de toetsen erbij
	bool controller = false;          // de speler stuurt met een controller
	std::string bericht;              // net veranderd
	int fps = 0;                      // 0 = niet tonen
};

std::vector<MeterDing> meterbeeld(const Meters& m, const MeterVraag& v);

}  // namespace vletspel
