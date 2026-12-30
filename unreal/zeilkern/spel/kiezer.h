// Zelf een punt uit een rij kiezen: een paal, of een bolder. Je kiest waar je naar kijkt, of je bladert met een knop; een keus met die knop blijft
// staan tot het punt buiten bereik is.
#pragma once
#include <vector>

#include "../bron/gd.h"

namespace vletspel {

struct Kiezer {
	/// Welke van deze punten het nu is, of -1. ik: waar hij staat; kijk: de kijkrichting zoals in LoopInvoer, of niets en dan de dichtste.
	/// stap: 1 de volgende met de klok mee, -1 de vorige.
	int kies(const std::vector<zeil::Vector3>& punten, const zeil::Vector3& ik, const double* kijk, int stap);
	void houd() { zelf = er; }                // deze blijft het, ook als je ergens anders heen kijkt
	void vergeet() { zelf = er = false; }
	bool zelf = false;                        // met de knop gekozen

private:
	bool er = false;
	zeil::Vector3 was;
};

}  // namespace vletspel
