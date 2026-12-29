// De leiding helpt met klussen: doe één lakplek of één deuk zelf, en de rest van die soort is na een druk op de knop af.
//   test_klus_hulp <map van het spel>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <memory>
#include <sstream>

#define private public      // om bij de reservevlet niet alles nog eens met de hand te doen
#include "vlet_spel.h"
#include "test_klusser.h"
#include "klus.h"
#undef private
#include "lees_los.h"
#include "loods.h"
#include "meterbeeld.h"
#include "pad.h"
#include "vlet_binnen.h"

using namespace vletspel;
using namespace eigen;
using namespace klusproef;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s hulp van de leiding: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
bool heeft(const std::string& tekst, const char* deel) { return tekst.find(deel) != std::string::npos; }

void roep(Speler& p) { p.druk([](Invoer& i) { i.klus_hulp = true; }); }

/// Een plek helemaal zelf doen, van schuren tot verven.
bool doe_zelf(Speler& p, const std::function<Punt(double, double)>& vlak, int papier, int verf) {
	const auto titel = [&](const char* t) { return [&p, t] { return heeft(p.s.klus().stand.titel, t); }; };
	p.mik(vlak(0.0, 0.0));
	p.kies(papier);
	p.wrijf(vlak, [&] { return titel("Was stof")() || titel("Neem het stof")(); }, 90.0);
	if (titel("Was stof")()) {
		p.kies(AMMONIA);
		p.wrijf(vlak, titel("Spoel na"), 60.0);
	}
	p.kies(WATER);
	p.wrijf(vlak, titel("Even wachten"), 60.0);
	p.mik(vlak(0.0, 0.0));
	for (int i = 0; i < 1200 && titel("Even wachten")(); i++) p.stap();
	if (titel("Blank staal")()) {
		p.kies(GRONDVERF);
		p.wrijf(vlak, titel("Verf eroverheen"), 60.0);
	}
	p.kies(verf);
	return p.wrijf(vlak, titel("Zo goed als nieuw"), 90.0);
}
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	Speler p;
	const std::string fout = p.s.laad([&](const char* n) { return lees_los(map, n); }, 0);
	kijk(fout.empty(), "het spel laadt " + fout);
	std::ifstream g(map + "/unreal/LelievletUnreal/Bron/vlet_romp.glb", std::ios::binary);
	std::ostringstream ruw;
	ruw << g.rdbuf();
	kijk(p.s.zet_romp(ruw.str()), "de romp is te lezen");
	p.t.nul[0] = -566.6, p.t.nul[1] = -68.4;      // zoals in motorboot_beeld.json
	p.t.langs[0] = -0.4132046, p.t.langs[1] = 0.9106383, p.t.uit[0] = 0.9106383, p.t.uit[1] = 0.4132046;
	Profiel eerst;
	eerst.vlet.er = true;
	eerst.vlet.naam = "Proef";
	eerst.vlet.nummer = "12";
	eerst.vlet.plek = p.s.boot_nr();
	eerst.vlet.vuil = 0.5;
	p.s.zet_profiel(profiel_tekst(eerst));
	const EigenVlet& v = p.s.profiel().vlet;
	kijk(naar_binnen(p), "de vlet staat in de loods");

	const double kant = p.t.naar_terrein(p.op_boot({0.0, 0.0, 1.0}).x, p.op_boot({0.0, 0.0, 1.0}).z).d < -12.4 ? 1.0 : -1.0;
	const auto klap = [&](double x, double z, double e, double snel) {
		Klap k;
		k.stof = STAAL;
		k.nz = z;
		k.z = 0.9 * z;
		k.x = x;
		k.e = e;
		k.v = snel;
		p.s.doe_klap(k);
	};
	klap(0.9, kant, 60.0, 0.8);
	for (const double x : {-1.6, -0.6, 0.4, 1.4}) klap(x, -kant, 60.0, 0.8);      // en vier aan de andere kant
	klap(-0.9, kant, 500.0, 2.0);
	klap(-1.0, -kant, 500.0, 2.0);
	klap(0.9, -kant, 500.0, 2.0);
	const size_t plekken = v.plekken.size(), deuken = v.deuken.size();
	kijk(plekken >= 5 && deuken == 3, "er is veel te doen (lakplekken, deuken)", static_cast<double>(plekken), static_cast<double>(deuken));

	p.loop(12.5, -14.5);
	p.loop(7.0, -14.5);
	p.loop(6.2, -12.7);
	p.loop(4.4, -12.6, 6.0);
	p.e();
	p.stap(30);
	int gepakt = 0;
	for (int i = 0; i < SPULLEN; i++) {
		const helling::Plek q = p.t.naar_terrein(p.s.klus().spul[i].plek.x, p.s.klus().spul[i].plek.z);
		p.loop(std::fmax(q.a, 3.1), -12.5, 3.0);
		gepakt += p.neem(i);
	}
	kijk(gepakt == SPULLEN, "alle spullen gepakt", gepakt);
	p.loop(6.2, -12.9);
	p.loop(7.0, -14.4);
	SchadePlek plek;
	for (const SchadePlek& q : v.plekken) if (q.p.x > 0.6 && q.p.z * kant > 0.0) plek = q;
	naast(p, plek.p);
	const auto vlak = [&](double a, double b) { return p.op_boot({plek.p.x + plek.r * 0.9 * a, plek.p.y + plek.r * 0.9 * b, plek.p.z}); };
	p.mik(vlak(0.0, 0.0));
	p.stap(300);
	kijk(heeft(p.s.klus().stand.uitleg, "Doe zelf één lakplek of deuk"), p.s.klus().stand.uitleg);
	roep(p);
	p.stap(60);
	kijk(p.s.klus().stand.aanbod.empty() && p.s.klus().stand.week.empty() && v.plekken.size() == plekken && v.deuken.size() == deuken, "zonder zelf iets te doen komt de leiding niet");

	kijk(doe_zelf(p, vlak, K80, int{VERF_ROOD} + plek.zone), "een lakplek zelf gedaan: " + p.s.klus().stand.tip);
	p.stap(150);
	kijk(p.s.klus().stand.aanbod == "Leiding inschakelen voor " + std::to_string(v.plekken.size()) + " lakplekken", p.s.klus().stand.aanbod, static_cast<double>(v.plekken.size()));
	for (const bool controller : {false, true}) {
		MeterVraag vraag;
		vraag.controller = controller;
		bool er = false, past = true;
		for (const MeterDing& d : meterbeeld(p.s.meters(), vraag)) {
			er = er || heeft(d.tekst, "Leiding inschakelen");
			for (size_t i = 0; i + 1 < d.punten.size() && d.soort != MeterDing::VAK; i += 2) past = past && d.punten[i] > -1.0f && d.punten[i] < 1921.0f && d.punten[i + 1] > -1.0f && d.punten[i + 1] < 1081.0f;
		}
		kijk(er && past, controller ? "de knop staat in beeld, met controller" : "de knop staat in beeld, met toetsenbord");
	}
	Pad pad;      // het vierkantje van de PlayStation
	PadStand knop;
	Invoer uit;
	PadUit ander;
	pad.volg(1.0 / 60.0, knop, p.s.meters(), "volgen", uit, ander);
	knop.knop[PAD_X] = true;
	pad.volg(1.0 / 60.0, knop, p.s.meters(), "volgen", uit, ander);
	kijk(uit.klus_hulp, "het vierkantje op de controller doet hetzelfde");

	const int versie = v.versie, reparaties = v.reparaties;
	const Punt hier{p.s.loper().x, 0.0, p.s.loper().z};
	roep(p);
	p.in.lopen.vooruit = 1.0;
	p.in.klus_werk = true;
	double donkerst = 0.0;
	std::string dagen;
	int beelden = 0;
	do {
		p.stap();
		const KlusStand& s = p.s.klus().stand;
		donkerst = std::fmax(donkerst, s.donker);
		if (!heeft(dagen, s.dag.c_str())) dagen += s.dag + " ";
	} while (!p.s.klus().stand.week.empty() && ++beelden < 1200);
	p.in.lopen = {};
	p.in.klus_werk = false;
	kijk(donkerst == 1.0 && dagen == "Maandag Dinsdag Woensdag Donderdag Vrijdag ", "de week gaat voorbij: " + dagen, beelden / 60.0, donkerst);
	kijk(beelden < 60 * 5 && std::hypot(p.s.loper().x - hier.x, p.s.loper().z - hier.z) < 0.15, "in een paar tellen, en je staat er nog");
	kijk(v.plekken.empty() && v.deuken.size() == deuken, "alle lakplekken zijn weg, de deuken nog niet: " + p.s.klus().stand.tip, static_cast<double>(v.plekken.size()), static_cast<double>(v.deuken.size()));
	kijk(v.versie > versie && v.reparaties >= reparaties + static_cast<int>(plekken) - 1, "de andere spelers zien het ook, en het telt als reparatie", v.versie - versie, v.reparaties - reparaties);
	p.stap(300);
	kijk(p.s.klus().stand.aanbod.empty() && heeft(p.s.klus().stand.uitleg, "3 deuken te repareren") && heeft(p.s.klus().stand.uitleg, "één deuk"), p.s.klus().stand.uitleg);

	// de deuken
	Deuk deuk;
	for (const Deuk& q : v.deuken) if (q.p.z * kant > 0.0) deuk = q;
	naast(p, deuk.p);
	const auto erop = [&](double a, double b) { return p.op_boot({deuk.p.x + 0.05 * a, deuk.p.y + 0.05 * b, deuk.p.z}); };
	for (int beurt = 0; beurt < 12 && v.deuken.size() == deuken; beurt++) {
		p.kies(BRANDER);
		p.wrijf(erop, [&] { return p.s.klus().stand.balk >= 0.999; }, 6.0);
		p.kies(HAMER);
		p.wrijf(erop, [&] { return v.deuken.size() < deuken || p.s.klus().stand.balk < 0.36; }, 14.0);
	}
	p.stap(330);
	kijk(p.s.klus().stand.aanbod == "Leiding inschakelen voor 2 deuken", "een deuk zelf gedaan: " + p.s.klus().stand.aanbod);
	const size_t verbrand = v.plekken.size();
	roep(p);
	p.stap(60);
	p.druk([](Invoer& i) { i.in_uit = true; });      // stoppen tijdens de week doet niets
	kijk(p.s.klus().bezig, "tijdens de week kun je niet per ongeluk stoppen");
	p.stap(300);
	kijk(v.deuken.empty() && v.plekken.size() == verbrand && verbrand > 0, "de deuken zijn weg, de verbrande verf van jouw deuk nog niet: " + p.s.klus().stand.tip, static_cast<double>(v.deuken.size()), static_cast<double>(v.plekken.size()));
	kijk(p.s.kuilen(beelden).empty(), "de romp is weer glad");

	// de giek
	p.in = {};
	p.stap(60);
	p.loop(8.6, -14.6);
	p.loop(9.8, -19.2);
	const Houding giek = p.s.klus().hout[HOUT_GIEK];
	const auto op_giek = [&](double a, double b) { return Punt{giek.plek.x + giek.x.x * 0.13 * a + giek.z.x * 0.04, giek.plek.y + 0.03 + 0.03 * b, giek.plek.z + giek.x.z * 0.13 * a + giek.z.z * 0.04}; };
	kijk(doe_zelf(p, op_giek, K150, LAKVERF), "een plek op de giek zelf gelakt: " + p.s.klus().stand.tip);
	p.stap(150);
	kijk(p.s.klus().stand.aanbod == "Leiding inschakelen voor 1 lakplek", p.s.klus().stand.aanbod);
	roep(p);
	p.stap(270);
	kijk(heeft(p.s.klus().stand.tip, "De giek is weer als nieuw"), p.s.klus().stand.tip);

	// de reservevlet: hier is de eerste al gedaan
	VletSpel::Binnen& b = *p.s.b;
	VletSpel::Binnen::Klus& k = *b.klus;
	p.loop(8.6, -14.6);
	p.loop(6.2, -15.3);
	p.stap(300);
	const size_t oud = b.loods->staat.plekken.size();
	kijk(k.boot() == boten::RESERVE && oud == 4 && k.aanbod() < 0, "je staat bij de reservevlet: " + p.s.klus().stand.uitleg, static_cast<double>(oud));
	k.zelf_klaar(KlusHulp::LAKWERK);
	roep(p);
	p.stap(20);
	k.stop();      // iets anders breekt het klussen af: dan is het toch gedaan
	p.stap(20);
	kijk(b.loods->staat.plekken.empty() && !p.s.klus().bezig, "de leiding deed de reservevlet, ook al werd je weggeroepen", static_cast<double>(b.loods->staat.plekken.size()));
	kijk(v.plekken.size() == verbrand, "je eigen vlet merkt er niets van");
	Profiel terug;
	kijk(lees_profiel(p.s.profiel_tekst(), terug) && terug.vlet.deuken.empty() && terug.loods[0].plekken.empty() && terug.loods[1].plekken.empty(), "alles is bewaard");
	std::printf("%d fout\n", mis);
	return mis ? 1 : 0;
}
