// Samen zeilen: de Avontuur en andere boten slepen, leeg of met iemand erin, en iedereen ziet hetzelfde.
//   test_samen_sleep <map van het spel> [leeg|bemand|zelf|zeil|vlet|steiger|over] [wifi]
#include "test_samen_velen.h"

using namespace velen;

namespace {
constexpr double GRADEN = 57.29577951308232;
bool slecht = false;

Punt plek(int bij, int boot) { return s(bij).motorboten()[static_cast<size_t>(boot)].boot.plek; }
Houding plek_van(int boot) { return s(ANNA).motorboten()[static_cast<size_t>(boot)].boot; }
int touwen(int bij, int boot) {
	int n = 0;
	for (const Houding& h : s(bij).motorboten()[static_cast<size_t>(boot)].touwen) n += h.zichtbaar ? 1 : 0;
	return n;
}
void tik(int wie, bool Invoer::*wat, double na = 1.0) {
	in(wie).*wat = true;
	w.loop(na);
}
/// Hoe ver twee spelers dezelfde boot van elkaar zien liggen, hooguit in deze tijd. Wat vaart ziet de ander een tel later.
double mis(double tijd, int boot, int p, int q) {
	double uit = 0.0;
	w.tot(tijd, [&] { return uit = std::fmax(uit, ver(plek(p, boot), plek(q, boot))), false; });
	return uit;
}

/// Leg de Avontuur stil in open water, met niemand aan het stuur en Bram op het dek.
void schip_klaar() {
	s(BRAM).neem_motorboot(AVONTUUR);
	w.loop(0.5);
	tik(BRAM, &Invoer::in_uit, 0.7);
	s(CASPER).leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	s(CASPER).neem_motorboot(0);
	w.loop(1.0);
}
/// Leg motorboot nr van deze speler vlak voor het einde van de Avontuur, met de achterkant ernaartoe.
void ervoor(int wie, int nr, bool achter) {
	const Houding h = s(wie).motorboten()[AVONTUUR].boot;
	const double x = achter ? -19.6 : 18.5;
	s(wie).leg_motorboot(nr, h.plek.x + h.x.x * x, h.plek.z + h.x.z * x, std::atan2(h.x.x, -h.x.z) * GRADEN + (achter ? 180.0 : 0.0));
	w.loop(0.3);
}

void leeg() {
	schip_klaar();
	w.kijk(s(BRAM).te_voet() && w.huis.spellen[0]->motorboten()[AVONTUUR].rekent == 0, "de Avontuur ligt stil en is van niemand");
	ervoor(ANNA, THOR, true);
	const Punt was = plek(CASPER, AVONTUUR);
	w.kijk(s(ANNA).meters().haak_wie == "de Avontuur, aan de achterkant", "Anna kan hem slepen: " + s(ANNA).meters().haak_wie);
	tik(ANNA, &Invoer::slepen, 0.01);
	w.kijk(s(ANNA).meters().bericht.find("hangt met de achterkant") != std::string::npos, s(ANNA).meters().bericht);
	in(ANNA).gas = 1.0;
	w.loop(25.0);
	const double fout = mis(5.0, AVONTUUR, ANNA, CASPER), weg = ver(plek(CASPER, AVONTUUR), was);
	w.kijk(weg > 20.0 && fout < (slecht ? 1.6 : 0.8), "Casper ziet de Avontuur meegaan, " + getal(weg) + " m, hooguit " + getal(fout) + " m naast waar Anna hem heeft");
	w.kijk(s(BRAM).te_voet() && s(BRAM).meters().op_dek, "Bram vaart mee aan dek");
	w.kijk(touwen(CASPER, THOR) >= 10 && touwen(BRAM, THOR) >= 10, "allebei zien ze de lijn");
	in(ANNA).gas = 0.0;
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(s(ANNA).meters().sleep_wie.empty() && w.huis.spellen[0]->motorboten()[AVONTUUR].achter < 0 && touwen(CASPER, THOR) < 10, "losgegooid, ook bij de anderen");
	const Punt los = plek(CASPER, AVONTUUR);
	w.loop(20.0);
	const double naast = std::fmax(mis(5.0, AVONTUUR, ANNA, CASPER), mis(1.0, AVONTUUR, ANNA, BRAM));
	w.kijk(ver(los, plek(CASPER, AVONTUUR)) > 0.5 && naast < 0.5, "hij drijft weg op de wind, " + getal(ver(los, plek(CASPER, AVONTUUR))) + " m, bij iedereen op dezelfde plek: " + getal(naast) + " m mis");
}

void bemand() {
	s(BRAM).leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	ervoor(ANNA, THOR, false);
	const Punt was = plek(BRAM, AVONTUUR);
	tik(ANNA, &Invoer::slepen);
	w.kijk(s(BRAM).meters().gesleept == "Thor", "Bram vaart de Avontuur en hangt aan de lijn van de " + s(BRAM).meters().gesleept);
	in(ANNA).gas = 1.0;
	double snok = 0.0;
	Punt p[2] = {s(ANNA).vaartuig().plek, s(ANNA).vaartuig().plek};
	int n = 0;
	w.tot(30.0, [&] {
		const Punt q = s(ANNA).vaartuig().plek;
		if (n++ > 300) snok = std::fmax(snok, std::hypot(q.x - 2.0 * p[0].x + p[1].x, q.z - 2.0 * p[0].z + p[1].z) * 3600.0);
		p[1] = p[0], p[0] = q;
		return false;
	});
	const double vaart = s(ANNA).meters().vaart_ms;
	w.kijk(ver(plek(BRAM, AVONTUUR), was) > 15.0 && !s(ANNA).meters().sleep_wie.empty(), "Anna sleept hem met Bram erin, " + getal(ver(plek(BRAM, AVONTUUR), was)) + " m");
	w.kijk(vaart > 0.9 && vaart < 2.2, "en voelt het echte gewicht: " + getal(vaart) + " m/s na een halve minuut, alleen varen 1.53");
	w.kijk(snok < 12.0, "zonder schokken, hooguit " + getal(snok) + " m/s2");
	const double af = ver(plek(CASPER, AVONTUUR), plek(CASPER, THOR));
	w.kijk(af < 26.0 && touwen(CASPER, THOR) >= 10, "Casper ziet ze achter elkaar met de lijn, " + getal(af) + " m van midden tot midden");
	tik(BRAM, &Invoer::slepen);
	w.kijk(s(BRAM).meters().gesleept.empty() && s(ANNA).meters().sleep_wie.empty() && touwen(CASPER, THOR) < 10, "Bram gooit zelf los: " + s(BRAM).meters().bericht);
}

/// Anna hangt zich met de RIB achter de Avontuur: eerst vaart Bram hem, daarna is hij leeg en pakt Bram het stuur pas later.
void zelf() {
	const auto erachter = [] {
		const Houding h = plek_van(AVONTUUR);
		s(ANNA).leg_motorboot(0, h.plek.x - h.x.x * 17.5, h.plek.z - h.x.z * 17.5, std::atan2(h.x.x, -h.x.z) * GRADEN);
		w.loop(0.5);
	};
	const auto trekt = [](const char* wat) {
		const Punt was = plek(CASPER, 0);
		in(BRAM).gas = 1.0;
		w.loop(20.0);
		const double weg = ver(plek(CASPER, 0), was), af = ver(plek(ANNA, 0), plek(ANNA, AVONTUUR));
		w.kijk(weg > 12.0 && af < 27.0 && s(ANNA).meters().gesleept == "Avontuur", std::string(wat) + ": Bram sleept Anna, " + getal(weg) + " m, " + getal(af) + " m van midden tot midden");
		w.kijk(touwen(CASPER, AVONTUUR) >= 10 && !s(BRAM).meters().sleep_wie.empty(), "Casper ziet de lijn, en Bram weet dat hij sleept: " + s(BRAM).meters().sleep_wie);
		in(BRAM).gas = 0.0;
	};
	s(BRAM).leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	erachter();
	w.kijk(s(ANNA).meters().hang_wie == "Avontuur", "Anna kan achter de " + s(ANNA).meters().hang_wie);
	tik(ANNA, &Invoer::vastmaken);
	trekt("met Bram erin");
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(s(ANNA).meters().gesleept.empty() && s(BRAM).meters().sleep_wie.empty(), "Anna gooit zelf los: " + s(ANNA).meters().bericht);
	w.loop(5.0);
	tik(BRAM, &Invoer::in_uit, 0.7);
	s(CASPER).leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	s(CASPER).neem_motorboot(BALDUR);
	w.loop(20.0);      // hij drijft eerst uit
	w.kijk(s(BRAM).te_voet() && s(BRAM).meters().op_dek && w.huis.spellen[0]->motorboten()[AVONTUUR].schipper == 0, "de Avontuur drijft uit zonder schipper, Bram staat aan dek");
	erachter();
	tik(ANNA, &Invoer::slepen);
	w.loop(5.0);
	w.kijk(s(ANNA).meters().gesleept == "Avontuur" && w.huis.spellen[0]->motorboten()[AVONTUUR].schipper == 0, "Anna hangt achter een lege Avontuur: " + s(ANNA).meters().gesleept + ", schipper " + std::to_string(w.huis.spellen[0]->motorboten()[AVONTUUR].schipper));
	tik(BRAM, &Invoer::in_uit);
	if (s(BRAM).meters().motor_vast) tik(BRAM, &Invoer::vastmaken);      // een schip zonder stuurman ligt vast
	trekt("daarna pakt Bram het stuur");
}

/// Anna gooit een lijn naar de zeilboot van Casper.
void vlet() {
	s(CASPER).zet_start(0.0, 60.0, 90.0);
	in(CASPER).hijs_groot = in(CASPER).hijs_fok = true;
	w.loop(20.0);
	const Houding h = s(CASPER).boot();
	s(ANNA).leg_motorboot(BALDUR, h.plek.x + h.x.x * 8.5, h.plek.z + h.x.z * 8.5, std::atan2(h.x.x, -h.x.z) * GRADEN);
	w.loop(0.4);
	w.kijk(s(ANNA).meters().haak_wie == "de boot van Casper", "Anna kan " + s(ANNA).meters().haak_wie + " slepen");
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(s(CASPER).meters().sleper == "Baldur" && s(ANNA).meters().sleep_wie == "de boot van Casper", "de lijn zit vast, " + s(ANNA).meters().sleep_wie);
	in(ANNA).gas = 0.6;
	w.loop(20.0);
	w.kijk(ver(s(CASPER).boot().plek, h.plek) > 25.0 && ver(s(CASPER).boot().plek, s(ANNA).vaartuig().plek) < 16.0, "hij gaat mee, " + getal(ver(s(CASPER).boot().plek, h.plek)) + " m");
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(s(CASPER).meters().sleper.empty() && s(ANNA).meters().sleep_wie.empty(), "Anna gooit hem los");
}

/// Anna sleept onder zeil: een lege Baldur, de RIB met Bram erin, en daarna de zeilboot van Casper.
void onder_zeil() {
	const auto wiel = [](int wie, int wat) { in(wie).sleep = wat, w.loop(1.0); };
	const auto achter = [](double x) { const Houding h = s(ANNA).boot(); return Punt{h.plek.x - h.x.x * x, 0.0, h.plek.z - h.x.z * x}; };
	const auto koers = [] { const Houding h = s(ANNA).boot(); return std::atan2(h.x.x, -h.x.z) * GRADEN; };
	const auto vaar = [&](double t, double schoot = 0.4, double hoek = 100.0) {
		const Punt was = s(ANNA).boot().plek;
		w.tot(t, [&] {
			const auto trim = [&](double nu) { return std::fabs(nu - schoot) < 0.03 ? 0.0 : nu < schoot ? 1.0 : -1.0; };
			const double fout = std::remainder(s(ANNA).meters().wind_uit - hoek - koers(), 360.0);
			in(ANNA).roer = std::fabs(fout) < 2.0 ? 0.0 : fout > 0.0 ? 1.0 : -1.0;
			in(ANNA).grootschoot = trim(s(ANNA).meters().grootschoot);
			in(ANNA).fokkenschoot = trim(s(ANNA).meters().fokkenschoot);
			return false;
		});
		in(ANNA).roer = in(ANNA).grootschoot = in(ANNA).fokkenschoot = 0.0;
		return ver(s(ANNA).boot().plek, was);
	};
	s(ANNA).zet_start(0.0, 60.0, s(ANNA).meters().wind_uit - 90.0);
	vaar(25.0, 1.0, 45.0);      // schoten los, tot ze bijna stilligt
	Punt q = achter(8.0);
	s(BRAM).leg_motorboot(BALDUR, q.x, q.z, koers());
	w.loop(0.5);
	s(BRAM).neem_motorboot(0);
	w.loop(1.0);
	wiel(ANNA, 1);
	w.kijk(s(ANNA).meters().sleep_wie == "de Baldur", "Anna sleept onder zeil een lege Baldur: " + s(ANNA).meters().bericht);
	const double weg = vaar(20.0);
	w.kijk(weg > 3.0 && ver(plek(CASPER, BALDUR), s(ANNA).boot().plek) < 13.0 && ver(plek(CASPER, BALDUR), plek(ANNA, BALDUR)) < 1.0, "Casper ziet hem meegaan, " + getal(weg) + " m, " + getal(ver(plek(CASPER, BALDUR), plek(ANNA, BALDUR))) + " m naast waar Anna hem heeft");
	w.kijk(touwen(CASPER, BALDUR) >= 10, "en de lijn");
	wiel(ANNA, 2);
	w.kijk(s(ANNA).meters().sleep_wie.empty() && touwen(CASPER, BALDUR) < 10, "losgegooid");
	s(CASPER).leg_motorboot(BALDUR, -100.0, 0.0, 0.0);
	w.loop(0.5);
	vaar(15.0, 1.0, 45.0);
	q = achter(7.5);
	s(BRAM).leg_motorboot(0, q.x, q.z, koers());
	w.loop(0.7);
	tik(BRAM, &Invoer::slepen);
	w.kijk(s(BRAM).meters().hang_wie.empty() && s(BRAM).meters().gesleept.empty(), "Anna is aan het zeilen: Bram kan zich niet zomaar aan haar vastmaken");
	wiel(ANNA, 1);
	w.kijk(s(BRAM).meters().gesleept == "boot van Anna" && s(ANNA).meters().sleep_wie == "de RIB", "en hangt eraan, bij Anna: " + s(ANNA).meters().sleep_wie);
	const Punt was = plek(CASPER, 0);
	vaar(25.0);
	w.kijk(ver(plek(CASPER, 0), was) > 3.0 && ver(plek(BRAM, 0), s(ANNA).boot().plek) < 13.0 && touwen(CASPER, 0) >= 10, "Bram gaat mee, " + getal(ver(plek(CASPER, 0), was)) + " m");
	tik(BRAM, &Invoer::slepen);
	w.kijk(s(BRAM).meters().gesleept.empty() && s(ANNA).meters().sleep_wie.empty(), "Bram gooit los");
	s(BRAM).leg_motorboot(0, -120.0, 20.0, 0.0);      // uit de buurt, anders hangt Casper straks achter hem
	vaar(15.0, 1.0, 45.0);
	s(CASPER).neem_motorboot(BALDUR);      // terug naar zijn ligplaats: uitgedreven ligt hij soms zo dichtbij dat Anna hem eerst aanhaakt
	w.loop(0.5);
	q = achter(8.5);
	s(CASPER).stap_over(-1);
	s(CASPER).zet_start(q.x, q.z, koers());
	in(CASPER).hijs_groot = in(CASPER).hijs_fok = true;
	w.loop(0.5);
	for (int i = 0; i < 4 && s(CASPER).meters().sleper.empty(); i++) wiel(ANNA, 1);
	w.kijk(s(CASPER).meters().sleper == "boot van Anna" && s(ANNA).meters().sleep_wie == "de boot van Casper", "Casper hangt achter de " + s(CASPER).meters().sleper + ", " + s(ANNA).meters().bericht);
	vaar(15.0);
	w.kijk(ver(s(CASPER).boot().plek, s(ANNA).boot().plek) < 14.0 && !s(CASPER).meters().sleper.empty(), "de lijn houdt, " + getal(ver(s(CASPER).boot().plek, s(ANNA).boot().plek)) + " m");
	w.kijk(s(BRAM).anderen().size() == 2, "Bram ziet ze allebei");
	bool lijn = false;
	for (const AndereBoot& a : s(BRAM).anderen()) lijn |= a.sleeplijn.size() >= 10;
	w.kijk(lijn, "met de lijn ertussen");
	s(ANNA).sluit_samen();
	w.loop(3.0);
	w.kijk(s(CASPER).meters().sleper.empty(), "Anna gaat weg: Casper is los");
}

/// Een lege vlet van de steiger; en wie later meedoet ziet hem ook daar.
void steiger() {
	const auto lig = [](int bij, int nr) { return s(bij).ligplaats_boot(nr).boot.plek; };
	int nr = -1;
	double af = 0.0;
	for (int i = 0; i < 6; i++) if (s(ANNA).ligplaats_te_zien(i) && ver(lig(ANNA, i), s(ANNA).boot().plek) > af) nr = i, af = ver(lig(ANNA, i), s(ANNA).boot().plek);
	const Houding h = s(ANNA).ligplaats_boot(nr).boot;
	s(ANNA).leg_motorboot(THOR, h.plek.x + h.x.x * 8.0 - h.x.z * 4.5, h.plek.z + h.x.z * 8.0 + h.x.x * 4.5, std::atan2(h.x.x, -h.x.z) * GRADEN + 90.0);
	w.loop(0.2);
	tik(ANNA, &Invoer::slepen, 0.3);
	const std::string wie = s(ANNA).meters().sleep_wie;
	for (int i = 0; i < 9; i++) if (wie == "de " + std::string(boten::VLOOT[i].naam)) nr = i;
	const Punt was = lig(BRAM, nr);
	w.kijk(!wie.empty(), "Anna sleept " + wie);
	in(ANNA).gas = 1.0;
	w.loop(18.0);
	w.kijk(ver(lig(BRAM, nr), was) > 15.0 && ver(lig(BRAM, nr), lig(ANNA, nr)) < (slecht ? 2.5 : 1.2), "Bram ziet hem meegaan, " + getal(ver(lig(BRAM, nr), was)) + " m, " + getal(ver(lig(BRAM, nr), lig(ANNA, nr))) + " m naast waar Anna hem heeft");
	in(ANNA).gas = 0.0;
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(w.tot(90.0, [&] { return w.huis.spellen[0]->motorboten()[static_cast<size_t>(net::MOTORBOTEN + nr)].rekent == 0; }), "los, en hij komt tot stilstand");
	w.doe_mee(w.p[DAAN]);
	w.loop(4.0);
	const double naast = std::fmax(ver(lig(ANNA, nr), lig(BRAM, nr)), ver(lig(ANNA, nr), lig(DAAN, nr)));
	w.kijk(s(DAAN).samen() && s(DAAN).ligplaats_te_zien(nr) && ver(lig(DAAN, nr), was) > 15.0 && naast < 0.3, "Daan doet later mee en ziet hem op dezelfde plek, " + getal(naast) + " m mis");
}

/// Bram loopt op de Avontuur aan de lijn van Anna, pakt het stuur, en Anna valt weg.
void over() {
	schip_klaar();
	ervoor(ANNA, THOR, false);
	tik(ANNA, &Invoer::slepen);
	in(ANNA).gas = 1.0;
	w.loop(15.0);
	const auto wie = [] { return w.huis.spellen[0]->motorboten()[AVONTUUR]; };
	const int anna = wie().rekent;
	const Punt toen = plek(CASPER, AVONTUUR);
	tik(BRAM, &Invoer::in_uit);
	w.kijk(anna != 0 && wie().rekent != anna && wie().schipper != 0 && s(BRAM).meters().gesleept == "Thor", "Bram pakt het stuur terwijl ze varen, de lijn blijft vast");
	w.kijk(ver(plek(CASPER, AVONTUUR), toen) < 4.0, "het schip verspringt niet, " + getal(ver(plek(CASPER, AVONTUUR), toen)) + " m in een seconde");
	w.loop(10.0);
	const Punt later = plek(CASPER, AVONTUUR);
	tik(BRAM, &Invoer::in_uit, 10.0);
	w.kijk(ver(plek(CASPER, AVONTUUR), later) > 3.0 && !s(ANNA).meters().sleep_wie.empty(), "hij laat het stuur los en Anna sleept gewoon door, " + getal(ver(plek(CASPER, AVONTUUR), later)) + " m");
	s(ANNA).sluit_samen();
	w.loop(3.0);
	const Punt rust = plek(CASPER, AVONTUUR);
	w.loop(3.0);
	w.kijk(w.huis.spellen[0]->spelers.size() == 2 && ver(rust, plek(CASPER, AVONTUUR)) < 5.0 && ver(plek(BRAM, AVONTUUR), plek(CASPER, AVONTUUR)) < 0.5, "Anna gaat weg: de Avontuur drijft uit, bij de anderen op dezelfde plek");
}
}

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	const std::string deel = argc > 2 ? argv[2] : "leeg";
	slecht = argc > 3;
	w.kijk(w.open(48970, false), "de server is open");
	for (int i = 0; i < 4; i++) w.erbij(NAMEN[i]);
	if (deel == "steiger") for (int i = 0; i < 4; i++) s(i).vul_haven(true);
	for (int i = 0; i < 3; i++) {
		if (slecht) w.doe_mee(w.p[static_cast<size_t>(i)], 49031 + i, 0.05, 0.045);
		else w.doe_mee(w.p[static_cast<size_t>(i)]);
	}
	w.kijk(w.tot(12.0, [] { for (int i = 0; i < 3; i++) if (!s(i).samen() || s(i).anderen().size() < 2) return false; return true; }), "drie spelers doen mee" + std::string(slecht ? " over slechte wifi" : ""));
	w.loop(1.0);
	if (deel == "leeg") leeg();
	if (deel == "bemand") bemand();
	if (deel == "zelf") zelf();
	if (deel == "zeil") onder_zeil();
	if (deel == "vlet") vlet();
	if (deel == "steiger") steiger();
	if (deel == "over") over();
	w.p.clear();
	std::printf("samen met velen: %d fout\n", w.mis);
	return w.mis != 0;
}
