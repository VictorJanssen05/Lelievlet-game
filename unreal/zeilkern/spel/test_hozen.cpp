// Hozen in beeld: in de vlet en de schouw, over allebei de boegen, met drie en vier man aan boord.
#include <array>
#include <cmath>
#include <cstdio>
#include <string>

#include "lees_los.h"
#include "stand3.h"
#include "vlet_spel.h"

using namespace vletspel;
using namespace zeil;

namespace {
Vector3 p(const std::array<double, 3>& a) { return Vector3(a[0], a[1], a[2]); }
}

int test_hozen(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double w) {
		if (!goed) mis++;
		std::printf("%s hozen: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), w);
	};
	for (const int proef : {0, 1, 2, 3, 4, 5}) {
		const bool schouw = proef % 2 == 1;
		const double koers = proef < 2 ? 80.0 : 250.0;
		const int aantal = proef < 4 ? 3 : 4;
		VletSpel s;
		const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); });
		if (!fout.empty()) return 1;
		s.zet_boot(schouw ? 6 : 3);
		s.zet_windkracht(3.0);
		s.zet_start(-283.0, -351.0, koers);
		Invoer vaar;
		vaar.automaat = true;
		vaar.koers_doel = koers;
		const auto tik = [&](int n, Invoer in) { for (int i = 0; i < n; i++) s.verder(1.0 / 60.0, in); };
		Invoer erbij = vaar, hoos = vaar;
		erbij.scouts = hoos.hozen = true;
		if (aantal == 4) tik(1, erbij);
		tik(300, vaar);
		const auto& wie = s.opvarenden();
		const bool stuurboord = wie[0].lijf->heup_in(wie[0].lijf->stand_nu())[2] > 0.0;
		const std::string naam = std::string(schouw ? "schouw, " : "vlet, ") + (stuurboord ? "over bakboord, " : "over stuurboord, ") + std::to_string(aantal) + " man, ";
		const Vector3 rust = vec(s.deel(PUTS).plek);
		s.giet(150.0);
		tik(1, hoos);
		double schok = 0.0, naast = 0.0, laagst = 9.0, hoogst = 0.0, buiten = 0.0, hoofd = -9.0, dichtst = 9.0;
		std::array<std::array<Vector3, 5>, 4> was;
		int nr = 0, kwijt = 0;
		for (int i = 0; i < 60 * 14; i++) {
			s.giet(150.0);
			tik(1, vaar);
			const Stand3 puts = stand(s.deel(PUTS));
			std::array<std::array<Vector3, 5>, 4> nu;
			for (int m = 1; m < aantal; m++) {
				const Lijf& l = *wie[static_cast<size_t>(m)].lijf;
				const auto& h = l.stand_nu();
				nu[static_cast<size_t>(m)] = {p(l.palm_in(h, 0)), p(l.palm_in(h, 1)), p(l.enkel_in(h, 0)), p(l.enkel_in(h, 1)), p(l.hoofd_in(h))};
				if (i > 0) for (size_t k = 0; k < 5; k++) schok = maxf(schok, nu[static_cast<size_t>(m)][k].distance_to(was[static_cast<size_t>(m)][k]));
			}
			was = nu;
			if (i == 200) for (int m = 1; m < aantal; m++) if (nu[static_cast<size_t>(m)][0].distance_to(puts.plek) < 0.4) nr = m;
			if (i <= 200 || nr == 0) continue;
			const auto& ik = nu[static_cast<size_t>(nr)];
			for (const double kant : {-1.0, 1.0}) naast = maxf(naast, minf(ik[0].distance_to(puts * Vector3(0.0, 0.165, 0.135 * kant)), ik[1].distance_to(puts * Vector3(0.0, 0.165, 0.135 * kant))));
			for (const double a : {0.0, 1.57, 3.14, 4.71}) laagst = minf(laagst, (puts * Vector3(0.09 * std::cos(a), 0.0, 0.09 * std::sin(a))).y - rust.y), laagst = minf(laagst, (puts * Vector3(0.13 * std::cos(a), 0.24, 0.13 * std::sin(a))).y - rust.y);
			hoogst = maxf(hoogst, puts.plek.y);
			if (puts.basis.kolom(1).y < 0.0) buiten = maxf(buiten, std::fabs((puts * Vector3(0.0, 0.24, 0.0)).z)), kwijt += (puts.basis.kolom(1).z > 0.0) == stuurboord;
			hoofd = maxf(hoofd, ik[4].y - s.deel(GIEK).plek.y);
			for (int m = 1; m < aantal; m++) if (m != nr) dichtst = minf(dichtst, std::hypot(ik[4].x - nu[static_cast<size_t>(m)][4].x, ik[4].z - nu[static_cast<size_t>(m)][4].z));
		}
		meld(nr > 0, naam + "er zit iemand met zijn handen aan de puts, wie", nr);
		meld(schok < 0.10, naam + "niets schokt, grootste stap per beeld in m", schok);
		meld(naast < 0.05, naam + "allebei zijn handen houden de rand vast, verste afstand in m", naast);
		meld(laagst > -0.03 && laagst < 0.06, naam + "hij schept op de vloer en niet erdoorheen, laagste punt in m", laagst);
		meld(hoogst > 0.5 && buiten > 0.6 && kwijt == 0, naam + "hij gooit het hoog aan lij overboord, rand van de puts uit het midden in m", buiten);
		meld(hoofd < -0.05, naam + "zijn hoofd blijft onder de giek, m erboven", hoofd);
		meld(dichtst > 0.40, naam + "hij zit niemand in de weg, afstand tussen hun hoofden in m", dichtst);
		tik(1, hoos);
		tik(180, vaar);
		meld(vec(s.deel(PUTS).plek).distance_to(rust) < 1e-6, naam + "daarna staat de puts weer op zijn plek, m ernaast", vec(s.deel(PUTS).plek).distance_to(rust));
	}
	return mis;
}
