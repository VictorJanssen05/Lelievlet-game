// Wat de tests van het slepen delen: een speler in een motorboot, en boten op een rij.
#pragma once
#include <cmath>
#include <cstdio>

#include "../boten/vloot.h"
#include "lees_los.h"
#include "test_klusser.h"

using namespace vletspel;
using klusproef::Speler;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s slepen: %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
double ver(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.z - b.z); }
enum { RIB, BALDUR, THOR, AVONTUUR, JEUGD };
constexpr double GRADEN = 57.29577951308232;

struct Proef : Speler {
	explicit Proef(const std::string& map, int gebied = 0) {
		kijk(s.laad([&](const char* n) { return lees_los(map, n); }, gebied).empty(), "het spel laadt");
		s.zet_windkracht(2.0);
	}
	void tijd(double t) { stap(static_cast<int>(t * 60.0)); }
	void knop(bool Invoer::*welke) { druk([&](Invoer& i) { i.*welke = true; }); }
	/// Losgooien: de knop een dikke tel ingedrukt houden.
	void houd(bool Invoer::*welke = &Invoer::vastmaken) {
		in.vast_houd = true;
		knop(welke);
		tijd(1.3);
		in.vast_houd = false;
		tijd(0.1);
	}
	/// Leg motorboot voor vlak voor motorboot achter, met de achterkant naar hem toe, en stap in de voorste.
	void op_een_rij(int voor, int achter, double afstand) {
		s.leg_motorboot(achter, 0.0, 60.0, 90.0);
		s.leg_motorboot(voor, afstand, 60.0, 90.0);
		if (voor == AVONTUUR) knop(&Invoer::vastmaken);
		tijd(0.2);
	}
	/// Sleep een tijd en geef de vaart aan het eind.
	double sleep(double t) {
		in.gas = 1.0;
		tijd(t);
		in.gas = 0.0;
		return s.meters().vaart_ms;
	}
};

const char* const NAAM[] = {"RIB", "Baldur", "Thor", "Avontuur"};
}  // namespace
