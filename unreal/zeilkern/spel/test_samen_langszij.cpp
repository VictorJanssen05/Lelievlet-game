// Samen zeilen: de Baldur van Anna langszij een schip dat leeg is, dat Bram vaart, of de zeilboot van Casper; iedereen ziet hetzelfde.
//   test_samen_langszij <map van het spel> [leeg|bemand|vlet|over|avontuur] [wifi]
#include "test_samen_velen.h"

using namespace velen;

namespace {
constexpr int BALDUR = 1;
constexpr double GRADEN = 57.29577951308232;
bool slecht = false;

Houding motor(int bij, int boot) { return s(bij).motorboten()[static_cast<size_t>(boot)].boot; }
int touwen(int bij) {
	int n = 0;
	for (const Houding& h : s(bij).motorboten()[BALDUR].touwen) n += h.zichtbaar ? 1 : 0;
	return n;
}
void tik(int wie, bool Invoer::*wat, double na = 1.0) {
	in(wie).*wat = true;
	w.loop(na);
}
void geef(int wie, double gas, double tijd) {
	in(wie).gas = gas;
	w.loop(tijd);
	in(wie).gas = 0.0;
}
const net::Vaartuig& server(int boot) { return w.huis.spellen[0]->motorboten()[static_cast<size_t>(boot)]; }

/// Anna legt de Baldur naast dit schip, opzij m naar stuurboord.
void ernaast(const Houding& h, double opzij) {
	s(ANNA).leg_motorboot(BALDUR, h.plek.x - h.x.z * opzij, h.plek.z + h.x.x * opzij, std::atan2(h.x.x, -h.x.z) * GRADEN);
	w.loop(0.3);
	geef(ANNA, 0.3, 0.25);
	geef(ANNA, -0.3, 0.25);
	w.loop(slecht ? 0.8 : 0.3);
}
/// Hoe hard de Baldur en het schip schudden: het grootste verschil in vaart tussen twee beelden (m/s2), en hoe ver ze uit elkaar raken (m).
template <class F> void vaar(double tijd, F&& schip, const std::string& wat, double meer = 3.4) {
	Punt p[2] = {motor(ANNA, BALDUR).plek, motor(ANNA, BALDUR).plek};
	double snok = 0.0, af = 0.0, mis = 0.0;
	int n = 0;
	w.tot(tijd, [&] {
		const Punt q = motor(ANNA, BALDUR).plek;
		if (n++ > 240) snok = std::fmax(snok, std::hypot(q.x - 2.0 * p[0].x + p[1].x, q.z - 2.0 * p[0].z + p[1].z) * 3600.0);
		p[1] = p[0], p[0] = q;
		for (int i = 0; i < 3; i++) af = std::fmax(af, ver(schip(i).plek, motor(i, BALDUR).plek));
		mis = std::fmax(mis, ver(schip(BRAM).plek, schip(CASPER).plek));
		return false;
	});
	w.kijk(snok < 15.0, wat + ": zonder schokken, hooguit " + getal(snok) + " m/s2");
	w.kijk(af < meer + (slecht ? 1.2 : 0.7), wat + ": bij iedereen liggen ze naast elkaar, hooguit " + getal(af) + " m van midden tot midden");
	w.kijk(mis < (slecht ? 1.8 : 1.0), wat + ": het schip ligt bij iedereen op dezelfde plek, hooguit " + getal(mis) + " m mis");
}

void leeg() {
	s(BRAM).leg_motorboot(THOR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	s(BRAM).neem_motorboot(0);
	w.loop(1.0);
	ernaast(motor(ANNA, THOR), 2.6);
	w.kijk(s(ANNA).meters().kan_langs == "de Thor", "Anna kan langszij " + s(ANNA).meters().kan_langs);
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(server(BALDUR).langs == THOR && server(THOR).rekent == server(BALDUR).rekent, "de server weet het, en Anna rekent ze allebei uit");
	w.kijk(touwen(BRAM) >= 9 && touwen(CASPER) >= 9, "de anderen zien de lijnen, " + std::to_string(touwen(CASPER)) + " stukjes");
	const Punt was = motor(CASPER, THOR).plek;
	in(ANNA).gas = 1.0;
	vaar(15.0, [](int i) { return motor(i, THOR); }, "lege Thor");
	in(ANNA).gas = 0.0;
	w.kijk(ver(was, motor(CASPER, THOR).plek) > 10.0, "Casper ziet de Thor meegaan, " + getal(ver(was, motor(CASPER, THOR).plek)) + " m");
	s(BRAM).neem_motorboot(THOR);
	w.loop(1.5);
	w.kijk(server(THOR).rekent != server(BALDUR).rekent && s(BRAM).meters().langszij == "de Baldur" && s(ANNA).meters().langszij == "de Thor", "Bram pakt het stuur van de Thor en ligt vast aan " + s(BRAM).meters().langszij);
	vaar(8.0, [](int i) { return motor(i, THOR); }, "daarna met Bram erin");
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(server(BALDUR).langs < 0 && s(BRAM).meters().langszij.empty() && touwen(CASPER) < 9, "Anna gooit los, ook bij de anderen: " + s(ANNA).meters().bericht);
}

void bemand() {
	s(BRAM).leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	if (s(BRAM).meters().motor_vast) tik(BRAM, &Invoer::vastmaken);
	ernaast(motor(ANNA, AVONTUUR), 3.2);
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(server(BALDUR).langs == AVONTUUR && s(BRAM).meters().langszij == "de Baldur", "Bram vaart de Avontuur, langszij " + s(BRAM).meters().langszij);
	const Punt was = motor(CASPER, AVONTUUR).plek;
	in(ANNA).gas = 1.0;
	vaar(30.0, [](int i) { return motor(i, AVONTUUR); }, "Anna duwt de Avontuur van Bram", 4.4);
	const double weg = ver(was, motor(CASPER, AVONTUUR).plek);
	w.kijk(weg > 6.0 && s(ANNA).meters().vaart_ms < 1.4, "ze voelt het echte gewicht: " + getal(weg) + " m in een halve minuut, " + getal(s(ANNA).meters().vaart_ms) + " m/s");
	geef(ANNA, -1.0, 1.0);
	geef(ANNA, 1.0, 0.1);
	in(BRAM).gas = 1.0;
	vaar(20.0, [](int i) { return motor(i, AVONTUUR); }, "Bram neemt de Baldur mee", 4.4);
	in(BRAM).gas = 0.0;
	w.kijk(!s(ANNA).meters().langszij.empty() && s(BRAM).meters().vaart_ms > 1.0, "en vaart " + getal(s(BRAM).meters().vaart_ms) + " m/s");
	in(BRAM).sleep = 3;      // op de Avontuur zit het losgooien in het keuzewiel
	w.loop(1.0);
	w.kijk(server(BALDUR).langs < 0 && s(ANNA).meters().langszij.empty(), "Bram gooit zelf los: " + s(BRAM).meters().bericht);
}

Houding zeilboot(int bij, const char* van) {
	if (const AndereBoot* a = w.boot(bij, van)) return a->boot;
	return s(CASPER).boot();
}

/// Casper heeft zijn zeilen neer. klaar: Anna ligt naast hem.
void casper_klaar() {
	s(CASPER).zet_start(0.0, 60.0, 90.0);
	tik(CASPER, &Invoer::hijs_groot, 0.1);
	w.loop(0.5);
	ernaast(zeilboot(ANNA, "Casper"), 2.0);
	tik(ANNA, &Invoer::vastmaken, 0.5);
	w.kijk(s(CASPER).meters().langszij.empty(), "wie onder zeil is laten we met rust: " + s(ANNA).meters().bericht);
	tik(CASPER, &Invoer::hijs_fok, 0.1);
	w.loop(25.0);
	ernaast(zeilboot(ANNA, "Casper"), 2.0);
	tik(ANNA, &Invoer::vastmaken, 1.5);
	w.kijk(s(CASPER).meters().langszij == "de Baldur" && !s(ANNA).meters().langszij.empty(), "Anna ligt langszij " + s(ANNA).meters().langszij + ", Casper langszij " + s(CASPER).meters().langszij);
	w.kijk(touwen(BRAM) >= 9 && touwen(CASPER) >= 9, "iedereen ziet de lijnen");
}

void vlet() {
	casper_klaar();
	const Punt was = s(CASPER).boot().plek;
	in(ANNA).gas = 1.0;
	vaar(15.0, [](int i) { return zeilboot(i, "Casper"); }, "vlet van Casper");
	w.kijk(ver(was, s(CASPER).boot().plek) > 12.0, "Anna neemt hem mee, " + getal(ver(was, s(CASPER).boot().plek)) + " m, " + getal(s(ANNA).meters().vaart_ms) + " m/s");
	in(ANNA).roer = -1.0;
	vaar(10.0, [](int i) { return zeilboot(i, "Casper"); }, "in de bocht");
	in(ANNA).roer = in(ANNA).gas = 0.0;
	tik(CASPER, &Invoer::vastmaken);
	w.kijk(s(CASPER).meters().langszij.empty() && s(ANNA).meters().langszij.empty() && touwen(BRAM) < 9, "Casper gooit zelf los: " + s(CASPER).meters().bericht);
}

/// Anna stapt van boord of is weg: de Baldur blijft aan Casper hangen, en die rekent hem uit.
void over() {
	casper_klaar();
	s(ANNA).neem_motorboot(0);
	w.loop(1.0);
	w.kijk(server(BALDUR).schipper == 0 && server(BALDUR).rekent != 0 && !s(CASPER).meters().langszij.empty(), "Anna stapt over, Casper houdt de lege Baldur langszij (schipper " + std::to_string(server(BALDUR).schipper) + ", rekent " + std::to_string(server(BALDUR).rekent) + ")");
	tik(CASPER, &Invoer::hijs_groot, 0.1);
	tik(CASPER, &Invoer::hijs_fok, 0.1);
	double af = 0.0;
	w.tot(15.0, [&] { return af = std::fmax(af, ver(s(CASPER).boot().plek, motor(CASPER, BALDUR).plek)), false; });
	w.kijk(af < 3.5, "Casper zeilt met de Baldur ernaast, hooguit " + getal(af) + " m van midden tot midden");
	tik(CASPER, &Invoer::vastmaken);
	w.kijk(s(CASPER).meters().langszij.empty() && touwen(BRAM) < 9, "en gooit hem los");
}

/// Bram vaart de Avontuur. Anna legt met de Baldur aan de ene kant aan en Casper met zijn vlet aan de andere, tegelijk.
void avontuur() {
	s(CASPER).zet_start(0.0, 60.0, 90.0);
	tik(CASPER, &Invoer::hijs_groot, 0.1);
	tik(CASPER, &Invoer::hijs_fok, 0.1);
	w.loop(25.0);
	const Houding c = s(CASPER).boot();
	s(BRAM).leg_motorboot(AVONTUUR, c.plek.x + c.x.x * 2.0 + c.x.z * 3.6, c.plek.z + c.x.z * 2.0 - c.x.x * 3.6, std::atan2(c.x.x, -c.x.z) * GRADEN);
	w.loop(1.0);
	if (s(BRAM).meters().motor_vast) tik(BRAM, &Invoer::vastmaken);
	tik(CASPER, &Invoer::vastmaken, 1.0);
	w.kijk(s(CASPER).meters().langszij == "de Avontuur", "Casper legt zijn vlet aan: " + s(CASPER).meters().bericht);
	ernaast(motor(ANNA, AVONTUUR), -3.4);
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(s(ANNA).meters().langszij == "de Avontuur" && !s(CASPER).meters().langszij.empty() && !s(BRAM).meters().langszij.empty(), "Anna erbij met de Baldur, en Casper blijft liggen: " + s(ANNA).meters().bericht);
	w.kijk(server(BALDUR).langs == AVONTUUR, "de server weet het");
	const auto zien = [](int bij) {
		int n = 0;
		for (const Houding& h : s(bij).motorboten()[AVONTUUR].touwen) n += h.zichtbaar ? 1 : 0;
		return n;
	};
	w.kijk(touwen(CASPER) >= 9 && zien(ANNA) >= 6 && zien(CASPER) >= 6, "iedereen ziet alle lijnen, " + std::to_string(touwen(CASPER)) + " en " + std::to_string(zien(ANNA)) + " stukjes");
	const Punt was = motor(CASPER, AVONTUUR).plek;
	in(BRAM).gas = 1.0;
	double vlet = 0.0;
	w.tot(2.0, [] { return false; });
	vaar(25.0, [](int i) { return motor(i, AVONTUUR); }, "Bram neemt ze allebei mee", 4.6);
	for (int i = 0; i < 3; i++) vlet = std::fmax(vlet, ver(zeilboot(i, "Casper").plek, motor(i, AVONTUUR).plek));
	in(BRAM).gas = 0.0;
	w.kijk(vlet < 5.8 && ver(was, motor(CASPER, AVONTUUR).plek) > 25.0, "ook de vlet ligt bij iedereen nog naast haar, " + getal(vlet) + " m van midden tot midden, na " + getal(ver(was, motor(CASPER, AVONTUUR).plek)) + " m");
	tik(BRAM, &Invoer::vastmaken);
	w.kijk(!s(ANNA).meters().langszij.empty() && !s(CASPER).meters().langszij.empty(), "de knop van de Avontuur gooit niemand los");
	tik(ANNA, &Invoer::vastmaken);
	w.kijk(s(ANNA).meters().langszij.empty() && !s(CASPER).meters().langszij.empty() && touwen(BRAM) < 9, "Anna gooit los, Casper ligt nog vast");
	s(BRAM).neem_motorboot(0);
	w.loop(1.5);
	w.kijk(s(CASPER).meters().langszij == "de Avontuur" && server(AVONTUUR).schipper == 0, "Bram stapt over, Casper blijft aan de Avontuur liggen");
	tik(CASPER, &Invoer::vastmaken);
	w.kijk(s(CASPER).meters().langszij.empty() && zien(ANNA) < 6, "en gooit zelf los");
}
}

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	const std::string deel = argc > 2 ? argv[2] : "leeg";
	slecht = argc > 3;
	w.kijk(w.open(48980 + (deel == "bemand" ? 1 : deel == "vlet" ? 2 : deel == "over" ? 3 : deel == "avontuur" ? 80 : 0) + (slecht ? 4 : 0), false), "de server is open");
	for (int i = 0; i < 3; i++) w.erbij(NAMEN[i]);
	for (int i = 0; i < 3; i++) {
		if (slecht) w.doe_mee(w.p[static_cast<size_t>(i)], 49050 + i + (deel == "bemand" ? 3 : deel == "vlet" ? 6 : deel == "avontuur" ? 80 : 0), 0.05, 0.045);
		else w.doe_mee(w.p[static_cast<size_t>(i)]);
	}
	w.kijk(w.tot(12.0, [] { for (int i = 0; i < 3; i++) if (!s(i).samen() || s(i).anderen().size() < 2) return false; return true; }), "drie spelers doen mee" + std::string(slecht ? " over slechte wifi" : ""));
	w.loop(1.0);
	if (deel == "leeg") leeg();
	if (deel == "bemand") bemand();
	if (deel == "vlet") vlet();
	if (deel == "over") over();
	if (deel == "avontuur") avontuur();
	w.p.clear();
	std::printf("samen met velen: %d fout\n", w.mis);
	return w.mis != 0;
}
