// De hendel van het zwaard: met drie en vier man, over allebei de boegen, terwijl het zwaard op en neer gaat.
#include <array>
#include <cmath>
#include <cstdio>
#include <string>

#include "bemanning.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_zwaardhand(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double w) {
		if (!goed) mis++;
		std::printf("%s zwaardhand: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), w);
	};
	using P3 = std::array<double, 3>;
	const auto ver = [](const P3& a, const P3& b) { return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); };
	for (const int proef : {0, 1, 2, 3}) {
		const double koers = proef % 2 == 0 ? 80.0 : 250.0;
		const int aantal = proef < 2 ? 3 : 4;
		VletSpel s;
		if (!s.laad([&](const char* n) { return lees_los(spel, n); }).empty()) return 1;
		s.zet_boot(3);
		s.zet_windkracht(3.0);
		s.zet_start(-283.0, -351.0, koers);
		Invoer vaar;
		vaar.automaat = true;
		vaar.koers_doel = koers;
		Invoer erbij = vaar, zwaard = vaar;
		erbij.scouts = zwaard.zwaard = true;
		if (aantal == 4) s.verder(1.0 / 60.0, erbij);
		for (int i = 0; i < 300; i++) s.verder(1.0 / 60.0, vaar);
		const std::string naam = std::string(koers < 180.0 ? "over bakboord, " : "over stuurboord, ") + std::to_string(aantal) + " man, ";
		double schok = 0.0, naast = 0.0, rust = 9.0;
		int vast = 0;
		std::array<std::array<P3, 5>, 4> was{};
		for (int i = 0; i < 1300; i++) {
			s.verder(1.0 / 60.0, i == 5 || i == 650 ? zwaard : vaar);
			const Houding h = s.deel(HENDEL);
			const P3 greep{h.plek.x + 0.4 * h.y.x, h.plek.y + 0.4 * h.y.y, h.plek.z + 0.4 * h.y.z};
			double dichtst = 9.0;
			for (int m = 1; m < aantal; m++) {
				const Lijf& l = *s.opvarenden()[static_cast<size_t>(m)].lijf;
				const auto& n = l.stand_nu();
				const std::array<P3, 5> nu{l.palm_in(n, 0), l.palm_in(n, 1), l.enkel_in(n, 0), l.enkel_in(n, 1), l.hoofd_in(n)};
				auto& oud = was[static_cast<size_t>(m)];
				if (i > 0) for (const size_t k : {size_t(2), size_t(3), size_t(4)}) schok = std::fmax(schok, ver(nu[k], oud[k]));
				dichtst = std::fmin(dichtst, std::fmin(ver(nu[0], greep), ver(nu[1], greep)));
				oud = nu;
			}
			const double op = s.meters().zwaard;
			if (i > 700 && op > 0.2 && op < 0.7) naast = std::fmax(naast, dichtst), vast++;      // hij is er, en de hendel staat nog rechtop
			if (i > 1200) rust = std::fmin(rust, dichtst);
		}
		meld(vast > 30 && naast < 0.05, naam + "zijn hand zit aan de hendel zolang het zwaard beweegt, verste afstand in m", naast);
		meld(schok < 0.10, naam + "niemand schokt, grootste stap per beeld in m", schok);
		meld(rust > 0.25, naam + "daarna laat hij hem los, m van de hendel", rust);
	}
	return mis;
}
