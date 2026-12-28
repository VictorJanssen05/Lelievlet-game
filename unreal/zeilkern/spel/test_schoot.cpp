// De schoten in beeld: van het blok door de hand naar de vloer, zonder rare knikken of sprongen, ook als er gevierd wordt of iemand van kant wisselt.
#include <algorithm>
#include <cmath>
#include <cstdio>

#include "lees_los.h"
#include "vlet_binnen.h"

using namespace vletspel;

static double ver(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.y - b.y, a.z - b.z); }

int test_schoot(const std::string& spel) {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s schoot: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	for (const int nr : {3, 6}) {
		VletSpel s;
		s.laad([&](const char* n) { return lees_los(spel, n); });
		s.zet_boot(nr);
		std::printf("  %s\n", s.schouw() ? "schouw" : "vlet");
		const double wind = s.meters().wind_uit;
		std::vector<Punt> was[2];
		double sprong = 0.0, laag = 9.0, eind = -9.0, zit = 0.0, los = 0.0, gat = 0.0;
		// aan welke kant de fokkenist zit
		const auto kant = [&]() { return s.opvarenden()[1].lijf->heup_in(s.opvarenden()[1].lijf->stand_nu())[2] > 0.0; };
		bool laatste = false;
		int keer = 0, rust[2] = {};      // rust: zoveel beelden zit hij al op zijn plek
		size_t aantal = 0;
		bool anders = false;
		for (int i = 0; i < 60 * 60; i++) {
			Invoer in;
			in.automaat = true;
			in.koers_doel = wind + (i / 1200 % 2 == 0 ? 90.0 : -90.0);
			s.verder(1.0 / 60.0, in);
			keer += i > 60 && kant() != laatste ? 1 : 0;
			laatste = kant();
			for (int q = 0; q < 2; q++) {
				const std::vector<Punt>& p = s.schoot(q).punten;
				if (aantal == 0) aantal = p.size();
				anders |= p.size() != aantal || !s.schoot(q).zichtbaar;
				if (i < 60) continue;      // eerst zitten ze nog niet
				double dichtst = 9.0;
				const auto& m = *s.opvarenden()[static_cast<size_t>(q)].lijf;
				rust[q] = std::fabs(m.heup_in(m.stand_nu())[2]) < 0.5 ? 0 : rust[q] + 1;      // onderweg laat hij los
				for (size_t k = 0; k < p.size(); k++) {
					if (was[q].size() == p.size()) sprong = std::fmax(sprong, ver(p[k], was[q][k]));
					if (k > 0) gat = std::fmax(gat, ver(p[k], p[k - 1]));
					laag = std::fmin(laag, p[k].y);
					for (int h = 0; h < 2; h++) {
						const auto palm = m.palm_in(m.stand_nu(), h);
						dichtst = std::fmin(dichtst, ver(p[k], {palm[0], palm[1], palm[2]}));
					}
				}
				if (rust[q] > 240) {
					zit += 1.0;
					los += dichtst > 0.05 ? 1.0 : 0.0;
					eind = std::fmax(eind, p.back().y);
				}
				was[q] = p;
			}
		}
		kijk(keer >= 1, "ze wisselen onderweg van kant (keer)", keer);
		kijk(!anders, "altijd te zien en evenveel punten", static_cast<double>(aantal));
		kijk(sprong < 0.12, "geen punt springt, grootste stap per beeld in m", sprong);
		kijk(gat < 0.45, "de punten liggen dicht genoeg bij elkaar, grootste stap langs het touw in m", gat);
		kijk(zit > 1500.0 && los < 0.05 * zit, "op hun plek hebben ze hem in de hand; vlak voor ze opstaan laten ze los (beelden, waarvan los)", zit, los);
		kijk(laag > -0.25 && eind < -0.04, "het losse eind ligt op de vloer, laagste punt en hoogste eind in m", laag, eind);
	}
	return mis;
}
