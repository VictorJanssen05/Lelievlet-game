// Het kaartje rechts boven: er staan vlagen op, Tab maakt het groot of haalt het weg, en onderweg naar de Coolhaven schuift het mee.
// Dat een parkoers er zelf een heeft, kijkt test_baanscherm.cpp na.
#include <cmath>
#include <cstdio>
#include <cstdlib>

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
	const auto bord = [&](const std::string& begin) {      // het getal achter een naam, -1 als die er niet staat
		s.verder(1.0 / 60.0, in);
		for (const MeterDing& d : s.kaartje(1920.0)) if (d.soort == MeterDing::TEKST && d.tekst.rfind(begin, 0) == 0) return d.tekst.size() > begin.size() ? std::atof(d.tekst.c_str() + begin.size()) : 0.0;
		return -1.0;
	};
	const double ver = bord("Coolhaven ");
	meld(ver > 6.0 && ver < 12.0, "voorbij de sluis staat er hoe ver de Coolhaven is (km)", ver, 0.0);
	// de namen staan nooit over de boot of over elkaar: vlak achter het Kralingseverlaat, in de Schie en vlak voor de Coolhaven
	for (const Punt& p : {Punt{-870.0, 0.0, 118.0}, Punt{-900.0, 0.0, 112.0}, Punt{-1200.0, 0.0, -283.0}, Punt{-5324.0, 0.0, 1558.0}, Punt{-3794.0, 0.0, 2918.0}}) {
		s.zet_start(p.x, p.z, 278.0);
		s.verder(1.0 / 60.0, in);
		std::vector<MeterDing> borden;
		double bx = 0.0, by = 0.0;
		for (const MeterDing& d : s.kaartje(1920.0)) {
			if (d.soort == MeterDing::TEKST && (d.tekst.rfind("Plas ", 0) == 0 || d.tekst.rfind("Coolhaven ", 0) == 0)) borden.push_back(d);
			if (d.soort == MeterDing::VLAK && d.punten.size() == 6) bx = (d.punten[0] + d.punten[2] + d.punten[4]) / 3.0, by = (d.punten[1] + d.punten[3] + d.punten[5]) / 3.0;      // het pijltje van de boot
		}
		bool los = !borden.empty() && bx > 0.0;
		for (const MeterDing& d : borden) los = los && (d.punten[1] > by + 6.0 || d.punten[1] + 22.0 < by - 6.0 || d.punten[0] > bx + 10.0 || d.punten[0] + 90.0 < bx);
		if (borden.size() > 1) los = los && (std::fabs(borden[0].punten[1] - borden[1].punten[1]) > 23.0 || std::fabs(borden[0].punten[0] - borden[1].punten[0]) > 110.0);
		meld(los, "de namen staan los van de boot en van elkaar (x, aantal)", p.x, static_cast<double>(borden.size()));
	}
	s.zet_start(-4650.0, 2820.0, 215.0);
	const double dicht = bord("Coolhaven "), terug = bord("Plas ");
	meld(dicht > 0.0 && dicht < 2.0 && terug > ver - 2.0, "vlak bij de Coolhaven (km heen, km terug)", dicht, terug);
	size_t strepen = 0;
	bool binnen = true;
	for (const MeterDing& d : s.kaartje(1920.0)) if (d.soort == MeterDing::VAKKEN) {
		strepen = d.kleuren.size();
		for (size_t i = 0; i < d.punten.size(); i += 2) binnen = binnen && d.punten[i] >= d.punten[0] && d.punten[i] <= d.punten[2] && d.punten[i + 1] >= d.punten[1] && d.punten[i + 1] <= d.punten[3];
	}
	meld(strepen > 40 && strepen < 1500 && binnen, "met het water eromheen, netjes binnen de rand (stroken)", static_cast<double>(strepen), binnen);
	zet_voorkeur(KAARTJE, 2.0);
	meld(bord("Bergsluis") == 0.0 && bord("Coolhaven") == 0.0 && bord("Kralingse Plas") == 0.0, "groot staat de hele route erop", 0.0, 0.0);
	s.zet_start(-541.3, -73.7, 138.4);
	zet_voorkeur(KAARTJE, was);
	return mis;
}
