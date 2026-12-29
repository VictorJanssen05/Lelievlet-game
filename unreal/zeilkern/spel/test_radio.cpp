// De radio in de botenloods: luid als je klust, zachter als je wegloopt, dof door dichte deuren, en aan, uit en verder met de knoppen.
//   test_radio <map van het spel>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <set>

#include "klus_beeld.h"
#include "lees_los.h"
#include "test_klusser.h"
#include "voorkeuren.h"

using namespace vletspel;
using namespace klusproef;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s radio: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	const std::string regel = instel_regel();
	Speler p;
	const std::string fout = p.s.laad([&](const char* n) { return lees_los(map, n); }, 0);
	kijk(fout.empty(), "het spel laadt " + fout);
	int er = 0;
	for (size_t i = 0; i < RADIO_NUMMERS.size(); i++) er += std::ifstream(map + "/assets/geluid/radio_" + std::to_string(i + 1) + ".ogg").good();
	kijk(er == static_cast<int>(RADIO_NUMMERS.size()) && er >= 5, "elk nummer bestaat", er);
	p.t.nul[0] = -566.6, p.t.nul[1] = -68.4;      // zoals in motorboot_beeld.json
	p.t.langs[0] = -0.4132046, p.t.langs[1] = 0.9106383, p.t.uit[0] = 0.9106383, p.t.uit[1] = 0.4132046;
	const RadioBeeld& r = p.s.klus().radio;
	p.stap();
	const helling::Plek hier = p.t.naar_terrein(r.plek.x, r.plek.z);
	kijk(std::hypot(hier.a - 2.8, hier.d + 18.67) < 0.01, "hij staat op het olievat", hier.a, hier.d);

	kijk(naar_binnen(p), "de vlet staat in de loods");
	p.loop(12.5, -14.5);
	const double deur = r.sterkte;
	p.loop(7.0, -14.5);
	p.loop(6.2, -12.7);
	p.loop(4.4, -12.6, 6.0);
	const double hoek = r.sterkte;
	kijk(r.aan && hoek > 0.2 && hoek > deur && !r.dof, "in de verfhoek hoor je hem goed, bij de deur zachter", hoek, deur);

	// de knoppen bij het klussen
	p.e();
	p.stap(5);
	kijk(p.s.klus().stand.radio == std::string("Radio: ") + RADIO_NUMMERS[static_cast<size_t>(r.nummer)].titel + " van " + RADIO_NUMMERS[static_cast<size_t>(r.nummer)].maker, p.s.klus().stand.radio);
	int nummer = r.nummer, keer = r.keer;
	p.druk([](Invoer& i) { i.klus_radio = 2; });
	kijk(r.nummer != nummer && r.keer == keer + 1, "volgend nummer", nummer, r.nummer);
	std::set<int> gehoord;
	double langst = 0.0;
	keer = r.keer;
	double sinds = 0.0;
	for (int i = 0; i < 60 * 1100; i++) {
		p.stap();
		gehoord.insert(r.nummer);
		sinds += 1.0 / 60.0;
		if (r.keer != keer) sinds = 0.0;
		keer = r.keer;
		langst = std::fmax(langst, sinds);
	}
	kijk(gehoord.size() == RADIO_NUMMERS.size() && langst < 182.0, "vanzelf komen alle nummers langs (nummers, langste s)", static_cast<double>(gehoord.size()), langst);
	p.druk([](Invoer& i) { i.klus_radio = 1; });
	p.stap(2);
	kijk(!r.aan && r.sterkte == 0.0 && p.s.klus().stand.radio == "De radio staat uit", "uit met de knop");
	keer = r.keer;
	p.druk([](Invoer& i) { i.klus_radio = 2; });
	kijk(r.keer == keer && !r.aan, "als hij uit is, doet volgend nummer niets");
	lees_instellingen(instel_regel());
	kijk(!wil_aan(RADIO_AAN), "dat blijft zo na opnieuw opstarten");
	p.druk([](Invoer& i) { i.in_uit = true; });
	kijk(!p.s.klus().bezig, "gestopt met klussen");

	// bij de radio zelf
	p.loop(6.2, -12.9);
	p.loop(7.0, -14.5);
	p.loop(6.6, -19.3);
	p.loop(4.4, -19.6, 6.0);
	p.loop(3.0, -18.7, 0.6);      // ernaartoe gekeerd
	p.stap(3);
	kijk(p.s.meters().knoppen.size() == 1 && p.s.meters().knoppen[0].wat == "Radio aan", "naast de radio staat de knop", p.ik().a, p.ik().d);
	p.e();
	p.stap(3);
	kijk(r.aan && r.sterkte > 0.6 && p.s.te_voet(), "aan met de knop, en vlakbij is hij hard", r.sterkte);
	p.e();
	p.stap(3);
	kijk(!r.aan, "en weer uit");
	p.e();

	// naar buiten
	p.loop(6.6, -19.3);
	p.loop(7.0, -14.5);
	p.loop(12.5, -15.0);
	p.loop(14.8, -15.7);
	const double buiten = r.sterkte;
	p.loop(14.3, -15.7, 1.0);      // naar de deuren gekeerd
	p.stap(3);
	kijk(!p.s.meters().knoppen.empty() && p.s.meters().knoppen[0].wat == "Schuifdeuren sluiten", "bij de schuifdeuren", p.ik().a, p.ik().d);
	p.e();
	p.stap(300);
	const double dicht = r.sterkte;
	kijk(buiten > 0.0 && buiten < hoek && dicht < buiten, "buiten zachter, en nog zachter als de deuren dicht zijn", buiten, dicht);
	kijk(r.dof, "door de dichte deuren klinkt hij dof", r.dof);
	keer = r.keer;
	const Punt ver = p.kaart(20.9, 120.0);
	p.s.zet_start(ver.x, ver.z, 0.0);
	p.in = {};
	p.stap(60);
	kijk(r.sterkte == 0.0, "op het water hoor je hem niet meer", r.sterkte);
	lees_instellingen(regel);
	std::printf("%d fout\n", mis);
	return mis ? 1 : 0;
}
