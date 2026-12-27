// De vloot van de laadfilm: vaart iedereen, raakt niemand elkaar, en blijft de eerste vlet boven de balk in beeld?   test_spel <spel> <map> film
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <map>
#include <string>
#include <vector>

#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_film(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s Film, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	VletSpel s;
	if (!s.laad([&](const char* n) { return lees_los(spel, n); }, 0).empty()) return 1;
	s.begin_film();
	Invoer in;
	in.automaat = true;
	in.koers_doel = 315.0;
	double min_x = 9.0, max_x = -9.0, min_y = 9.0, max_y = -9.0, dichtst = 1e9, sprong = 0.0;
	std::string wie;
	std::vector<std::string> wie_is;
	std::vector<double> gevaren;
	std::map<std::string, double> paren;      // zo dicht kwamen ze bij elkaar
	std::vector<Punt> was;
	Punt oog_was;
	std::printf("       windkracht %.2f\n", s.meters().windkracht);
	meld(!s.motorboten().empty() && s.film_oog().zichtbaar, "de drone hangt klaar");
	int opnames = 0, beelden = 0, in_beeld = 0;
	while (!s.film_klaar() && beelden < 3000) {
		if (s.film_tijd() >= 0.0) opnames++;      // zo telt VletLaadfilm.cpp ze ook
		s.verder(1.0 / 30.0, in);
		std::vector<std::pair<std::string, Punt>> alles = {{"Draak", s.boot().plek}};
		for (const AndereBoot& a : s.anderen()) alles.push_back({"zeiler " + std::to_string(a.vloot), a.boot.plek});
		for (const MotorBeeld& m : s.motorboten()) if (m.zichtbaar && m.bemand) alles.push_back({m.sleutel, m.boot.plek});
		if (was.size() != alles.size()) was.clear(), gevaren.assign(alles.size(), 0.0);
		const Houding o = s.film_oog();
		for (size_t i = 0; i < alles.size(); i++) {
			const Punt p = alles[i].second;
			if (!was.empty()) gevaren[i] += std::hypot(p.x - was[i].x, p.z - was[i].z);
			for (size_t k = 0; k < i && s.film_tijd() > 0.0; k++) {
				const double d = std::hypot(p.x - alles[k].second.x, p.z - alles[k].second.z);
				double& paar = paren[alles[i].first + " en " + alles[k].first];
				if (paar == 0.0 || d < paar) paar = d;
				if (d < dichtst) dichtst = d, wie = alles[i].first + " en " + alles[k].first + " na " + std::to_string(static_cast<int>(s.film_tijd())) + " s";
			}
			// waar op het scherm, -1 tot 1; het beeld is 40 graden hoog
			const double dx = p.x - o.plek.x, dy = p.y + 2.5 - o.plek.y, dz = p.z - o.plek.z;
			const double voor = dx * o.x.x + dy * o.x.y + dz * o.x.z, op = dx * o.y.x + dy * o.y.y + dz * o.y.z, rechts = dx * o.z.x + dy * o.z.y + dz * o.z.z;
			const double sx = rechts / voor / 0.364 * 9.0 / 16.0, sy = op / voor / 0.364;
			if (i == 0 && s.film_tijd() >= 0.0) min_x = std::fmin(min_x, sx), max_x = std::fmax(max_x, sx), min_y = std::fmin(min_y, sy), max_y = std::fmax(max_y, sy);
			if (s.film_tijd() > 20.0 && s.film_tijd() < 20.04 && voor > 0.0 && std::fabs(sx) < 1.0 && std::fabs(sy) < 1.0) in_beeld++;
		}
		if (beelden > 0) sprong = std::fmax(sprong, std::sqrt(std::pow(o.plek.x - oog_was.x, 2) + std::pow(o.plek.y - oog_was.y, 2) + std::pow(o.plek.z - oog_was.z, 2)));
		oog_was = o.plek;
		wie_is.clear();
		for (const auto& a : alles) wie_is.push_back(a.first);
		was.clear();
		for (const auto& a : alles) was.push_back(a.second);
		beelden++;
	}
	for (size_t i = 0; i < gevaren.size(); i++) std::printf("       %-10s %6.1f m, eind %.0f %.0f\n", wie_is[i].c_str(), gevaren[i], was[i].x, was[i].z);
	for (const auto& [wie_, d] : paren) if (d < 9.0) std::printf("       %s: %.1f m\n", wie_.c_str(), d);
	meld(gevaren.size() == 13, "dertien boten varen mee", static_cast<double>(gevaren.size()));
	meld(*std::min_element(gevaren.begin(), gevaren.end()) > 30.0, "iedereen vaart (minste en meeste m)", *std::min_element(gevaren.begin(), gevaren.end()), *std::max_element(gevaren.begin(), gevaren.end()));
	meld(dichtst > 6.0, "niemand raakt elkaar: " + wie + " (m)", dichtst);
	meld(min_x > -0.6 && max_x < 0.6, "de eerste vlet blijft in het midden", min_x, max_x);
	meld(min_y > -0.65 && max_y < 0.6, "en boven de balk", min_y, max_y);
	meld(sprong < 0.3, "de drone vliegt vloeiend (m per beeld)", sprong);
	meld(in_beeld >= 8, "zoveel boten in beeld na 20 s", in_beeld);
	meld(opnames >= 930 && opnames < 935, "genoeg beelden voor laadfilm.sh", opnames);
	return mis;
}
