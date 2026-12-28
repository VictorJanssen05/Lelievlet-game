// Het kaartje rechts boven: er staan vlagen op, Tab maakt het groot of haalt het weg, en onderweg naar de Coolhaven is het er niet.
// Dat een parkoers er zelf een heeft, kijkt test_baanscherm.cpp na.
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"
#include "voorkeuren.h"

using namespace vletspel;

int test_minikaart(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s kaartje, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const double was = wil(KAARTJE);
	zet_voorkeur(KAARTJE, 1.0);
	s.zet_start(0.0, 0.0, 90.0);
	Invoer in;
	for (int i = 0; i < 60; i++) s.verder(1.0 / 60.0, in);
	const std::vector<MeterDing> k = s.kaartje(1920.0);
	double maat = 0.0, rechts = 0.0;
	for (const MeterDing& d : k) if (d.soort == MeterDing::PLAATJE) maat = d.punten[2], rechts = d.punten[0] + d.punten[2];
	meld(maat > 200.0 && rechts < 1920.0, "rechts boven (breed, rechter rand)", maat, rechts);
	size_t vakken = 0;
	for (const MeterDing& d : k) vakken += d.kleuren.size();
	meld(k.size() < 30 && vakken > 200, "met vlagen (vormen, vakken)", static_cast<double>(k.size()), static_cast<double>(vakken));
	in.kaart = true;
	s.verder(1.0 / 60.0, in);
	double groot = 0.0, thor = 0.0;
	for (const MeterDing& d : s.kaartje(1920.0)) if (d.soort == MeterDing::PLAATJE) groot = d.punten[2]; else if (d.tekst == "Thor") thor += 1.0;
	s.verder(1.0 / 60.0, in);
	meld(thor == 1.0, "groot staat de Thor erop, een keer", thor, 0.0);
	meld(groot > maat * 2.0 && s.kaartje(1920.0).empty(), "een keer Tab is groot, nog een keer is weg", groot, 0.0);
	s.verder(1.0 / 60.0, in);
	in.kaart = false;
	meld(!s.kaartje(1920.0).empty(), "en dan weer klein", wil(KAARTJE), 0.0);
	s.zet_start(-827.0, 127.6, 294.0);
	meld(s.kaartje(1920.0).empty(), "voorbij de sluis is het weg", 0.0, 0.0);
	s.zet_start(-541.3, -73.7, 138.4);
	zet_voorkeur(KAARTJE, was);
	return mis;
}
