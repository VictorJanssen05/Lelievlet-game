// De lelieschouw naast Godot, en wisselen: vlet, schouw, een les (die vaar je in een vlet) en weer terug.
#include <cstdio>
#include <fstream>
#include <sstream>

#include "../boten/vloot.h"
#include "../bron/gd.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

int vergelijk(VletSpel& s, const zeil::Variant& goud);      // test_spel.cpp

int test_schouw(VletSpel& s, const std::string& spel, const std::string& map) {
	constexpr int POSEIDON = boten::VLETTEN;
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat) {
		if (!goed) mis++;
		std::printf("%s schouw: %s\n", goed ? "[GOED]" : "[FOUT]", wat);
	};
	std::ifstream f(map + "/spel_godot_schouw.json", std::ios::binary);
	std::stringstream t;
	t << f.rdbuf();
	s.zet_boot(POSEIDON);
	kijk(s.schouw() && s.boot_nr() == POSEIDON && s.model(ROMP) == "schouw_romp" && s.model(HENDEL).empty(), "gekozen, met zijn eigen modellen");
	if (t.str().empty()) std::printf("(geen meting van Godot, zie test.sh)\n");
	else {
		VletSpel recht(true);
		recht.laad([&](const char* n) { return lees_los(spel, n); });
		recht.zet_boot(POSEIDON);
		mis += vergelijk(recht, zeil::Variant::lees_json(t.str()));
	}
	Invoer stil;
	s.zet_boot(boten::VLETTEN + 2);
	const Punt voor = s.boot().plek;
	s.verder(1.0 / 60.0, stil);
	kijk(s.schouw() && std::abs(s.boot().plek.x - voor.x) < 0.2, "een andere schouw ligt op dezelfde plek");
	Invoer erbij;
	erbij.scouts = true;
	s.verder(1.0 / 60.0, erbij);
	kijk(s.meters().scouts == 4 && s.deel(MENS4_BB).zichtbaar != s.deel(MENS4_SB).zichtbaar, "met z'n vieren aan boord");
	s.begin_les("W1-07", false);
	s.verder(1.0 / 60.0, stil);
	kijk(s.meters().scouts == 3 && !s.deel(MENS4_BB).zichtbaar && !s.deel(MENS4_SB).zichtbaar, "een les vaar je met z'n drieën");
	kijk(!s.schouw() && s.boot_nr() == boten::DRAAK && s.meters().rif == 0, "een les vaar je in een vlet");
	kijk(s.begin_parkoers("T1-01", true), "een parkoers begint");
	for (int i = 0; i < 120; i++) s.verder(1.0 / 60.0, stil);
	kijk(!s.schouw() && s.meters().vaart_kn > 0.3, "en dat ook");
	return mis;
}
