// De praters (praters.h): wie er staat, wat hij zegt bij wat jij doet, en dat er nooit meer dan twee spraakwolken tegelijk zijn.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <map>
#include <set>

#include "../bron/gd.h"
#include "../helling/terrein.h"
#include "praters.h"
#include "vlet_spel.h"
#include "../../gereedschap/svg.h"
#include "meterbeeld.h"
#include "voorkeuren.h"

using namespace vletspel;

namespace {
bool heeft(const std::set<std::string>& zei, const Zinnen& uit) { return std::any_of(uit.begin(), uit.end(), [&](const char* z) { return zei.count(z) > 0; }); }

/// Laat overal op het scherm iemand praten; geeft terug hoe vaak een wolk ergens overheen valt of eruit steekt, en hoe vaak er geen plek was.
std::pair<int, int> wolk_botst(const VletSpel& s, double breed, size_t& vakken) {
	MeterVraag vraag;
	vraag.breed = breed, vraag.fps = 60, vraag.uitleg = true, vraag.bericht = "Je kunt hier aanleggen aan de steiger";
	std::vector<SchermVak> bezet;
	bezet_door(s.kaartje(breed), breed, bezet);
	bezet_door(meterbeeld(s.meters(), vraag), breed, bezet);
	vakken = bezet.size();
	int mis = 0, weg = 0;
	for (double x = 0.0; x <= breed; x += 24.0) for (double y = 0.0; y <= 1080.0; y += 24.0) {
		bool er = false;
		for (const MeterDing& d : spraakwolken({{"Met die vaart leg je aan in de keuken, en dan mag jij afwassen.", x, y}}, breed, bezet)) {
			if (d.soort != MeterDing::VAK) continue;
			er = true;
			const double l = d.punten[0], t = d.punten[1], r = l + d.punten[2], o = t + d.punten[3];
			mis += l < 0.0 || t < 0.0 || r > breed || o > 1080.0;
			for (const SchermVak& q : bezet) mis += l < q.x + q.b && q.x < r && t < q.y + q.h && q.y < o;
		}
		weg += !er;
	}
	return {mis, weg};
}
}

int test_praters(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s praters, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const BalkonZinnen& B = BALKON_Z;

	// los van het spel: de regels van het balkon
	const auto kijk = [&](Praters::Ziet z, double va, double vd, double duurt) {
		Praters p;
		std::set<std::string> zei;
		for (int i = 0; i < static_cast<int>(duurt * 30.0); i++) {
			for (Praters::Boot* b : {&z.mijn}) if (b->id >= 0) b->p.a += va / 30.0, b->p.d += vd / 30.0, b->voor = b->achter = b->p, z.jij = b->p;
			for (Praters::Boot& b : z.anderen) b.p.a += va / 30.0, b.p.d += vd / 30.0;
			p.stap(1.0 / 30.0, z);
			for (const Prater& q : p.wie) if (q.groep == Prater::BALKON && !q.zegt.empty()) zei.insert(q.zegt);
		}
		return zei;
	};
	const auto bootje = [](double a, double d, double v, bool avontuur = false) { Praters::Ziet z; z.mijn = {1, {a, d}, {a, d}, {a, d}, v, avontuur}; z.jij = {a, d}; return z; };
	Praters::Ziet z = bootje(5.0, 60.0, 2.6);
	meld(heeft(kijk(z, 0.0, -2.0, 25.0), B.te_snel), "je komt te hard binnen");
	z = bootje(0.0, 60.0, 3.0), z.motor = true, z.gas = 0.9;
	meld(heeft(kijk(z, 0.0, 0.0, 30.0), B.veel_gas), "je geeft te veel gas");
	meld(heeft(kijk(bootje(5.0, 30.0, 0.2), 0.0, 0.0, 30.0), B.te_langzaam), "je gaat te langzaam");
	meld(heeft(kijk(bootje(5.0, 30.0, 1.0), 0.0, 0.0, 30.0), B.gewoon), "je doet het goed, en dan is het ook niet goed");
	z = bootje(15.5, 70.0, 1.2, true), z.motor = true;
	meld(heeft(kijk(z, 0.0, -1.2, 25.0), B.avontuur_binnen), "de Avontuur komt binnen");
	z = bootje(15.5, 25.0, 1.2, true), z.motor = true;
	meld(heeft(kijk(z, 0.0, 1.2, 25.0), B.avontuur_weg), "de Avontuur vaart weg");
	z = {}, z.te_voet = true, z.jij = {12.0, 5.0}, z.anderen = {{110, {15.5, 60.0}, {}, {}, 1.2, true}};
	meld(heeft(kijk(z, 0.0, -1.2, 25.0), B.avontuur_binnen), "ook als een ander hem vaart");
	z = bootje(5.0, 60.0, 2.6), z.telt = false;
	meld(kijk(z, 0.0, -2.0, 25.0).empty(), "in een les of wedstrijd zeggen ze niets");
	std::set<const char*> dubbel;
	size_t langst = 0, zinnen = 0;
	for (const Zinnen* q : {&B.klap, &B.nat, &B.te_snel, &B.veel_gas, &B.te_langzaam, &B.roeien, &B.scheef, &B.bak, &B.grond, &B.aangelegd, &B.vertrekt, &B.gewoon, &B.avontuur_binnen, &B.avontuur_weg, &B.anderen, &B.te_voet, &B.op_balkon, &B.bami, &B.onder_elkaar, &B.antwoord, &WACHT_Z, &WACHT_NOG, &WACHT_WEG})
		for (const char* t : *q) langst = std::max(langst, std::string(t).size()), zinnen++;
	meld(langst < 75, "de zinnen zijn kort genoeg voor een wolkje (langste, aantal)", static_cast<double>(langst), static_cast<double>(zinnen));

	// in het spel
	helling::Terrein t;      // zoals in motorboot_beeld.json
	t.nul[0] = -566.6, t.nul[1] = -68.4;
	t.langs[0] = -0.4132046, t.langs[1] = 0.9106383, t.uit[0] = 0.9106383, t.uit[1] = 0.4132046;
	const auto begin = [&](double a, double d, double da, double dd) {
		double x = 0.0, zk = 0.0;
		t.naar_kaart({a, d}, x, zk);
		s.zet_start(x, zk, zeil::rad_to_deg(t.koers(da, dd)));
		Invoer strijk;
		strijk.hijs_groot = strijk.hijs_fok = true;
		s.verder(1.0 / 60.0, strijk);
	};
	struct Vorig { Punt p; double koers; };
	std::map<const Lijf*, Vorig> was;
	std::set<std::string> zei;
	std::set<const Lijf*> hoog;
	size_t wolken = 0;
	double stap = 0.0, draai = 0.0, tol = 0.0;
	const auto tik = [&](const Invoer& in) {
		s.verder(1.0 / 60.0, in);
		wolken = std::max(wolken, s.wolken().size());
		std::map<const Lijf*, Vorig> nu;      // wie uit het zicht was, telt opnieuw
		for (const AndereLoper& l : s.klussers()) {
			if (l.plek.y > 3.0) hoog.insert(l.lijf);
			if (!l.naam.empty()) zei.insert(l.naam);
			const auto v = was.find(l.lijf);
			if (v != was.end()) {
				stap = std::fmax(stap, std::hypot(l.plek.x - v->second.p.x, l.plek.y - v->second.p.y, l.plek.z - v->second.p.z));
				tol = std::fmax(tol, std::fabs(std::remainder(l.koers - v->second.koers, zeil::GD_TAU)));
			}
			nu[l.lijf] = {l.plek, l.koers};
		}
		was.swap(nu);
	};
	const auto jij = [&] { return t.naar_terrein(s.loper().x, s.loper().z); };
	const auto loop_naar = [&](const helling::Plek& heen, double hoogstens) {
		Invoer in;
		in.lopen.vooruit = 1.0;
		in.lopen.rennen = true;
		for (int i = 0; i < 60 * hoogstens && helling::afstand(jij(), heen) > 0.6; i++) {
			double x = 0.0, zk = 0.0;
			t.naar_kaart(heen, x, zk);
			in.lopen.kijk = std::atan2(zk - s.loper().z, -(x - s.loper().x));
			tik(in);
		}
		return helling::afstand(jij(), heen) <= 0.6;
	};
	Invoer niets, eruit;
	eruit.in_uit = true;
	s.zet_windkracht(1.0);
	begin(9.0, 24.0, 0.0, -1.0);
	for (int i = 0; i < 60 * 20; i++) tik(niets);
	meld(hoog.size() == 4, "er staan er vier op het balkon", static_cast<double>(hoog.size()));

	// de wolken blijven van het kaartje, de meters en de melding af
	const double kaart_was = wil(KAARTJE);
	for (const double k : {1.0, 2.0}) for (const double breed : {1920.0, 1440.0, 2560.0}) {
		zet_voorkeur(KAARTJE, k);
		size_t vakken = 0;
		const auto [botst, weg] = wolk_botst(s, breed, vakken);
		meld(vakken >= 4 && botst == 0, k > 1.0 ? "groot kaartje: geen wolk eroverheen (breed, vakken)" : "geen wolk over kaartje, meters of melding (breed, vakken)", breed, static_cast<double>(vakken));
		meld(weg == 0, "en er is altijd plek voor (breed, keer geen plek)", breed, weg);
	}
	zet_voorkeur(KAARTJE, 1.0);
	if (const char* pad = std::getenv("WOLKEN_SVG")) {
		MeterVraag vraag;
		vraag.breed = 1920.0, vraag.fps = 60, vraag.bericht = "Je kunt hier aanleggen aan de steiger";
		std::vector<MeterDing> al = s.kaartje(1920.0);
		const std::vector<MeterDing> meters = meterbeeld(s.meters(), vraag);
		al.insert(al.end(), meters.begin(), meters.end());
		std::vector<SchermVak> bezet;
		bezet_door(al, 1920.0, bezet);
		std::vector<MeterDing> uit = spraakwolken({{"Mijn oma roeit harder. Tegenstroom.", 1790.0, 260.0}, {"Zo, heb je haast of kun je niet remmen?", 1700.0, 960.0}}, 1920.0, bezet);
		uit.insert(uit.end(), al.begin(), al.end());
		if (std::FILE* f = std::fopen(pad, "w")) schrijf_svg(f, uit), std::fclose(f);
	}
	zet_voorkeur(KAARTJE, kaart_was);

	// aan wal
	begin(13.95, 2.2, 0.0, 1.0);      // tussen de steiger en de Avontuur
	for (int i = 0; i < 30; i++) tik(niets);
	tik(eruit);
	for (int i = 0; i < 60 * 4; i++) tik(niets);      // uitstappen
	meld(s.te_voet(), "je stapt uit op de steiger");

	// naar het welpenlokaal en dan naar Aeolus
	const bool er = loop_naar({16.0, -0.8}, 40.0) && loop_naar({16.0, -22.0}, 15.0) && loop_naar({14.0, -28.0}, 15.0) && loop_naar({16.6, -39.3}, 15.0) && loop_naar({11.5, -39.3}, 15.0);
	meld(er, "je kunt naar het welpenlokaal lopen (a, d)", jij().a, jij().d);
	zei.clear();
	double wijd = 0.0;
	for (int i = 0; i < 60 * 22; i++) {
		tik(niets);
		for (const AndereLoper& l : s.klussers()) if (helling::afstand(t.naar_terrein(l.plek.x, l.plek.z), {9.45, -37.55}) < 1.0) wijd = std::fmax(wijd, l.lijf->hand()[2]);
	}
	int gezegd = 0;
	for (const char* q : WACHT_Z) gezegd += static_cast<int>(zei.count(q));
	meld(gezegd == static_cast<int>(WACHT_Z.size()), "daar moet je een dweil zoeken en mag je niet poepen (zinnen)", gezegd);
	meld(wijd > 0.4, "hij staat met zijn armen wijd voor de deur (m opzij)", wijd);
	const bool buiten = loop_naar({16.6, -39.3}, 10.0) && loop_naar({19.8, -44.0}, 15.0) && loop_naar({20.0, -49.0}, 15.0) && loop_naar({34.5, -49.0}, 20.0) && loop_naar({34.4, -45.0}, 15.0);
	meld(buiten, "je kunt bij Aeolus naar binnen lopen (a, d)", jij().a, jij().d);
	zei.clear();
	for (int i = 0; i < 60 * 45; i++) tik(niets);
	int regels = 0;
	for (const Verhaal& v : VERHALEN) for (const Verhaal::Regel& r : v.regels) regels += static_cast<int>(zei.count(r.zin));
	meld(regels >= 6, "daar vertellen ze elkaar sterke verhalen (regels)", regels);
	meld(wolken >= 1 && wolken <= Wolken::HOOGSTENS, "nooit meer dan twee spraakwolken tegelijk", static_cast<double>(wolken));
	meld(stap < 0.15 && tol < 0.15, "niemand springt of tolt (m, rad per beeld)", stap, tol);
	s.zet_windkracht(4.0);
	return mis;
}
