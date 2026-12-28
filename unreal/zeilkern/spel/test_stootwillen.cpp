// Stootwillen buiten hangen en weer binnen halen: met twee, drie en vier man, over allebei de boegen.
#include <array>
#include <cmath>
#include <cstdio>
#include <string>

#include "bemanning.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_stootwillen(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double w) {
		if (!goed) mis++;
		std::printf("%s stootwillen: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), w);
	};
	using P3 = std::array<double, 3>;
	const auto ver = [](const P3& a, const P3& b) { return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); };
	for (const int proef : {0, 1, 2, 3, 4, 5}) {
		const double koers = proef % 2 == 0 ? 80.0 : 250.0;
		const int aantal = proef < 2 ? 3 : proef < 4 ? 4 : 2;
		VletSpel s;
		if (!s.laad([&](const char* n) { return lees_los(spel, n); }).empty()) return 1;
		s.zet_boot(3);
		s.zet_windkracht(2.0);
		s.zet_start(-283.0, -351.0, koers);
		Invoer vaar;
		vaar.automaat = true;
		vaar.koers_doel = koers;
		Invoer erbij = vaar, wil = vaar;
		erbij.scouts = wil.stootwillen = true;
		for (int n = 3; n != aantal; n = n == 4 ? 2 : n + 1) s.verder(1.0 / 60.0, erbij);
		for (int i = 0; i < 300; i++) s.verder(1.0 / 60.0, vaar);
		const std::string naam = std::string(koers < 180.0 ? "over bakboord, " : "over stuurboord, ") + std::to_string(aantal) + " man, ";
		std::array<std::array<P3, 5>, 4> was{};
		std::array<P3, 4> wil_was{};
		for (const bool buiten : {true, false}) {
			double schok = 0.0, los = 0.0, dichtst = 9.0, klaar = 0.0;
			int beweegt = 0;
			for (int i = 0; i < 60 * 24; i++) {
				s.verder(1.0 / 60.0, i == 0 ? wil : vaar);
				std::array<std::array<P3, 5>, 4> nu;
				for (int m = 1; m < aantal; m++) {
					const Lijf& l = *s.opvarenden()[static_cast<size_t>(m)].lijf;
					const auto& n = l.stand_nu();
					nu[static_cast<size_t>(m)] = {l.palm_in(n, 0), l.palm_in(n, 1), l.enkel_in(n, 0), l.enkel_in(n, 1), l.hoofd_in(n)};
					if (i > 0) for (size_t k = 0; k < 5; k++) schok = std::fmax(schok, ver(nu[static_cast<size_t>(m)][k], was[static_cast<size_t>(m)][k]));
					for (int a = 1; a < m; a++) dichtst = std::fmin(dichtst, ver(nu[static_cast<size_t>(m)][4], nu[static_cast<size_t>(a)][4]));
				}
				was = nu;
				bool goed = true;
				for (int w = 0; w < 4; w++) {
					const Houding& h = s.deel(static_cast<Deel>(STOOTWIL + w));
					const P3 p{h.plek.x, h.plek.y, h.plek.z};
					goed &= std::fabs(std::fabs(p[2]) - (w < 2 ? (buiten ? 0.878 : 0.625) : (buiten ? 0.977 : 0.724))) < 1e-6;
					if (i > 1 && ver(p, wil_was[static_cast<size_t>(w)]) > 1e-5 && (aantal > 2 || w >= 2)) {
						double hand = 9.0;
						for (int m = 1; m < aantal; m++) for (size_t k = 0; k < 2; k++) hand = std::fmin(hand, ver(nu[static_cast<size_t>(m)][k], p));
						los = std::fmax(los, hand);
						beweegt++;
					}
					wil_was[static_cast<size_t>(w)] = p;
				}
				if (!goed) klaar = i / 60.0;
			}
			const std::string wat = naam + (buiten ? "naar buiten: " : "naar binnen: ");
			meld(klaar < 14.0 && beweegt > 100, wat + "na zoveel s hangen ze goed", klaar);
			meld(los < 0.06, wat + "de hand die hem tilt houdt hem vast, verste afstand in m", los);
			meld(schok < 0.10, wat + "niemand schokt, grootste stap per beeld in m", schok);
			meld(aantal == 2 || dichtst > 0.30, wat + "afstand tussen hun hoofden in m", dichtst);
		}
	}
	return mis;
}
