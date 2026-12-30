// Een plek op de kaart waar een tros omheen kan: een paal, een bolder op de kade of langs de kolk van een sluis, of een bolder van de Avontuur op zijn
// eigen steiger. Ze worden gezocht in vastpunten.cpp; waar ze staan komt uit palen.h (gereedschap/palen.py) en route/sluizen.cpp.
#pragma once
#include "../bron/gd.h"

namespace vletspel {

struct Vastpunt {
	zeil::Vector3 wal, bolder;                // waar de lus komt; bij een sluis de rand van de kade, en dan is bolder de bolder zelf
	double straal = 0.0;                      // m
	bool er = false, sluis = false, ijzer = false;      // ijzer: een bolder
	const char* om() const { return ijzer || sluis ? " om de bolder" : " om de paal"; }
	const zeil::Vector3& plek() const { return sluis ? bolder : wal; }      // waar hij te zien is
};

}  // namespace vletspel
