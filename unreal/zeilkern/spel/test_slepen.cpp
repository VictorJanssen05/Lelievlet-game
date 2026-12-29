// Slepen met alles: elke motorboot sleept de andere, een boot van de steiger, een vlet van de computer, en de sleepboot van de computer sleept jou.
//   test_slepen <map van het spel> [deel]
#include <cmath>
#include <cstdio>

#include "../boten/vloot.h"
#include "lees_los.h"
#include "test_klusser.h"

using namespace vletspel;
using klusproef::Speler;

namespace {
int mis = 0;
void kijk(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s slepen: %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}
double ver(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.z - b.z); }
enum { RIB, BALDUR, THOR, AVONTUUR };
constexpr double GRADEN = 57.29577951308232;

struct Proef : Speler {
	explicit Proef(const std::string& map, int gebied = 0) {
		kijk(s.laad([&](const char* n) { return lees_los(map, n); }, gebied).empty(), "het spel laadt");
		s.zet_windkracht(2.0);
	}
	void tijd(double t) { stap(static_cast<int>(t * 60.0)); }
	void knop(bool Invoer::*welke) { druk([&](Invoer& i) { i.*welke = true; }); }
	/// Leg motorboot voor vlak voor motorboot achter, met de achterkant naar hem toe, en stap in de voorste.
	void op_een_rij(int voor, int achter, double afstand) {
		s.leg_motorboot(achter, 0.0, 60.0, 90.0);
		s.leg_motorboot(voor, afstand, 60.0, 90.0);
		if (voor == AVONTUUR) knop(&Invoer::vastmaken);
		tijd(0.2);
	}
	/// Sleep een tijd en geef de vaart aan het eind.
	double sleep(double t) {
		in.gas = 1.0;
		tijd(t);
		in.gas = 0.0;
		return s.meters().vaart_ms;
	}
};

const char* const NAAM[] = {"RIB", "Baldur", "Thor", "Avontuur"};

/// voor sleept achter vanuit stilstand; geeft de vaart na een halve minuut vol gas.
double paar(const std::string& map, int voor, int achter) {
	constexpr double BOEG[] = {1.6, 2.3, 3.9, 11.5}, BETING[] = {1.7, 1.2, 2.1, 12.6};
	Proef p(map);
	VletSpel& s = p.s;
	const double af = BOEG[achter] + BETING[voor] + 5.0;
	const std::string wat = std::string(NAAM[voor]) + " sleept de " + NAAM[achter];
	s.zet_start(0.0, 0.0, 90.0);
	p.op_een_rij(voor, achter, af);
	p.knop(&Invoer::slepen);
	kijk(s.meters().sleep_wie.find(std::string("de ") + NAAM[achter]) == 0, wat + ": " + s.meters().bericht);
	const double vaart = p.sleep(30.0);
	const Houding h = s.motorboten()[static_cast<size_t>(achter)].boot, v = s.vaartuig();
	kijk(!s.meters().sleep_wie.empty() && ver(h.plek, v.plek) < af + 8.0 && h.y.y > 0.8 && v.y.y > 0.8, wat + " (m/s na 30 s, m ertussen)", vaart, ver(h.plek, v.plek));
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie.empty(), wat + ": weer los");
	return vaart;
}

/// De echte gewichten: een licht bootje achter een zwaar schip merk je niet, een zwaar schip achter een licht bootje komt amper op gang.
void gewichten(const std::string& map, int voor) {
	double vaart[4] = {};
	for (int k = 0; k < 4; k++) if (k != voor) vaart[k] = paar(map, voor, k);
	if (voor == AVONTUUR) {
		Proef p(map);
		p.s.zet_start(0.0, 0.0, 90.0);
		p.s.leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
		p.knop(&Invoer::vastmaken);
		const double alleen = p.sleep(30.0);
		kijk(vaart[RIB] > 0.85 * alleen, "de Avontuur merkt de RIB amper (m/s met en zonder)", vaart[RIB], alleen);
	} else kijk(vaart[AVONTUUR] > 0.02 && vaart[AVONTUUR] < 0.5 * vaart[voor == THOR ? BALDUR : THOR], std::string("45 ton achter de ") + NAAM[voor] + " komt traag op gang (m/s, en met een lichtere boot)", vaart[AVONTUUR], vaart[voor == THOR ? BALDUR : THOR]);
}

/// Een lijn naar de voorkant of de achterkant van de Avontuur, vanaf elke boot; los in het water of nog vast aan zijn eigen steiger.
void kanten(const std::string& map, int voor) {
	for (const bool achter : {false, true}) for (const bool steiger : {false, true}) {
		Proef p(map);
		VletSpel& s = p.s;
		s.zet_start(0.0, 0.0, 90.0);
		if (!steiger) s.leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
		p.stap(2);
		const double eind = achter ? -12.6 : 11.5;
		const auto punt = [&](double x) { const Houding h = s.motorboten()[AVONTUUR].boot; return Punt{h.plek.x + h.x.x * x, 0.0, h.plek.z + h.x.z * x}; };
		const Punt was = punt(eind);
		Punt q = punt(eind + (achter ? -7.0 : 7.0));
		const Houding a = s.motorboten()[AVONTUUR].boot;
		double koers = std::atan2(a.x.x, -a.x.z) * GRADEN + (achter ? 180.0 : 0.0);
		if (steiger) {      // opzij, aan bakboord: daar is water, en de Baldur ligt er vlak naast
			if (voor != BALDUR) s.leg_motorboot(BALDUR, 0.0, 60.0, 90.0);
			q = punt(eind);
			q.x += a.x.z * 7.0;
			q.z -= a.x.x * 7.0;
			koers = std::atan2(a.x.z, a.x.x) * GRADEN;
		}
		s.leg_motorboot(voor, q.x, q.z, koers);
		p.tijd(0.2);
		const std::string wat = std::string(NAAM[voor]) + (achter ? ", achterkant" : ", voorkant") + (steiger ? ", aan de steiger" : "");
		const std::string bied = s.meters().haak_wie;
		p.knop(&Invoer::vastmaken);
		kijk(bied == s.meters().sleep_wie && bied.find(achter ? "achterkant" : "voorkant") != std::string::npos, wat + ": " + s.meters().bericht + " [" + bied + "]");
		p.sleep(40.0);
		const Punt nu = punt(eind), midden = punt(0.0), ik = s.vaartuig().plek;
		kijk(!s.meters().sleep_wie.empty() && ver(nu, was) > (voor == THOR && !steiger ? 20.0 : 5.0) && ver(nu, ik) < 14.0 && ver(nu, ik) < ver(midden, ik) - 3.0, wat + " trekt (m gevaren, m aan de lijn)", ver(nu, was), ver(nu, ik));
		int stukjes = 0;
		for (const Houding& t : s.motorboten()[static_cast<size_t>(voor)].touwen) stukjes += t.zichtbaar ? 1 : 0;
		kijk(stukjes >= 10, wat + ": de lijn is te zien (stukjes)", stukjes);
		p.knop(&Invoer::vastmaken);
		kijk(s.meters().sleep_wie.empty(), wat + ": weer los");
	}
}

/// De Avontuur met een hele sleep: je eigen vlet, de Baldur en de RIB achter elkaar. En een boot die je niet kwijtraakt als je uitstapt.
void trein(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.zet_start(-0.0, 0.0, 90.0);
	p.knop(&Invoer::hijs_groot);
	p.knop(&Invoer::hijs_fok);
	p.tijd(20.0);
	s.neem_sleper(AVONTUUR);
	p.knop(&Invoer::vastmaken);
	p.tijd(0.2);
	kijk(s.meters().kan_haken && s.meters().haak_wie == "je eigen boot", "vastmaken biedt je eigen boot aan");
	p.knop(&Invoer::vastmaken);
	kijk(s.meters().sleep_wie == "je eigen boot", "vastgemaakt: " + s.meters().bericht);
	p.sleep(15.0);
	p.tijd(30.0);
	kijk(!s.meters().sleep_wie.empty() && ver(s.boot().plek, s.vaartuig().plek) > 13.0, "uitdrijven: de vlet blijft achter de Avontuur (m)", ver(s.boot().plek, s.vaartuig().plek));
	p.knop(&Invoer::slepen);
	kijk(s.meters().sleep_wie.empty(), "nog een keer: de laatste gaat los, " + s.meters().bericht);
	p.knop(&Invoer::in_uit);
	p.tijd(1.0);
	kijk(s.te_voet() && s.meters().op_dek, "je loopt op het dek van de Avontuur");
	p.knop(&Invoer::slepen);
	kijk(s.meters().sleep_wie == "je eigen boot", "de sleep begint ook vanaf het dek: " + s.meters().bericht);
	s.zet_start(0.0, 0.0, 90.0);
	p.tijd(0.2);
	kijk(s.meters().sleper.empty() && s.meters().sleep_wie.empty(), "opnieuw beginnen maakt alles los");
}

/// Een boot van de steiger mee de plas op en daar laten liggen.
void steiger(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.vul_haven(true);
	s.zet_start_steiger();
	p.stap(5);
	int nr = -1;
	for (int i = 0; i < 6; i++) if (s.ligplaats_te_zien(i)) nr = i;
	const Houding b = s.ligplaats_boot(nr).boot;
	const double voor = 8.0, opzij = 4.5;      // dwars voor zijn boeg langs, want recht vooruit liggen de boten van de buren
	s.leg_motorboot(THOR, b.plek.x + b.x.x * voor - b.x.z * opzij, b.plek.z + b.x.z * voor + b.x.x * opzij, std::atan2(b.x.x, -b.x.z) * GRADEN + 90.0);
	p.stap(3);
	kijk(!s.meters().kan_haken && !s.meters().haak_wie.empty(), "een boot op zijn plek dringt zich niet op, maar kan wel: " + s.meters().haak_wie);
	p.knop(&Invoer::slepen);
	kijk(!s.meters().sleep_wie.empty(), s.meters().bericht);
	const std::string wie = s.meters().sleep_wie;
	for (int i = 0; i < VletSpel::ligplaatsen(); i++) if (s.ligplaats_te_zien(i) && wie == "de " + std::string(boten::VLOOT[i % 9].naam)) nr = i;
	const Punt was = s.ligplaats_boot(nr).boot.plek;
	p.sleep(20.0);
	const Punt nu = s.ligplaats_boot(nr).boot.plek;
	kijk(ver(nu, was) > 15.0 && ver(nu, s.vaartuig().plek) < 18.0, wie + " gaat mee (m gevaren, m achter de Thor)", ver(nu, was), ver(nu, s.vaartuig().plek));
	p.knop(&Invoer::slepen);
	p.tijd(60.0);
	const Punt a = s.ligplaats_boot(nr).boot.plek;
	p.tijd(5.0);
	kijk(s.ligplaats_te_zien(nr) && ver(a, was) > 15.0 && ver(a, s.ligplaats_boot(nr).boot.plek) < 0.5, "losgegooid blijft hij daar liggen (m van zijn plek, m verschoven)", ver(a, was), ver(a, s.ligplaats_boot(nr).boot.plek));
	s.zet_start_steiger();
	p.stap(5);
	bool terug = false;
	for (int i = 0; i < VletSpel::ligplaatsen(); i++) terug |= s.ligplaats_te_zien(i) && ver(s.ligplaats_boot(i).boot.plek, was) < 0.5;
	kijk(terug, "opnieuw beginnen legt hem terug");
}

/// Een vlet die rondvaart: hij strijkt de zeilen als je hem wilt slepen, stuurt achter je aan en zeilt daarna verder.
void rondvaarder(const std::string& map) {
	Proef p(map);
	VletSpel& s = p.s;
	s.laat_rondvaren(true);
	s.zet_start(0.0, 0.0, 90.0);
	p.tijd(5.0);
	const auto zet_ervoor = [&](double af) {
		const Houding a = s.anderen()[0].boot;
		s.leg_motorboot(BALDUR, a.plek.x + a.x.x * af, a.plek.z + a.x.z * af, std::atan2(a.x.x, -a.x.z) * GRADEN);
		p.stap(2);
	};
	zet_ervoor(18.0);
	p.knop(&Invoer::vastmaken);
	const std::string zeg = s.meters().bericht;
	p.tijd(12.0);
	kijk(zeg.find("strijkt") != std::string::npos && s.anderen()[0].hijs[0] < 0.01, zeg, s.anderen()[0].hijs[0]);
	zet_ervoor(9.0);
	p.knop(&Invoer::vastmaken);
	kijk(!s.meters().sleep_wie.empty(), s.meters().bericht);
	const Punt was = s.anderen()[0].boot.plek;
	p.in.gas = 0.5;
	p.tijd(2.0);
	p.in.gas = 0.0;
	p.tijd(25.0);
	const Houding a = s.anderen()[0].boot;
	kijk(ver(a.plek, was) > 15.0 && ver(a.plek, s.vaartuig().plek) < 14.0 && s.anderen()[0].hijs[0] < 0.01, "hij komt mee (m gevaren, m achter de Baldur)", ver(a.plek, was), ver(a.plek, s.vaartuig().plek));
	p.knop(&Invoer::vastmaken);
	p.tijd(25.0);
	const Punt los = s.anderen()[0].boot.plek;
	p.tijd(10.0);
	kijk(s.anderen()[0].hijs[0] > 0.99 && ver(los, s.anderen()[0].boot.plek) > 6.0, "los: hij hijst de zeilen en zeilt verder (m in 10 s)", ver(los, s.anderen()[0].boot.plek));
}

/// De computer sleept jou; jij stuurt achter hem aan.
void hulp(const std::string& map, int gebied, double x, double z, double koers, bool haven) {
	Proef p(map, gebied);
	VletSpel& s = p.s;
	if (haven) {
		p.t.nul[0] = -566.6, p.t.nul[1] = -68.4;
		s.vul_haven(true);
		s.zet_start_steiger();
		p.stap(5);
		p.knop(&Invoer::in_uit);
		p.tijd(1.0);
	} else {
		s.zet_start(x, z, koers);
		p.tijd(1.0);
	}
	const Punt was = s.boot().plek;
	p.knop(&Invoer::slepen);
	const std::string zeg = s.meters().bericht;
	kijk(s.meters().hulp_er, zeg);
	double t = 0.0;
	for (; t < 80.0 && s.meters().sleper.empty(); t += 0.1) p.stap(6);
	kijk(!s.meters().sleper.empty(), "de " + s.meters().sleper + " heeft de lijn (s)", t);
	double weg = 0.0, scheef = 0.0, klap = 0.0, hardst = 0.0;
	Punt vorig = s.boot().plek;
	int heel = 0;
	for (int i = 0; i < 60 * 150; i++) {
		int nr = 0;
		for (size_t k = 0; k < s.motorboten().size(); k++) if (s.motorboten()[k].bemand) nr = static_cast<int>(k);
		const Punt naar = s.motorboten()[static_cast<size_t>(nr)].boot.plek;
		const Houding b = s.boot();
		const double af = std::remainder(std::atan2(naar.z - b.plek.z, naar.x - b.plek.x) - std::atan2(b.x.z, b.x.x), 6.283185307179586);
		p.in.roer = std::fabs(af) < 0.05 ? 0.0 : af > 0.0 ? 1.0 : -1.0;
		p.stap();
		weg += ver(s.boot().plek, vorig);
		vorig = s.boot().plek;
		klap = std::fmax(klap, s.meters().klap_ms);
		if (i > 1200) scheef = std::fmax(scheef, std::fabs(af)), hardst = std::fmax(hardst, s.meters().vaart_ms);
		heel += s.meters().sleper.empty() ? 0 : 1;
	}
	p.in.roer = 0.0;
	kijk(weg > 200.0 && heel == 60 * 150, "hij sleept je tweeenhalve minuut (m, m van het begin)", weg, ver(s.boot().plek, was));
	kijk(scheef < 1.2 && hardst < 3.5 && klap < 1.0, "rustig: scheef achter hem (rad), hardste klap (m/s)", scheef, klap);
	p.knop(&Invoer::slepen);
	kijk(s.meters().sleper.empty() && !s.meters().hulp_er, "bedankt: " + s.meters().bericht);
	p.tijd(95.0);
	int bemand = 0;
	for (const MotorBeeld& m : s.motorboten()) bemand += m.bemand ? 1 : 0;
	kijk(bemand == 0, "daarna is hij weer weg");
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 1;
	const std::string map = argv[1], deel = argc > 2 ? argv[2] : "";
	if (deel.empty() || deel.rfind("gewicht", 0) == 0) for (int k = 0; k < 4; k++) if (deel.size() < 8 || deel[7] == '0' + k) gewichten(map, k);
	if (deel.empty() || deel.rfind("kanten", 0) == 0) for (int k = 0; k < 3; k++) if (deel.size() < 7 || deel[6] == '0' + k) kanten(map, k);
	if (deel.empty() || deel == "trein") trein(map);
	if (deel.empty() || deel == "steiger") steiger(map);
	if (deel.empty() || deel == "rondvaarder") rondvaarder(map);
	if (deel.empty() || deel == "hulp") hulp(map, 0, 0.0, 0.0, 90.0, false);
	if (deel.empty() || deel == "haven") hulp(map, 0, 0.0, 0.0, 0.0, true);
	if (deel.empty() || deel == "harderhaven") hulp(map, 1, 60.0, -120.0, 200.0, false);
	std::printf("%s\n", mis == 0 ? "ALLES GOED" : "MIS");
	return mis == 0 ? 0 : 1;
}
