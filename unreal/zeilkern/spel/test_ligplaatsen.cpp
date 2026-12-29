// Beginnen op de steiger van Maasgroep 18: ligt alles er, blijft het liggen, en kun je in elke boot stappen en wegvaren.
//   test_ligplaatsen <map van het spel>
#include <cmath>
#include <cstdio>

#include "../boten/vloot.h"
#include "lees_los.h"
#include "test_klusser.h"
#include "uiterlijk.h"

using namespace vletspel;
using klusproef::Speler;

namespace {
constexpr int EIGEN = 9;
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s ligplaatsen: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
int te_zien(const VletSpel& s) {
	int n = 0;
	for (int i = 0; i < VletSpel::ligplaatsen(); i++) n += s.ligplaats_te_zien(i) ? 1 : 0;
	return n;
}
double ver(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.z - b.z); }
helling::Plek waar(const Speler& p) { return p.t.naar_terrein(p.s.boot().plek.x, p.s.boot().plek.z); }
/// De kleinste afstand tussen twee boten die er liggen, de jouwe erbij.
double kleinste(const VletSpel& s) {
	double uit = 1e9;
	for (int i = 0; i < VletSpel::ligplaatsen(); i++) {
		if (!s.ligplaats_te_zien(i)) continue;
		uit = std::fmin(uit, ver(s.ligplaats_boot(i).boot.plek, s.boot().plek));
		for (int k = 0; k < i; k++) if (s.ligplaats_te_zien(k)) uit = std::fmin(uit, ver(s.ligplaats_boot(i).boot.plek, s.ligplaats_boot(k).boot.plek));
	}
	return uit;
}
/// Zoals een speler het doet: draai je om naar de boot, dan E.
void kijk_naar(Speler& p, double a, double d) {
	const Punt w = p.kaart(a, d);
	p.in.lopen.kijk = std::atan2(w.z - p.s.loper().z, -(w.x - p.s.loper().x));
	p.in.lopen.vooruit = 1.0;
	p.stap(12);
	p.in.lopen = {};
	p.stap(3);
}
void in_uit(Speler& p) { p.druk([](Invoer& i) { i.in_uit = true; }); }
bool naar(Speler& p, double d) { return p.loop(12.0, d, 25.0); }
}

/// Zoveel ruimte zit er tussen de blik van de camera (12 m achter je) en de Avontuur of de Thor. Hun rompen staan hier los van de code.
double zicht(const Speler& p) {
	const Houding b = p.s.boot();
	const double r = std::atan2(-b.x.z, b.x.x) + 3.141592653589793 + p.s.schuin_achter(12.0);
	struct Schip { double a0, d0, a1, d1, r; };
	double uit = 1e9;
	for (double l = 0.0; l <= 12.0; l += 0.25) {
		const helling::Plek q = p.t.naar_terrein(b.plek.x + std::cos(r) * l, b.plek.z - std::sin(r) * l);
		for (const Schip& s : {Schip{15.09, 8.16, 15.09, 27.84, 1.90}, Schip{4.71, 14.60, 9.49, 14.60, 1.50}}) {
			const double da = s.a1 - s.a0, dd = s.d1 - s.d0, t = std::fmax(0.0, std::fmin(1.0, ((q.a - s.a0) * da + (q.d - s.d0) * dd) / (da * da + dd * dd)));
			uit = std::fmin(uit, std::hypot(q.a - s.a0 - da * t, q.d - s.d0 - dd * t) - s.r);
		}
	}
	return uit;
}

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1];
	Speler p;
	VletSpel& s = p.s;
	kijk(s.laad([&](const char* n) { return lees_los(map, n); }, 0).empty(), "het spel laadt");
	p.t.nul[0] = -566.6, p.t.nul[1] = -68.4;
	p.t.langs[0] = -0.4132046, p.t.langs[1] = 0.9106383, p.t.uit[0] = 0.9106383, p.t.uit[1] = 0.4132046;
	p.stap(10);
	kijk(te_zien(s) == 0, "zonder vul_haven is de steiger leeg");
	s.vul_haven(true);
	s.zet_start_steiger();
	p.stap(5);
	kijk(s.te_voet() && !s.meters().zwemt, "je begint te voet op de steiger", p.ik().a, p.ik().d);
	kijk(s.meters().vast == 1 && s.meters().kan_in && !s.meters().grootzeil_op, "je boot ligt vast naast je, met de zeilen neer", waar(p).a, waar(p).d);
	kijk(s.loper().y > 0.4 && s.loper().y < 1.2, "je staat op de planken (hoogte)", s.loper().y);
	kijk(te_zien(s) == 8, "vijf andere vletten en drie schouwen", te_zien(s));
	s.vul_haven(false);      // zo meet -fpsproef wat zij kosten
	p.stap(2);
	kijk(te_zien(s) == 0, "vul_haven uit: ze zijn meteen weg", te_zien(s));
	s.vul_haven(true);
	p.stap(2);
	kijk(te_zien(s) == 8, "en weer aan: ze liggen er weer", te_zien(s));
	kijk(kleinste(s) > 1.9, "niemand ligt op een ander (m)", kleinste(s));

	// blijft alles netjes liggen?
	for (const double bft : {3.0, 6.0}) {
		s.zet_windkracht(bft);
		const Punt was = s.boot().plek;
		double schoof = 0.0, tik = 0.0, hoog = 0.0;
		for (int i = 0; i < 3600; i++) {
			p.stap();
			schoof = std::fmax(schoof, ver(s.boot().plek, was));
			tik = std::fmax(tik, s.meters().klap_ms);
			hoog = std::fmax(hoog, std::fabs(s.boot().plek.y - 0.12));
		}
		kijk(schoof < 1.0 && s.meters().vast == 1, "een minuut later ligt hij er nog, bij windkracht " + std::to_string(int(bft)) + " (m verschoven, m/s hardste tik)", schoof, tik);
		kijk(kleinste(s) > 1.8, "en niet tegen de buren (m, hoogte van hem af)", kleinste(s), hoog);
	}
	s.zet_windkracht(3.0);

	// wegvaren
	const int eerst = s.boot_nr();
	in_uit(p);
	kijk(!s.te_voet() && s.boot_nr() == eerst, "E: aan boord van je eigen boot");
	p.druk([](Invoer& i) { i.vastmaken = true; });
	kijk(s.meters().vast == 0, s.meters().bericht);
	p.druk([](Invoer& i) { i.hijs_groot = i.hijs_fok = true; });
	const Punt lig = s.boot().plek;
	for (const double koers : {s.meters().wind_uit + 100.0, s.meters().wind_uit - 100.0}) {
		p.in.automaat = true;
		p.in.koers_doel = koers;
		p.stap(2400);
	}
	p.in = {};
	kijk(ver(s.boot().plek, lig) > 15.0, "losgegooid, gehesen en weggevaren (m)", ver(s.boot().plek, lig));
	kijk(te_zien(s) == 8, "de rest ligt er nog", te_zien(s));
	p.druk([](Invoer& i) { i.opnieuw = true; });
	kijk(s.te_voet() && ver(s.boot().plek, lig) < 1.0, "opnieuw: weer op de steiger", ver(s.boot().plek, lig));

	// in elke andere boot stappen; de vorige blijft liggen
	struct Doel { int nr; double a, d; };
	for (const Doel& q : {Doel{0, 12.0, 18.0}, Doel{5, 12.0, 30.0}, Doel{6, 12.0, 32.4}, Doel{8, 9.5, 37.9}, Doel{3, 12.0, 25.2}}) {
		if (!s.te_voet()) in_uit(p);
		const int was = s.boot_nr();
		p.stap(60);
		if (q.d > 37.0) naar(p, 37.5);
		else naar(p, p.ik().d > 37.0 ? 37.5 : p.ik().d);
		const bool er = p.loop(q.a, q.d, 25.0);
		kijk_naar(p, q.d > 37.0 ? 9.0 : 8.0, q.d > 37.0 ? 39.8 : q.d);
		const std::string prompt = s.meters().kan_motorboot;
		in_uit(p);
		const std::string zegt = s.meters().bericht;
		p.stap(5);
		kijk(er && !s.te_voet() && s.boot_nr() == q.nr && prompt == boten::VLOOT[q.nr].naam, std::string("ingestapt: ") + boten::VLOOT[q.nr].naam + " (" + prompt + ": " + zegt + ")", p.ik().a, p.ik().d);
		kijk(s.ligplaats_te_zien(was) && te_zien(s) == 8 && kleinste(s) > 1.8, std::string("de vorige ligt er nog: ") + boten::VLOOT[was].naam, te_zien(s), kleinste(s));
		kijk(s.schouw() == boten::VLOOT[q.nr].schouw && s.meters().vast == 1, "de goede soort, en vast");
		const double y0 = s.boot().plek.y;
		p.stap(300);
		kijk(std::fabs(s.boot().plek.y - y0) < 0.08 && std::fabs(waar(p).d - q.d) < 2.5, "hij blijft liggen (hoogte voor en na)", y0, s.boot().plek.y);
	}
	// los achterlaten mag ook: hij blijft liggen waar je eruit stapte, en is nog los als je terugkomt
	p.druk([](Invoer& i) { i.vastmaken = true; });
	in_uit(p);
	const bool te_voet = s.te_voet();
	p.stap(60);
	naar(p, p.ik().d);
	p.loop(12.0, 22.8, 25.0);
	kijk_naar(p, 8.0, 22.8);
	in_uit(p);
	p.stap(5);
	kijk(te_voet && s.boot_nr() == 2 && s.meters().vast == 1 && s.ligplaats_te_zien(3), "je boot los laten en in een andere stappen: " + s.meters().bericht, s.boot_nr(), s.meters().vast);
	in_uit(p);
	p.stap(60);
	naar(p, p.ik().d);
	p.loop(12.0, 25.2, 25.0);
	kijk_naar(p, 8.0, 25.2);
	in_uit(p);
	p.stap(5);
	kijk(s.boot_nr() == 3 && !s.te_voet() && s.meters().vast == 0, "en terug in de losse boot", s.boot_nr(), s.meters().vast);
	p.druk([](Invoer& i) { i.vastmaken = true; });
	in_uit(p);

	// kiezen in het menu
	s.zet_boot(2);
	p.stap(3);
	kijk(s.te_voet() && std::fabs(waar(p).d - 22.8) < 0.5 && te_zien(s) == 8, "in het menu een andere vlet: je staat naast die", waar(p).d, te_zien(s));
	s.zet_boot(7);
	p.stap(3);
	kijk(s.te_voet() && s.schouw() && std::fabs(waar(p).d - 35.1) < 0.6 && te_zien(s) == 8 && kleinste(s) > 1.8, "en een schouw", waar(p).d, kleinste(s));

	// aan boord houdt de camera bij elke boot vrij zicht, ook als je wegvaart
	for (int nr = 0; nr < 9; nr++) {
		s.zet_boot(nr);
		s.zet_start_steiger();
		in_uit(p);
		p.stap(2);
		kijk(!s.te_voet() && zicht(p) > 0.5, std::string("vrij zicht op de ") + boten::VLOOT[nr].naam + " (m ruimte, hoek)", zicht(p), s.schuin_achter(12.0));
	}
	s.zet_boot(5);
	s.zet_start_steiger();
	in_uit(p);
	p.druk([](Invoer& i) { i.vastmaken = i.hijs_groot = i.hijs_fok = true; });
	double krap = 1e9, sprong = 0.0, vorige = s.schuin_achter(12.0);
	p.in.automaat = true;
	p.in.koers_doel = s.meters().wind_uit + 100.0;
	for (int i = 0; i < 3600; i++) {
		p.stap();
		krap = std::fmin(krap, zicht(p));
		sprong = std::fmax(sprong, std::fabs(s.schuin_achter(12.0) - vorige));
		vorige = s.schuin_achter(12.0);
	}
	p.in = {};
	kijk(krap > 0.5, "en bij het wegvaren (m ruimte, grootste sprong van de hoek in een beeld)", krap, sprong);
	kijk(s.schuin_achter(12.0) == 0.0, "op het water hangt hij weer recht achter je", s.schuin_achter(12.0), waar(p).a);

	// je eigen vlet ligt er ook, naast alle zes van de club
	s.zet_boot(3);
	p.stap(3);
	std::string profiel = s.profiel_tekst();
	Speler e;
	e.t = p.t;
	VletSpel& m = e.s;
	m.laad([&](const char* n) { return lees_los(map, n); }, 0);
	{
		eigen::Profiel pr;
		eigen::lees_profiel(profiel, pr);
		pr.vlet.er = true;
		pr.vlet.naam = "Zeemeeuw";
		pr.vlet.nummer = "1234";
		pr.vlet.plek = 3;
		kijk(m.zet_profiel(eigen::profiel_tekst(pr)), "een profiel met een eigen vlet");
	}
	m.vul_haven(true);
	m.zet_boot(3);
	m.zet_start_steiger();
	e.stap(5);
	kijk(m.in_eigen_vlet() && te_zien(m) == 9 && m.ligplaats_te_zien(3), "je eigen vlet, en alle zes de vletten en drie schouwen", te_zien(m), waar(e).d);
	in_uit(e);
	kijk(!m.te_voet() && zicht(e) > 0.5, "vrij zicht op je eigen vlet, naast de Thor (m ruimte, hoek)", zicht(e), m.schuin_achter(12.0));
	in_uit(e);
	kijk(kleinste(m) > 1.9, "ook nu ligt niemand op een ander", kleinste(m));
	{
		const Punt was = m.boot().plek;
		e.stap(1800);
		kijk(ver(m.boot().plek, was) < 1.0, "je eigen vlet blijft liggen", ver(m.boot().plek, was));
	}
	naar(e, 25.2);
	kijk_naar(e, 8.0, 25.2);
	in_uit(e);
	e.stap(3);
	kijk(m.boot_nr() == 3 && !m.in_eigen_vlet() && m.eigen_beeld().plek != 3, "overgestapt in de Draak van de club: " + m.meters().bericht);
	kijk(m.ligplaats_te_zien(EIGEN) && m.ligplaats_boot(EIGEN).uiterlijk->boot.naam == "Zeemeeuw" && te_zien(m) == 9, "en jouw vlet ligt er nog, met zijn naam", te_zien(m));
	in_uit(e);
	naar(e, 11.0);
	kijk_naar(e, 8.0, 11.0);
	const std::string prompt = m.meters().kan_motorboot;
	in_uit(e);
	e.stap(3);
	kijk(m.in_eigen_vlet() && prompt == "Zeemeeuw" && te_zien(m) == 9, "en weer terug in je eigen vlet: " + prompt, te_zien(m));

	// een les en weer terug
	m.begin_les("W1-01", false);
	e.stap(30);
	kijk(te_zien(m) == 0 || !m.in_les(), "in een les is de steiger leeg", te_zien(m));
	m.open_lessen();
	for (int i = 0; i < 4 && (m.in_les() || m.scherm_open()); i++) {
		SchermInvoer weg;
		weg.terug = true;
		m.scherm(1920, 1.0 / 60.0, weg, false, 1, 0);
		e.stap();
	}
	e.stap(5);
	kijk(m.te_voet() && te_zien(m) == 9, "na de les weer op de steiger", te_zien(m));

	// de vletten die rondvaren zijn niet van de club
	m.laat_rondvaren(true);
	e.stap(30);
	bool vreemd = !m.anderen().empty();
	for (const AndereBoot& a : m.anderen()) vreemd = vreemd && a.vloot >= boten::GAST;
	kijk(vreemd, "wie er rondvaart is niet van de club", static_cast<double>(m.anderen().size()));

	// op open water beginnen kan nog steeds
	m.zet_start(-283.0, -351.0, 73.0);
	e.stap(5);
	kijk(!m.te_voet() && m.meters().vast == 0 && m.meters().grootzeil_op && te_zien(m) == 9, "beginnen op de plas werkt zoals het was", m.meters().vaart_kn);

	// de kar staat op de kant: kom je aanvaren, dan zakt hij vanzelf, en je zwaard gaat vanzelf op
	const auto pad = [&](const std::vector<helling::Plek>& punten) { for (const helling::Plek& q : punten) e.loop(q.a, q.d, 25.0); };
	m.zet_start_steiger();
	e.stap(5);
	pad({{12.0, 1.0}, {12.5, -2.5}, {16.0, -4.0}, {16.0, -14.0}, {21.1, -15.0}});
	e.e();
	e.in.lopen.vooruit = 1.0;
	e.stap(3000), e.in = {};
	const double boven = e.t.naar_terrein(m.helling().kar.plek.x, m.helling().kar.plek.z).d;
	const Punt w = e.kaart(20.9, 11.0);
	m.zet_start(w.x, w.z, e.t.koers(0.0, -1.0) * 57.29577951308232);
	e.druk([](Invoer& i) { i.hijs_groot = i.hijs_fok = true; });
	e.in.grootschoot = -1.0;
	for (int i = 0; i < 2400 && m.meters().vast == 0; i++) e.stap();
	e.in = {};
	kijk(boven < -14.0 && m.meters().vast == 1, "zo de kar op varen, zonder hem eerst te laten zakken (waar hij stond)", boven, waar(e).d);

	// en met je boot in de loods stap je op de steiger gewoon in een andere
	kijk(klusproef::naar_binnen(e, helling::VRIJE_PLEK, false, 11.0), "je boot staat in de loods");
	pad({{12.7, -12.0}, {12.65, -14.5}, {14.4, -15.7}, {16.0, -14.0}, {16.0, -4.0}, {12.5, -2.5}, {12.0, 1.0}, {12.0, 18.0}});
	kijk_naar(e, 8.0, 18.0);
	in_uit(e);
	e.stap(5);
	kijk(!m.te_voet() && m.boot_nr() == 0 && m.meters().vast == 1 && te_zien(m) == 9 && !m.helling().bok[helling::VRIJE_PLEK].zichtbaar, "overgestapt; de scouts leggen je boot terug: " + m.meters().bericht, te_zien(m), e.ik().d);
	std::printf("%s\n", mis == 0 ? "Alles goed." : "Er ging iets mis.");
	return mis == 0 ? 0 : 1;
}
