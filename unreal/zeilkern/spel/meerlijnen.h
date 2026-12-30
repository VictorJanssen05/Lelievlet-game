// Waar de landvasten van een motorboot heen gaan zoals hij nu ligt; onthouden tot hij verschuift (meerlijnen.cpp).
#pragma once
#include <vector>

#include "../boten/trossen.h"

namespace vletspel {

struct Meerlijnen {
	struct Lijn { zeil::Vector3 oog, wal; double straal = 0.0; };      // in de boot, en op de kaart; m, van de paal of de lus
	bool gezocht = false, oud = true;      // oud: de lijnen passen nog niet bij deze plek
	zeil::Vector3 plek;            // daar lag hij toen, en zijn koers in rad
	double koers = 0.0;
	boten::Ligging waar;
	std::vector<Lijn> lijnen;      // van een kleine boot; de Avontuur heeft Trossen
};

}  // namespace vletspel
