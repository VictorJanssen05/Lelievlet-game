// Tekent het paspoort van je vlet als svg, met alles erop wat erop kan: paspoort_svg <map van het spel> <svg-bestand>
// Eerst sh unreal/zeilkern/spel/test.sh, dan: g++ -std=c++20 -O2 unreal/gereedschap/paspoort_svg.cpp $(ls /tmp/zeilkern/spel/*.o | grep -v /test_) -o /tmp/paspoort_svg
#include "../zeilkern/spel/lees_los.h"
#include "../zeilkern/spel/vlet_spel.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1];
	VletSpel s;
	if (!s.laad([&](const char* n) { return lees_los(spel, n); }).empty()) return 2;
	std::string alles;
	for (int n = 1; n <= 4; n++) for (int i = 0; i < 40; i++) alles += "W" + std::to_string(n) + "-" + (i < 10 ? "0" : "") + std::to_string(i) + "=2 ";
	for (int n = 1; n <= 4; n++) alles += "W" + std::to_string(n) + "-EX=3 ";
	s.zet_voortgang(alles);
	eigen::Profiel p;
	eigen::EigenVlet& v = p.vlet;
	v.er = true;
	v.naam = "De Vliegende Hollander";
	v.nummer = "1910";
	v.beslag = 11;
	v.gemaakt = 1798329600;
	v.uren = 12.4, v.meters = 48210.0, v.botsingen = 31, v.reparaties = 9, v.vuil = 0.6;
	for (int i = 1; i < 6; i++) {
		eigen::SchadePlek q;
		q.id = i;
		v.plekken.push_back(q);
		eigen::Deuk d;
		d.id = 10 + i;
		v.deuken.push_back(d);
	}
	p.zeiler.naam = "Anna";
	s.zet_profiel(eigen::profiel_tekst(p));
	s.open_mijn_vlet();
	std::FILE* f = std::fopen(argv[2], "w");
	schrijf_svg(f, s.scherm(1920, 0.0, {}, false, 1, 0));
	std::fclose(f);
	return 0;
}
