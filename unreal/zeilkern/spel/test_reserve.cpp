// Met de reservevlet uit de loods gaan varen, weer terug naar je eigen boot, en bewaren wat je opknapte.
//   test_reserve <map van het spel>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <sstream>

#include "../boten/vloot.h"
#include "lees_los.h"
#include "test_klusser.h"
#include "uiterlijk.h"

using namespace vletspel;
using namespace klusproef;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s reserve: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}

helling::Plek waar(const Speler& p, const Houding& h) { return p.t.naar_terrein(h.plek.x, h.plek.z); }
bool bij(const helling::Plek& q, double a, double d, double ruim = 0.3) { return std::hypot(q.a - a, q.d - d) < ruim; }
bool pad(Speler& p, std::initializer_list<helling::Plek> punten) {
	bool goed = true;
	for (const helling::Plek& q : punten) goed = p.loop(q.a, q.d, 25.0) && goed;
	return goed;
}

/// Vastmaken aan de binnenkant van de lange steiger, bij d.
bool leg_aan(Speler& p, double d) {
	const Punt w = p.kaart(9.8, d);
	p.s.zet_start(w.x, w.z, p.t.koers(0.0, -1.0) * 57.29577951308232);
	p.druk([](Invoer& i) { i.hijs_groot = i.hijs_fok = true; });
	for (int i = 0; i < 1200 && p.s.meters().vast == 0; i++) {
		p.stap();
		if (p.s.meters().kan_vast == 1) p.druk([](Invoer& in) { in.vastmaken = true; });
	}
	p.stap(300);
	return p.s.meters().vast == 1;
}

bool eruit(Speler& p) {
	p.druk([](Invoer& i) { i.in_uit = true; });
	return p.s.te_voet();
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	const auto begin = [&](Speler& p) {
		const std::string fout = p.s.laad([&](const char* n) { return lees_los(map, n); }, 0);
		std::ifstream g(map + "/unreal/LelievletUnreal/Bron/vlet_romp.glb", std::ios::binary);
		std::ostringstream ruw;
		ruw << g.rdbuf();
		p.t.nul[0] = -566.6, p.t.nul[1] = -68.4;      // zoals in motorboot_beeld.json
		p.t.langs[0] = -0.4132046, p.t.langs[1] = 0.9106383, p.t.uit[0] = 0.9106383, p.t.uit[1] = 0.4132046;
		return fout.empty() && p.s.zet_romp(ruw.str());
	};
	Speler p;
	kijk(begin(p), "het spel laadt");
	const std::string begin_tekst = p.s.profiel_tekst();
	const int mijn = p.s.boot_nr();
	bool goed = false;
	kijk(p.s.tweede_te_zien() && p.s.tweede_boot().kaal && p.s.tweede_boot().vloot == boten::RESERVE, "de reservevlet staat kaal in de loods");

	// je eigen boot aan de steiger, te voet naar de loods
	goed = leg_aan(p, 25.0);
	kijk(goed, "jouw boot ligt vast", waar(p, p.s.boot()).a, waar(p, p.s.boot()).d);
	goed = eruit(p);
	kijk(goed, "uitgestapt", p.ik().a, p.ik().d);
	p.druk([](Invoer& i) { i.vastmaken = true; });
	pad(p, {{12.0, 22.0}, {12.0, 1.0}, {12.5, -2.5}, {16.0, -4.0}, {16.0, -15.7}, {14.4, -15.7}});
	p.e();      // de deuren
	p.stap(120);
	goed = p.loop(9.0, -15.7, 14.0) && pad(p, {{5.5, -16.1}});
	kijk(goed, "naar de loods gelopen", p.ik().a, p.ik().d);
	kijk(!p.s.meters().knoppen.empty() && p.s.meters().knoppen[0].wat == "De reservevlet op de kar zetten", p.s.meters().knoppen.empty() ? "geen knop" : p.s.meters().knoppen[0].wat);
	p.e();
	kijk(p.s.in_reserve() && p.s.tweede_te_zien() && !p.s.tweede_boot().kaal, "met je eigen boot los ruil je ook: " + p.s.meters().bericht);
	p.s.zet_boot(mijn);
	p.stap(2);
	goed = leg_aan(p, 25.0);
	kijk(goed && eruit(p) && p.s.boot_nr() == mijn, "opnieuw, en nu met je eigen boot vast");
	const helling::Plek lag = waar(p, p.s.boot());
	pad(p, {{12.0, 1.0}, {12.5, -2.5}, {16.0, -4.0}, {16.0, -15.7}, {14.4, -15.7}});
	if (!p.s.meters().knoppen.empty() && p.s.meters().knoppen[0].wat == "Schuifdeuren openen") p.e();
	p.stap(120);
	pad(p, {{9.0, -15.7}, {5.5, -16.1}});
	p.e();
	kijk(p.s.boot_nr() == boten::RESERVE && p.s.in_reserve(), "geruild: " + p.s.meters().bericht);
	const AndereBoot& ander = p.s.tweede_boot();
	kijk(ander.vloot == mijn && !ander.kaal && p.s.tweede_te_zien() && bij(waar(p, ander.boot), lag.a, lag.d, 0.6), "jouw boot ligt nog aan de steiger", waar(p, ander.boot).a, waar(p, ander.boot).d);
	kijk(!ander.sleeplijn.empty() && ander.sleeplijn[0].zichtbaar, "aan zijn landvasten", static_cast<double>(ander.sleeplijn.size()));
	kijk(!p.s.helling().bok[0].zichtbaar && p.s.helling().nummer[0].zichtbaar, "plek 1 in de loods is leeg");
	kijk(p.s.deel(ROMP).zichtbaar && !p.s.deel(MAST).zichtbaar && p.s.boot().plek.y > 1.0, "de reservevlet staat zonder mast op de kar", p.s.boot().plek.y);

	// naar buiten, op de rails, te water
	p.stap(500);
	goed = duw(p, 17.8, -15.7, true) && duw(p, 20.9, -17.0, true);
	kijk(goed, "de loods uit geduwd", waar(p, p.s.boot()).a, waar(p, p.s.boot()).d);
	for (int i = 0; i < 1200 && std::fabs(kar_hoek(p)) > 0.05; i++) {
		p.in = {};
		p.in.lopen.opzij = kar_hoek(p) < 0.0 ? -1.0 : 1.0;
		p.stap();
	}
	p.in = {};
	p.e();
	p.stap(540);
	kijk(p.s.deel(MAST).zichtbaar && bij(waar(p, p.s.boot()), 20.9, -16.9), "op de rails, met mast", waar(p, p.s.boot()).a, waar(p, p.s.boot()).d);
	pad(p, {{23.6, p.ik().d}, {23.6, -29.0}, {21.2, -28.0}});
	p.e();
	p.in.lopen.vooruit = -1.0;
	for (int i = 0; i < 3000 && waar(p, p.s.boot()).d < -2.01; i++) p.stap();
	p.in = {};
	p.stap(200);
	pad(p, {{23.6, -14.8}, {23.6, -2.5}});
	p.druk([](Invoer& i) { i.in_uit = true; });
	p.druk([](Invoer& i) { i.vastmaken = true; });
	p.stap(360);
	kijk(!p.s.te_voet() && p.s.meters().vast == 0 && std::fabs(p.s.boot().plek.y) < 0.4, "de reservevlet drijft en is los", p.s.boot().plek.y);
	kijk(p.s.schade().punten.empty() && !p.s.reserve_schade().punten.empty(), "de oude schrammen zitten er nog op");

	// een eind varen, en de reservevlet naast je eigen boot leggen
	p.s.zet_start(-283.0, -351.0, 73.0);
	p.in.automaat = true;
	p.in.koers_doel = 73.0;
	p.stap(1200);
	kijk(p.s.in_reserve() && p.s.meters().vaart_kn > 1.0, "varen met de reservevlet (knopen)", p.s.meters().vaart_kn);
	p.in = {};
	goed = leg_aan(p, 33.0) || p.s.meters().vast == 1;
	kijk(goed, "de reservevlet ligt vast", waar(p, p.s.boot()).a, waar(p, p.s.boot()).d);
	kijk(p.s.in_reserve(), "nog steeds de reservevlet");
	const helling::Plek ligt = waar(p, p.s.boot());
	eruit(p);
	pad(p, {{12.0, ligt.d}, {12.0, lag.d}, {11.5, lag.d}});
	kijk(p.s.meters().kan_motorboot == boten::VLOOT[mijn].naam, "bij je eigen boot: instappen in de " + p.s.meters().kan_motorboot);
	p.druk([](Invoer& i) { i.in_uit = true; });
	p.stap(120);
	kijk(!p.s.te_voet() && p.s.boot_nr() == mijn && p.s.meters().vast == 1 && bij(waar(p, p.s.boot()), lag.a, lag.d, 0.6), "terug in je eigen boot, nog vast", waar(p, p.s.boot()).a, waar(p, p.s.boot()).d);
	kijk(ander.vloot == boten::RESERVE && bij(waar(p, ander.boot), ligt.a, ligt.d, 0.6), "de reservevlet ligt waar je hem liet", waar(p, ander.boot).a, waar(p, ander.boot).d);
	p.s.zet_start(p.kaart(9.8, ligt.d).x, p.kaart(9.8, ligt.d).z, 0.0);
	p.stap(2);
	kijk(p.s.boot_nr() == mijn && ander.kaal, "begin je op zijn plek, dan staat hij weer in de loods");

	// ruilen in de loods, en via het menu weer een andere boot
	kijk(naar_binnen(p), "je eigen boot ernaast in de loods");
	pad(p, {{12.7, -12.0}, {12.65, -14.5}, {9.0, -15.7}, {5.5, -16.1}});
	p.e();
	p.stap(500);
	kijk(p.s.in_reserve() && ander.kaal && ander.vloot == mijn && bij(waar(p, ander.boot), 9.6, -12.4), "geruild in de loods: jouw boot blijft op plek 2", waar(p, ander.boot).a, waar(p, ander.boot).d);
	kijk(p.s.helling().bok[1].zichtbaar && !p.s.helling().bok[0].zichtbaar, "en alleen daar staan bokken");
	p.e();
	p.stap(600);
	kijk(p.s.helling().bok[0].zichtbaar && bij(waar(p, p.s.boot()), 4.0, -16.1), "teruggezet op plek 1", waar(p, p.s.boot()).a, waar(p, p.s.boot()).d);
	p.s.zet_boot(0);
	p.stap(2);
	kijk(p.s.boot_nr() == 0 && ander.vloot == boten::RESERVE && ander.kaal && bij(waar(p, ander.boot), 9.6, -12.4), "een andere boot uit het menu: de reservevlet staat naast de jouwe", waar(p, ander.boot).a, waar(p, ander.boot).d);

	// bewaren
	Profiel klaar;
	kijk(lees_profiel(begin_tekst, klaar) && klaar.loods[0].plekken.size() == 4 && !klaar.loods[1].plekken.empty() && !klaar.loods[2].plekken.empty(), "de plekken staan in het profiel", static_cast<double>(klaar.loods[0].plekken.size()));
	klaar.loods[0].plekken.resize(2);
	klaar.loods[0].plekken[1].stap = SPOELEN;
	klaar.loods[1].plekken.clear();
	Speler q;
	begin(q);
	kijk(q.s.zet_profiel(profiel_tekst(klaar)), "een tweede keer opgestart");
	q.stap(5);
	Profiel na;
	kijk(lees_profiel(q.s.profiel_tekst(), na) && na.loods[0].plekken.size() == 2 && na.loods[0].plekken[1].stap == SPOELEN, "wat je opknapte is er nog", static_cast<double>(na.loods[0].plekken.size()));
	kijk(!na.loods[1].plekken.empty(), "de giek was klaar: daar is weer iets nieuws aan te doen");
	klaar.loods[0].plekken.clear();
	kijk(q.s.zet_profiel(profiel_tekst(klaar)) && lees_profiel(q.s.profiel_tekst(), na) && na.loods[0].plekken.size() == 4, "en aan de reservevlet ook, als die gaaf was");
	std::printf("%d fout\n", mis);
	return mis ? 1 : 0;
}
