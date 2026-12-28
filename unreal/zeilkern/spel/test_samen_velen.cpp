// Samen zeilen met acht spelers: iedereen ziet iedereen, de Avontuur met mensen aan dek, de sluis, slepen, en wegvallen en terugkomen.
//   test_samen_velen <map van het spel> [vrij|race]
#include "test_samen_velen.h"

#include <chrono>

#include "../route/sluizen.h"

using namespace velen;

namespace {
void meedoen(bool race) {
	for (int i = 0; i < ALLEN; i++) w.doe_mee(w.p[static_cast<size_t>(i)], i == GUUS ? 48961 : 0);
	w.kijk(w.tot(5.0, [] { for (int i = 0; i < ALLEN; i++) if (!s(i).samen()) return false; return true; }), "acht spelers doen tegelijk mee");
	w.loop(1.0);
	bool elk = true, los = true;
	double dicht = 1e9;
	for (int i = 0; i < ALLEN; i++) for (int k = 0; k < ALLEN; k++) {
		if (i == k) continue;
		const AndereBoot* b = w.boot(i, NAMEN[k]);
		elk = elk && b && b->vloot == s(k).boot_nr();
		los = los && (race || s(i).boot_nr() != s(k).boot_nr());      // in een wedstrijd vaart iedereen in een vlet, en daar zijn er zes van
		dicht = std::fmin(dicht, ver(s(i).boot().plek, s(k).boot().plek));
	}
	w.kijk(elk && los, race ? "iedereen ziet de zeven anderen, in de vlet waarin ze echt varen" : "iedereen ziet de zeven anderen, ieder in een eigen boot");
	w.kijk(dicht > 4.0, "niemand begint boven op een ander, dichtstbij " + getal(dicht) + " m");
}

void varen() {
	for (int i = 0; i < ALLEN; i++) {
		in(i).automaat = true;
		in(i).koers_doel = 100.0 + 12.0 * i;
	}
	w.loop(6.0);
	double mis = 0.0;
	std::vector<std::vector<Punt>> spoor(ALLEN);
	const auto begin = std::chrono::steady_clock::now();
	w.tot(6.0, [&] {
		for (int i = 0; i < ALLEN; i++) spoor[i].push_back(s(i).boot().plek);
		if (spoor[0].size() < 12) return false;
		for (int i = 0; i < ALLEN; i++) for (int k = 0; k < ALLEN; k++) {
			const AndereBoot* b = i == k ? nullptr : w.boot(i, NAMEN[k]);
			if (!b) continue;
			double best = 1e9;
			for (size_t q = spoor[k].size() - 12; q < spoor[k].size(); q++) best = std::fmin(best, ver(b->boot.plek, spoor[k][q]));
			mis = std::fmax(mis, best);
		}
		return false;
	});
	const double ms = std::chrono::duration<double, std::milli>(std::chrono::steady_clock::now() - begin).count() / 360.0 / ALLEN;
	w.kijk(mis < 0.2, "ieder vaart bij alle anderen waar hij echt vaart, hooguit " + getal(mis) + " m mis");
	w.kijk(ms < 8.0, "een beeld rekenen met zeven anderen: " + getal(ms) + " ms");
	for (int i = 0; i < ALLEN; i++) in(i) = {};
}

/// Bram en Casper lopen op het dek terwijl Anna de Avontuur vaart; Daan kijkt vanaf zijn vlet.
void avontuur() {
	for (int i : {BRAM, CASPER}) {      // aan boord: aan het stuur en weer eraf
		s(i).neem_motorboot(AVONTUUR);
		w.loop(0.5);
		in(i).in_uit = true;
		w.loop(0.7);
	}
	w.kijk(s(BRAM).te_voet() && s(CASPER).te_voet(), "Bram en Casper staan op de Avontuur");
	s(ANNA).leg_motorboot(AVONTUUR, 60.0, 0.0, 90.0);
	in(ANNA).gas = 1.0;
	w.loop(1.0);
	w.kijk(s(ANNA).meters().motor_soort == "avontuur", "Anna vaart hem");
	w.loop(12.0);
	const auto dek = [&](int bij, int wie) {
		const AndereLoper* l = w.loper(bij, NAMEN[wie]);
		return l ? in_boot(s(bij).motorboten()[AVONTUUR].boot, l->plek) : Punt{1e9, 0.0, 0.0};
	};
	const auto zelf = [&](int wie) { return in_boot(s(wie).motorboten()[AVONTUUR].boot, s(wie).loper()); };
	double fout[3] = {};
	w.tot(4.0, [&] {
		const Punt eigen = zelf(BRAM);
		int n = 0;
		for (const int bij : {ANNA, CASPER, DAAN}) {
			const Punt q = dek(bij, BRAM);
			fout[n] = std::fmax(fout[n], std::hypot(std::hypot(q.x - eigen.x, q.z - eigen.z), q.y - eigen.y));
			n++;
		}
		return false;
	});
	const Punt b = zelf(BRAM);
	w.kijk(std::hypot(b.x, b.z) < 13.0, "Bram vaart mee aan dek, " + getal(b.x) + " m voor het midden; het schip vaart " + getal(s(ANNA).meters().vaart_kn) + " kn");
	w.kijk(std::fmax(fout[0], std::fmax(fout[1], fout[2])) < 0.1, "hij staat bij Anna, Casper en Daan op dezelfde plek aan dek, " + getal(fout[0]) + ", " + getal(fout[1]) + " en " + getal(fout[2]) + " m mis");
	in(ANNA) = {};
	in(ANNA).stuurhut = true;
	w.loop(10.0);
	bool laag = true;
	const auto hut = [&](int i) -> const MotorBeeld& { return s(i).motorboten()[AVONTUUR]; };
	for (size_t d = 0; d < hut(ANNA).delen.size(); d++) for (const int i : {BRAM, DAAN}) laag = laag && std::fabs(hut(i).delen[d].stand.plek.y - hut(ANNA).delen[d].stand.plek.y) < 0.2;
	w.kijk(laag, "de stuurhut gaat bij iedereen omlaag");
}

/// Daan haakt zijn vlet achter de Thor en laat het stuur los; Eva neemt het over terwijl hij nog drijft.
void slepen() {
	in(DAAN).hijs_groot = in(DAAN).hijs_fok = true;
	w.loop(15.0);      // hij drijft uit
	s(DAAN).neem_sleper(THOR);
	w.loop(0.3);
	in(DAAN).gas = 0.6;
	w.tot(5.0, [] { return !s(DAAN).meters().motor_vast; });
	in(DAAN).vastmaken = true;
	std::string zei;
	w.tot(0.3, [&] { if (zei.empty()) zei = s(DAAN).meters().bericht; return false; });
	w.kijk(!s(DAAN).meters().sleper.empty(), "Daan hangt zijn vlet achter de Thor: " + zei);
	in(DAAN).gas = 0.0;
	s(EVA).neem_motorboot(THOR);
	w.kijk(s(EVA).meters().bericht.find("Daan vaart al") == 0, "zolang Daan stuurt kan Eva het stuur niet pakken");
	in(DAAN).in_uit = true;
	w.loop(1.0);
	const Houding h = s(DAAN).motorboten()[THOR].boot;
	w.kijk(s(DAAN).te_voet(), "hij laat het stuur los");
	s(EVA).leg_motorboot(THOR, h.plek.x, h.plek.z, std::atan2(h.x.x, -h.x.z) * 180.0 / 3.14159265);
	w.loop(1.0);
	in(EVA).gas = 0.6;
	w.loop(25.0);
	const Punt nu = s(DAAN).motorboten()[THOR].boot.plek;
	const double lijn = ver(s(DAAN).boot().plek, nu);
	w.kijk(ver(h.plek, nu) > 8.0 && lijn < 16.0 && !s(DAAN).meters().sleper.empty(), "Eva neemt het over en sleept Daans vlet mee, " + getal(ver(h.plek, nu)) + " m ver, " + getal(lijn) + " m erachter");
	const AndereBoot* b = w.boot(FINN, "Daan");
	const AndereLoper* l = w.loper(FINN, "Daan");
	w.kijk(l && ver(l->plek, s(FINN).motorboten()[THOR].boot.plek) < 5.0, "Daan staat bij Finn op het dek van de Thor");
	if (!b) for (const AndereBoot& q : s(FINN).anderen()) if (q.vloot == s(DAAN).boot_nr()) b = &q;
	w.kijk(b && b->sleeplijn.size() == 10 && ver(b->boot.plek, s(DAAN).boot().plek) < 0.8, "en zijn vlet hangt daar ook aan de lijn");
	in(EVA) = {};
}

/// Bij het Kralingseverlaat: iemand ligt tussen de deuren, twee drukken tegelijk op de knop, en iedereen ziet dezelfde stand.
void sluis() {
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(w.map, "route.json"))["sluizen"]);
	const route::Sluis& sl = kaart.lijst[0];
	const double koers = std::atan2(zeil::getal(sl.r.x), -zeil::getal(sl.r.y)) * 180.0 / 3.14159265;
	const auto leg = [&](int i, double langs) {
		const zeil::Vector2 p = sl.a + sl.r * langs;
		s(i).zet_start(p.x, p.y, koers);
	};
	for (const int i : {EVA, FINN, HANNA}) {      // eerst alles in de vlet, met de zeilen neer
		if (s(i).meters().motor_soort != "") in(i).roep_motorboot = true;
		w.loop(0.1);
		in(i).hijs_groot = in(i).hijs_fok = true;
	}
	leg(EVA, sl.lang * 0.5 - 4.0);
	leg(FINN, sl.lang * 0.5 + 4.0);
	leg(HANNA, sl.lang);
	w.loop(0.6);
	const auto deur = [&](int i, int k) { return s(i).sluisdeuren()[static_cast<size_t>(k)]; };
	const bool open = deur(EVA, 1).groen;
	in(EVA).sluis = true;
	std::string zei;
	w.tot(0.5, [&] { if (zei.empty()) zei = s(EVA).meters().bericht; return false; });
	w.kijk(open && deur(EVA, 1).groen && zei.find("tussen de deuren") != std::string::npos, "met Hanna tussen de deuren blijven die open: " + zei);
	leg(HANNA, sl.lang + 14.0);
	w.loop(0.5);
	in(EVA).sluis = in(FINN).sluis = true;
	w.loop(18.0);
	bool gelijk = true;
	for (int i = 0; i < ALLEN; i++) gelijk = gelijk && std::fabs(deur(i, 1).kolk - deur(EVA, 1).kolk) < 0.03 && !deur(i, 1).groen;
	w.kijk(gelijk && deur(EVA, 1).kolk > 0.2, "twee drukken tegelijk: bij alle acht gaan dezelfde deuren dicht, het water staat op " + getal(deur(EVA, 1).kolk) + " m");
	w.loop(26.0);
	in(EVA).vastmaken = in(FINN).vastmaken = true;
	int lijnen = 0;
	w.tot(6.0, [&] {
		lijnen = 0;
		for (const char* wie : {"Eva", "Finn"}) if (const AndereBoot* q = w.boot(HANNA, wie)) lijnen += static_cast<int>(q->sleeplijn.size());
		return lijnen == 8;
	});
	w.kijk(s(EVA).meters().vast == 1 && s(FINN).meters().vast == 1 && lijnen == 8, "Hanna ziet de lijnen van allebei om de bolders, " + std::to_string(lijnen) + " stukken");
	const double hoog = s(EVA).boot().plek.y, naast = s(FINN).boot().plek.y;
	const AndereBoot* b = w.boot(HANNA, "Eva");
	w.kijk(deur(HANNA, 0).groen && hoog > 1.2 && naast > 1.2 && b && std::fabs(b->boot.plek.y - hoog) < 0.1, "de twee boten komen samen omhoog, " + getal(hoog) + " m, en Hanna ziet dat");
}

/// De Avontuur ligt vast in de kolk van de Bergsluis: de anderen zien zijn twee landvasten.
void schip_in_sluis() {
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(w.map, "route.json"))["sluizen"]);
	const route::Sluis& sl = kaart.lijst[1];
	const zeil::Vector2 p = sl.a + sl.r * 40.0;
	if (s(ANNA).meters().motor_soort != "avontuur") s(ANNA).neem_motorboot(AVONTUUR);
	w.loop(1.0);
	s(ANNA).leg_motorboot(AVONTUUR, p.x, p.y, std::atan2(zeil::getal(sl.r.x), -zeil::getal(sl.r.y)) * 180.0 / 3.14159265);
	w.loop(1.0);
	in(ANNA).vastmaken = true;
	w.loop(2.0);
	const auto touw = [](int i) { return s(i).motorboten()[AVONTUUR].touwen.size(); };
	w.kijk(s(ANNA).meters().landvast_vast[0] && touw(ANNA) > 20 && touw(HANNA) == touw(ANNA), "de Avontuur vast in de Bergsluis: Anna en Hanna zien evenveel touw, " + std::to_string(touw(ANNA)) + " en " + std::to_string(touw(HANNA)) + " stukjes");
}

/// Wie eerst alleen schutte en dan pas meedoet, ziet de sluis zoals de anderen.
void laatkomer() {
	const double toen = w.p[HANNA].s->tijd();
	s(HANNA).sluit_samen();
	w.tot(3.0, [] { return w.huis.spellen[0]->spelers.size() == 7; });
	in(HANNA).sluis = true;      // ze ligt nog voor de deur
	w.loop(1.0);
	w.doe_mee(w.p[HANNA]);
	w.loop(3.0);
	bool gelijk = s(HANNA).samen() && toen > 0.0;
	for (int k = 0; k < 2; k++) gelijk = gelijk && std::fabs(s(HANNA).sluisdeuren()[k].kolk - s(EVA).sluisdeuren()[k].kolk) < 0.03 && s(HANNA).sluisdeuren()[k].groen == s(EVA).sluisdeuren()[k].groen;
	w.kijk(gelijk, "Hanna schut alleen, doet weer mee en ziet de sluis zoals Eva");
}

/// De wifi van Guus valt weg terwijl hij in een RIB vaart. Daarna komt hij vanzelf terug.
void wegvallen() {
	in(GUUS).roep_motorboot = true;
	w.loop(1.0);
	const std::string soort = s(GUUS).meters().motor_soort;
	const int boot = s(GUUS).boot_nr();
	net::SlechtNet& wifi = *w.p[GUUS].net;
	wifi.weg = true;
	const double echt = net::seconden();
	bool merkte = false;
	while (net::seconden() - echt < 45.0 && !merkte) merkte = w.tot(1.0, [] { return s(GUUS).anderen().empty(); });
	w.kijk(merkte && s(GUUS).samen(), "de wifi van Guus valt weg, na " + getal(net::seconden() - echt) + " s merkt zijn spel dat");
	w.loop(4.0);
	const Punt hier = s(GUUS).vaartuig().plek;
	wifi.weg = false;
	const double t = w.nu;
	const bool terug = w.tot(20.0, [] { return s(GUUS).anderen().size() == 7; });
	w.kijk(terug, "hij komt vanzelf terug, na " + getal(w.nu - t) + " s");
	w.loop(1.5);
	int guus = 0;
	for (const net::Speler& p : w.huis.spellen[0]->spelers) guus += p.naam.rfind("Guus", 0) == 0;
	w.kijk(w.huis.spellen[0]->spelers.size() == 8 && guus == 1 && s(GUUS).boot_nr() == boot, "er is maar een Guus, met zijn eigen boot");
	w.kijk(!soort.empty() && s(GUUS).meters().motor_soort == soort && ver(hier, s(GUUS).vaartuig().plek) < 8.0, "hij zit nog in dezelfde RIB, op dezelfde plek");
	in(GUUS).gas = 0.4;
	w.loop(4.0);
	double dicht = 1e9;
	for (const MotorBeeld& m : s(ANNA).motorboten()) if (m.sleutel == "rib" && m.zichtbaar) dicht = std::fmin(dicht, ver(m.boot.plek, s(GUUS).vaartuig().plek));
	w.kijk(dicht < 4.0 && ver(hier, s(GUUS).vaartuig().plek) > 1.0, "en Anna ziet hem weer varen, " + getal(dicht) + " m mis");
}

/// Acht aan de start, en Hanna valt halverwege weg: de rest vaart gewoon door en iedereen heeft dezelfde stand.
void race() {
	const auto stand = [] { return *w.huis.spellen[0]->wedstrijd(); };
	double dicht = 1e9;
	bool klaar = true;
	for (int i = 0; i < ALLEN; i++) {
		klaar = klaar && s(i).in_les();
		for (int k = 0; k < i; k++) dicht = std::fmin(dicht, ver(s(i).boot().plek, s(k).boot().plek));
	}
	w.kijk(klaar && stand().vaarders.size() == 8 && dicht > 4.0, "acht boten achter de startlijn, dichtstbij " + getal(dicht) + " m");
	w.huis.spellen[0]->wens({net::Wens::RACE_START, 0, 0.0, 0.0, 0});
	w.loop(1.0);
	w.kijk(stand().fase == net::Wedloop::AFTELLEN, "het aftellen begint");
	for (int i = 0; i < ALLEN; i++) {
		in(i).automaat = true;
		in(i).koers_doel = 285.0 + 5.0 * i;
	}
	w.kijk(w.tot(25.0, [&] { return stand().fase == net::Wedloop::BEZIG; }), "de toeter gaat");
	w.loop(5.0);
	s(HANNA).sluit_samen();
	w.loop(3.0);
	bool door = stand().fase == net::Wedloop::BEZIG && stand().vaarders.size() == 7;
	for (int i = 0; i < HANNA; i++) door = door && s(i).in_les() && s(i).anderen().size() == 6;
	w.kijk(door, "Hanna gaat weg: de andere zeven varen de wedstrijd gewoon door");
	w.doe_mee(w.p[HANNA]);
	w.loop(3.0);
	w.kijk(s(HANNA).samen() && w.huis.spellen[0]->spelers.size() == 8 && stand().fase == net::Wedloop::BEZIG, "ze komt terug terwijl de wedstrijd loopt, met " + std::to_string(stand().vaarders.size()) + " in de stand");
}
}

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	const bool is_race = argc > 2 && std::string(argv[2]) == "race";
	w.kijk(w.open(48960, is_race), "de server is open");
	for (const char* n : NAMEN) w.erbij(n);
	meedoen(is_race);
	if (is_race) race();
	else {
		varen();
		avontuur();
		slepen();
		sluis();
		schip_in_sluis();
		laatkomer();
		wegvallen();
	}
	w.p.clear();      // afsluiten midden in het spel moet ook goed gaan
	std::printf("samen met velen: %d fout\n", w.mis);
	return w.mis != 0;
}
