// Vaart een stukje en schrijft de getallen voor het watermateriaal op, voor proefwater.py.
//   watergetallen <map van het spel> <uit.json> <windkracht> [seconden] [rib]
#include <cstdio>
#include <cstdlib>
#include <string>

#include "../../zeilkern/spel/lees_los.h"
#include "../../zeilkern/spel/vlet_spel.h"

using namespace vletspel;

static void rij(std::FILE* f, const char* naam, const std::vector<float>& g) {
	std::fprintf(f, "\"%s\":[", naam);
	for (size_t i = 0; i < g.size(); i++) std::fprintf(f, i ? ",%.7g" : "%.7g", static_cast<double>(g[i]));
	std::fprintf(f, "],\n");
}

int main(int argc, char** argv) {
	if (argc < 4) return 1;
	const std::string spel = argv[1];
	const double seconden = argc > 4 ? std::atof(argv[4]) : 40.0;
	VletSpel s;
	s.laad([&](const char* naam) { return lees_los(spel, naam); });
	s.zet_windkracht(std::atof(argv[3]));
	s.zet_start(-283.0, -351.0, 73.0);
	Invoer in;
	in.automaat = true;
	in.koers_doel = 73.0;
	if (argc > 5) {
		in.roep_motorboot = true;
		s.verder(1.0 / 60.0, in);
		in.roep_motorboot = false;
		in.gas = 1.0;
	}
	for (int i = 0; i < static_cast<int>(seconden * 60.0); i++) {
		s.verder(1.0 / 60.0, in);
		s.hekgolf();
	}
	Hekgolf& hek = s.hekgolf();
	if (hek.begin()) {
		for (int nr = 0; nr < Hekgolf::BLOKKEN; nr++) hek.blok(nr);
		hek.klaar();
	}
	const Punt boot = s.vaartuig().plek, boeg = s.vaartuig().x;
	const Golfplaatjes& g = s.golven(boot.x, boot.z);
	std::FILE* f = std::fopen(argv[2], "w");
	if (!f) return 1;
	std::fprintf(f, "{");
	rij(f, "Golven", g.golven);
	rij(f, "Tabel", g.tabel);
	rij(f, "Veld", g.veld);
	rij(f, "Hekgolf", hek.veld());
	std::fprintf(f, "\"Plek\":[%.6f,%.6f,%.6f],\"Tp\":[%.6f,%.6f,%.6f],\"Hek\":[%.6f,%.6f,%.6f],\"Veldplek\":[%.6f,%.6f,0],\"boeg\":[%.6f,%.6f],\"tijd\":%.3f}\n", boot.x, boot.z, g.rimpel,
		g.tp_laag, g.tp_hoog, g.kop, hek.hoek_x() - boot.x, hek.hoek_z() - boot.z, Hekgolf::TEXEL, g.veld_x - boot.x, g.veld_z - boot.z, boeg.x, boeg.z, seconden);
	std::fclose(f);
	double hs = 0.0;
	for (size_t i = 0; i < g.veld.size(); i += 4) hs = std::max(hs, static_cast<double>(g.veld[i]));
	std::printf("windkracht %s: golven tot %.2f m, %.1f knopen\n", argv[3], hs, s.meters().vaart_kn);
	return 0;
}
