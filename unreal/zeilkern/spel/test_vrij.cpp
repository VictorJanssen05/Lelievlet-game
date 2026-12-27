// De boten die rondvaren bij vrij zeilen: ze komen niet aan de kant of tegen elkaar, wijken voor je uit, en je krijgt hulp bij voorrang.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <set>

#include "vlet_spel.h"
#include "voorkeuren.h"

using namespace vletspel;

static double ver(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.z - b.z); }

int test_vrij(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s andere boten, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	constexpr double DT = 1.0 / 60.0;
	s.zet_windkracht(4.0);
	s.zet_start(-530.6, -61.6, 335.6);
	s.verder(DT, {});
	meld(s.anderen().empty(), "de tests varen op een lege plas", 0.0, 0.0);
	s.laat_rondvaren(true);
	s.verder(DT, {});
	double dichtst = 1e9;
	std::set<int> soorten{s.boot_nr()};
	for (const AndereBoot& a : s.anderen()) dichtst = std::min(dichtst, ver(a.boot.plek, s.boot().plek)), soorten.insert(a.vloot);
	meld(s.anderen().size() == 3 && dichtst > 150.0 && soorten.size() == 4, "drie, elk een eigen boot, en ver weg (m)", dichtst, static_cast<double>(soorten.size()));

	// vijf minuten: jij ligt midden op hun route
	s.zet_start(0.0, -80.0 + 160.0, 90.0);
	const size_t n = s.anderen().size();
	std::vector<Punt> was(n);
	std::vector<double> weg(n, 0.0);
	double samen = 1e9, bij_jou = 1e9, sprong = 0.0;
	int hulp = 0;
	for (int i = 0; i < 60 * 300; i++) {
		Invoer in;
		in.opnieuw = i % 1200 == 0;      // terug op je plek, je drijft anders weg
		s.verder(DT, in);
		const auto& alle = s.anderen();
		for (size_t k = 0; k < n; k++) {
			const Punt p = alle[k].boot.plek;
			if (i > 0) weg[k] += ver(p, was[k]), sprong = std::max(sprong, ver(p, was[k]));
			was[k] = p;
			bij_jou = std::min(bij_jou, in.opnieuw || i % 1200 < 300 ? 1e9 : ver(p, s.boot().plek));
			for (size_t j = 0; j < k; j++) samen = std::min(samen, ver(p, alle[j].boot.plek));
		}
		hulp += !s.meters().voorrang.empty();
	}
	const double minst = *std::min_element(weg.begin(), weg.end()) / 300.0;
	meld(minst > 1.0 && sprong < 0.1, "ze varen door (m/s van de traagste, grootste stap in m)", minst, sprong);
	meld(samen > 4.0, "ze raken elkaar niet (m)", samen, 0.0);
	meld(bij_jou > 2.0, "ze wijken voor jou (m)", bij_jou, 0.0);
	meld(hulp > 60, "hulp bij voorrang (s in beeld)", hulp / 60.0, 0.0);

	zet_voorkeur(ANDERE_BOTEN, 1.0);
	s.verder(DT, {});
	meld(s.anderen().size() == 1, "je kiest zelf hoeveel", static_cast<double>(s.anderen().size()), 0.0);
	zet_voorkeur(ANDERE_BOTEN, 3.0);
	s.laat_rondvaren(false);
	s.verder(DT, {});
	meld(s.anderen().empty() && s.meters().voorrang.empty(), "en weg is weg", 0.0, 0.0);
	s.zet_start(-530.6, -61.6, 335.6);
	return mis;
}
