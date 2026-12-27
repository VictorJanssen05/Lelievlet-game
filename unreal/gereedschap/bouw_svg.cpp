// Tekent het scherm waarop je zelf een parkoers maakt als svg, om het zonder Unreal te bekijken: bouw_svg <map van het spel> <map voor de svg's>
// Eerst sh unreal/zeilkern/spel/test.sh, dan: g++ -std=c++20 -O2 unreal/gereedschap/bouw_svg.cpp $(ls /tmp/zeilkern/spel/*.o | grep -v /test_) -o /tmp/bouw_svg
#include "../zeilkern/spel/lees_los.h"
#include "../zeilkern/spel/vlet_spel.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1], uit = argv[2];
	VletSpel s;
	if (!s.laad([&](const char* n) { return lees_los(spel, n); }).empty()) return 2;
	const auto teken = [&](const std::string& naam, double breed = 1920.0) {
		std::FILE* f = std::fopen((uit + "/" + naam + ".svg").c_str(), "w");
		schrijf_svg(f, s.scherm(breed, 0.0, {}, false, 1, 0));
		std::fclose(f);
	};
	const auto druk = [&](double x, double y) {
		SchermInvoer in;
		in.x = x;
		in.y = y;
		in.klik = in.vast = true;
		s.scherm(1920, 0.1, in, false, 1, 0);
		in.klik = in.vast = false;
		s.scherm(1920, 0.1, in, false, 1, 0);
	};
	s.open_bouwen("");
	teken("nieuw");
	s.open_bouwen("T1-02");
	teken("kaart");
	SchermInvoer stick;
	stick.wijs_x = 1.0;
	s.scherm(1920, 0.1, stick, false, 1, 0);
	teken("controller");
	druk(440, 116);
	teken("gegevens");
	druk(300, 410 + 0);
	druk(160, 116);
	druk(200, 256);      // een boei, midden op de kaart, en een poortje op het land
	druk(1000, 300);
	teken("gekozen");
	druk(200, 320);      // een steiger, en iemand in het water
	druk(1150, 620);
	teken("steiger");
	druk(440, 320);
	druk(1350, 480);
	teken("drenkeling");
	druk(160, 940);
	druk(440, 116);
	druk(300, 520);      // sterrentijden zelf kiezen
	teken("sterren");
	druk(160, 940);
	druk(300, 1020);
	teken("lijst");
	druk(300, 240);
	teken("uitleg");
	return 0;
}
