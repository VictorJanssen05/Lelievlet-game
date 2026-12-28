// Leest het spel alles uit de map Data van de losse versie? Zie test_gegevens.sh.
#include <cstdio>
#include <fstream>
#include <sstream>
#include <string>

#include "../zeilkern/spel/gebied.h"
#include "../zeilkern/spel/vlet_spel.h"

int main(int argc, char** argv) {
	const std::string data = argc > 1 ? argv[1] : ".";
	int fout = 0, nr = 0;
	const auto lees = [&](const char* naam) {
		std::ifstream f(data + "/" + naam, std::ios::binary);
		if (!f) {
			std::printf("FAIL  %s ontbreekt\n", naam);
			fout++;
		}
		std::ostringstream t;
		t << f.rdbuf();
		return t.str();
	};
	for (const vletspel::Gebied& g : vletspel::GEBIEDEN) {
		vletspel::VletSpel spel;
		const std::string mis = spel.laad(lees, nr++);
		std::printf("%s  %s%s\n", mis.empty() ? "PASS" : "FAIL", g.level, mis.empty() ? "" : (": " + mis).c_str());
		if (!mis.empty()) fout++;
		std::ifstream foto(data + "/menu/" + g.laadfoto);
		if (!foto) {
			std::printf("FAIL  foto van het laadscherm ontbreekt: %s\n", g.laadfoto);
			fout++;
		}
	}
	return fout ? 1 : 0;
}
