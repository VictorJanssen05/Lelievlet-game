// Samen zeilen: waar de sloepen van andere mensen varen (spel/sloepen.h). De eerste speler in de lijst rekent ze uit en stuurt ze een paar keer
// per seconde; de server geeft ze door. Valt hij weg, dan gaat de volgende verder met wat hij het laatst hoorde.
#pragma once
#include <vector>

#include "pakje.h"

namespace net {

constexpr int SLOEPEN_MEEST = 2, SLOEP_RONDES = 3, SLOEP_FASEN = 6;

struct SloepStaat {
	int nr = 0;                            // de hoeveelste, 1 tot 255
	int rondje = 0, fase = 0, sluis = 0;   // welke weg, Sloepen::Fase, en hoe vaak hij al door de sluis is
	double m = 0.0, lig = 0.0;             // m langs zijn weg, en waar hij in de kolk ligt
	double x = 0.0, z = 0.0, yaw = 0.0, vaart = 0.0, draait = 0.0;
	int zin = 0, wie = 0;                  // wat iemand aan boord zegt (0 niets), en wie
};

struct SloepenStaat {
	double t = 0.0;                        // op de klok van het spel
	std::vector<SloepStaat> lijst;
};

/// soort: SLOEPEN of SLOEPEN_VAN.
Bytes pak_sloepen(int soort, const SloepenStaat& v);
bool lees_sloepen(const Bytes& b, SloepenStaat& v);

}  // namespace net
