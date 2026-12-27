// Tekent de schermen Mijn Vlet en Jouw zeiler als svg: vlet_svg <map voor de svg's> [breedte, 1920]
// Eerst sh unreal/zeilkern/spel/test.sh, dan: g++ -std=c++20 -O2 unreal/gereedschap/vlet_svg.cpp $(ls /tmp/zeilkern/spel/*.o | grep -v /test_) -o /tmp/vlet_svg
#include <cstdlib>
#include <fstream>
#include <sstream>

#include "../zeilkern/spel/zeiler_scherm.h"
#include "svg.h"

using namespace vletspel;

namespace {
struct Proef : EigenSpel {
	net::NaamFilter woorden;
	bool loods = false;
	const net::NaamFilter* filter() const override { return &woorden; }
	eigen::EigenVlet voorstel() const override {
		eigen::EigenVlet v;
		v.nummer = "95";
		v.beslag = 3;
		v.plek = 3;
		return v;
	}
	std::vector<std::string> lessen() const override { return {"WSA 1: 12 van de 12 lessen, examen gehaald", "WSA 2: 4 van de 11 lessen"}; }
};
}

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	const double breed = argc > 2 ? std::atof(argv[2]) : 1920.0;
	Proef p;
	p.woorden.laad([](const char* naam) {
		std::ifstream f(std::string("data/") + naam, std::ios::binary);
		std::ostringstream t;
		t << f.rdbuf();
		return t.str();
	});
	VletScherm vlet(p);
	ZeilerScherm zeiler(p);
	const auto in_scherm = [&](auto& s, const SchermInvoer& in) -> const std::vector<MeterDing>& { return s.beeld(breed, 0.0, in); };
	const auto teken = [&](auto& s, const std::string& naam) {
		std::FILE* f = std::fopen((std::string(argv[1]) + "/" + naam + ".svg").c_str(), "w");
		schrijf_svg(f, in_scherm(s, {}));
		std::fclose(f);
	};
	const auto klik = [&](auto& s, const std::string& tekst) {
		SchermInvoer in;
		for (const MeterDing& m : in_scherm(s, {})) if (m.tekst == tekst) in.klik = true, in.x = m.punten[0] + 3.0, in.y = m.punten[1] + 10.0;
		if (!in.klik) std::printf("Geen knop: %s\n", tekst.c_str());
		in_scherm(s, in);
	};
	const auto typ = [&](auto& s, const std::string& t, bool klaar) {
		SchermInvoer in;
		in.getypt = t;
		in.ok = klaar;
		in_scherm(s, in);
	};
	vlet.open();
	teken(vlet, "vlet_1_ontvangst");
	klik(vlet, "Bijvoorbeeld Zilvermeeuw");
	typ(vlet, "asdfgh", true);
	klik(vlet, "95");
	typ(vlet, "x", false);
	teken(vlet, "vlet_2_afgekeurd");
	SchermInvoer weg;
	weg.wis = 24;
	klik(vlet, "asdfgh");
	in_scherm(vlet, weg);
	typ(vlet, "De Vliegende Hollanderes", true);
	klik(vlet, "Neem je vlet in ontvangst");
	teken(vlet, "vlet_3_paspoort_nieuw");
	eigen::EigenVlet& v = p.p.vlet;
	p.p.zeiler.naam = "Sanne";
	v.uren = 13.4;
	v.meters = 48230.0;
	v.botsingen = 23;
	v.reparaties = 17;
	v.vuil = 0.5;
	v.plekken.resize(6);
	v.deuken.resize(2);
	p.in_loods = [&] { return p.loods; };
	p.loods = true;
	vlet.open();
	teken(vlet, "vlet_4_paspoort_loods");
	klik(vlet, "Naam, nummer en beslag");
	teken(vlet, "vlet_5_wijzigen");
	zeiler.open();
	teken(zeiler, "zeiler_1_gezicht");
	klik(zeiler, "Haar");
	teken(zeiler, "zeiler_2_haar");
	klik(zeiler, "Willekeurig");
	klik(zeiler, "Kleding");
	teken(zeiler, "zeiler_3_kleding");
	klik(zeiler, "Naam");
	klik(zeiler, "Sanne");
	in_scherm(zeiler, weg);
	typ(zeiler, "zxcvbnm", true);
	teken(zeiler, "zeiler_4_naam");
	return 0;
}
