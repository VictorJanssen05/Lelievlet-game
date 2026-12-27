// Vastmaken aan een steiger en aan een paal, bij rustige en harde wind: de boot blijft liggen en kan weer weg.
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

static double ver(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.z - b.z); }

static void vaar(VletSpel& s, double t, const Invoer& in) {
	for (int i = 0; i < static_cast<int>(t * 60.0); i++) s.verder(1.0 / 60.0, in);
}

int test_aanleggen(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s aanleggen, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	Invoer vast, strijk, niets;
	vast.vastmaken = true;
	strijk.hijs_groot = strijk.hijs_fok = true;
	const auto tik = [&](const Invoer& in) { s.verder(1.0 / 60.0, in); };

	// midden op de plas kan het niet
	s.zet_start(-283.0, -351.0, 73.0);
	tik(vast);
	meld(s.meters().vast == 0 && s.meters().kan_vast == 0, "open water", s.meters().vast, s.meters().kan_vast);

	for (const double bft : {3.0, 6.0}) {
		// langs de lange steiger van Maasgroep 18, met de zeilen neer
		s.zet_windkracht(bft);
		s.zet_start(-541.3, -73.7, 138.4);
		tik(strijk);
		for (int i = 0; i < 1200 && (s.meters().vaart_kn > 0.9 || s.meters().kan_vast == 0); i++) tik(niets);
		const int kan = s.meters().kan_vast;
		tik(vast);
		vaar(s, 5.0, niets);      // hij komt schuin aan en zwaait eerst langszij
		const Punt begin = s.boot().plek;
		double weg = 0.0, snel = 0.0;
		for (int i = 0; i < 60 * 40; i++) {
			tik(niets);
			weg = std::fmax(weg, ver(begin, s.boot().plek));
			if (i > 60 * 30) snel = std::fmax(snel, s.meters().vaart_kn);
		}
		meld(kan == 1 && s.meters().vast == 1 && weg < 1.5 && snel < 0.8, bft < 4.0 ? "steiger bij 3 Bft (m verschoven, knopen)" : "steiger bij 6 Bft (m verschoven, knopen)", weg, snel);
		tik(vast);
		meld(s.meters().vast == 0, "steiger los", s.meters().vast, 0.0);

		// met de neus aan een paal bij het eilandje: hij draait in de wind en ligt vrij
		s.zet_start(-505.35 - 2.7, -10.3 - 3.6, 143.0);      // de paal recht vooruit, tegen de wind in
		tik(strijk);
		for (int i = 0; i < 600 && s.meters().kan_vast != 2; i++) tik(niets);
		const int paal = s.meters().kan_vast;
		tik(vast);
		weg = 0.0;
		for (int i = 0; i < 60 * 60; i++) {
			tik(niets);
			weg = std::fmax(weg, ver({-505.35, 0.0, -10.3}, s.boot().plek));
		}
		meld(paal == 2 && s.meters().vast == 2 && weg < 6.5, bft < 4.0 ? "paal bij 3 Bft (m van de paal, hoek met de wind)" : "paal bij 6 Bft (m van de paal, hoek met de wind)", weg, s.meters().wind_hoek);
		tik(vast);
		vaar(s, 20.0, niets);
		meld(s.meters().vast == 0 && ver({-505.35, 0.0, -10.3}, s.boot().plek) > weg - 6.0, "paal los (m van de paal)", ver({-505.35, 0.0, -10.3}, s.boot().plek), 0.0);
	}
	s.zet_windkracht(4.0);

	// hier begint hij met zijn boeg voorbij het midden van de kop van de steiger: hij moet er vanzelf uit komen
	s.zet_start(-530.6, -61.6, 335.6);
	tik(strijk);
	vaar(s, 20.0, niets);
	const Houding na = s.boot();
	double diep = 9.0;      // m van de hartlijn van de steiger, aan de kant waar zijn midden is
	for (const double l : {2.8, 1.5, 0.0, -1.5, -2.7}) diep = std::fmin(diep, 0.911 * (na.plek.x + na.x.x * l + 531.01) + 0.413 * (na.plek.z + na.x.z * l + 65.76));
	meld(diep > 0.7, "uit de steiger geduwd (m van het midden)", diep, 0.0);
	return mis;
}
