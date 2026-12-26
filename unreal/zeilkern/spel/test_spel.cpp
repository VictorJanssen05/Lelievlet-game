// Legt VletSpel naast het Godot-spel (unreal/gereedschap/meetspel.gd): elk onderdeel, beide zeilen en het water.
//   test_spel <map van het spel> <map met spel_godot.json>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <map>
#include <sstream>

#include "../bron/gd.h"
#include "vlet_spel.h"

using namespace vletspel;

static std::string lees(const std::string& naam) {
	std::ifstream f(naam, std::ios::binary);
	std::stringstream s;
	s << f.rdbuf();
	return s.str();
}

static void erbij(std::vector<double>& r, const Punt& p) { r.insert(r.end(), {p.x, p.y, p.z}); }
static std::vector<double> rij(const Houding& h) {
	std::vector<double> r;
	for (const Punt& p : {h.x, h.y, h.z, h.plek}) erbij(r, p);
	return r;
}

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1];
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) {
		const std::string naam = n;
		return lees(spel + (naam == "vlet.json" || naam == "scene.json" ? "/unreal/LelievletUnreal/Bron/" : "/data/") + naam);
	});
	if (!fout.empty()) { std::printf("niet gelezen: %s\n", fout.c_str()); return 2; }
	const zeil::Variant goud = zeil::Variant::lees_json(lees(std::string(argv[2]) + "/spel_godot.json"));
	const double grens = 1e-4;      // m
	int mis = 0;
	int64_t nr = 0;
	for (int i = 0; i <= 600; i++) {
		Invoer in;
		in.automaat = true;
		in.koers_doel = 80.0;
		in.hijs_groot = in.zwaard = i == 300;
		s.verder(1.0 / 60.0, in);
		if (s.laatste_stappen() != 1) { std::printf("[FOUT] %d stappen in een beeld\n", s.laatste_stappen()); return 1; }
		if (i != 300 && i != 341 && i != 600) continue;      // het beeld loopt een stap achter op de berekening
		std::map<std::string, std::vector<double>> ik;
		ik["boot"] = rij(s.boot());
		for (int d = GIEK; d <= VAAN; d++) ik[DEEL_NAAM[d]] = rij(s.deel(static_cast<Deel>(d)));
		for (size_t k = 0; k < 4; k++) ik["lijn" + std::to_string(k)] = rij(s.lijnen()[k]);
		for (const Punt& p : s.zeil(0).punten) erbij(ik["grootzeil"], p);
		for (const Punt& p : s.zeil(1).punten) erbij(ik["fok"], p);
		for (int k = 0; k < 20; k++) ik["water"].push_back(s.waterhoogte(-250.0 + k * 17.0, -300.0 + k * 11.0));
		for (const auto& e : ik) {
			const zeil::Variant& g = goud["standen"][nr][e.first.c_str()];
			double erg = g.size() == static_cast<int64_t>(e.second.size()) ? 0.0 : 1e9;
			for (int64_t k = 0; k < g.size() && erg < 1e9; k++) erg = std::fmax(erg, std::fabs(zeil::getal(g[k]) - e.second[static_cast<size_t>(k)]));
			if (!(erg <= grens)) mis++;
			std::printf("%s stand %d %-10s %.1e\n", erg <= grens ? "[GOED]" : "[FOUT]", static_cast<int>(nr), e.first.c_str(), erg);
		}
		nr++;
	}
	// tegen de steiger van Maasgroep 18 varen: hij ligt stil met de boeg ertegen (daarna schuift hij erlangs)
	s.zet_start(-515.0, -62.0, 270.0);
	double west = 1e9, snelst = 0.0;
	for (int i = 0; i < 60 * 12; i++) {
		Invoer in;
		in.automaat = true;
		in.koers_doel = 270.0;
		s.verder(1.0 / 60.0, in);
		west = std::fmin(west, s.boot().plek.x);
		snelst = std::fmax(snelst, s.meters().vaart_kn);
	}
	const bool goed = west > -531.0 && west < -522.0 && snelst > 1.5 && s.meters().vaart_kn < 1.0;
	if (!goed) mis++;
	std::printf("%s steiger: verste punt x %.1f, vaart hoogstens %.1f, na afloop %.1f knopen\n", goed ? "[GOED]" : "[FOUT]", west, snelst, s.meters().vaart_kn);
	std::printf("%d fout\n", mis);
	return mis > 0;
}
