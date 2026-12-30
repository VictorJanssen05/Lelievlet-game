// Samen zeilen: tegen een boot varen waar niemand in zit. Hij moet opzij gaan, bij iedereen op dezelfde plek, en daarna van niemand meer zijn.
//   test_samen_stoot <map van het spel> [wifi]
#include "test_samen_velen.h"

using namespace velen;

namespace {
constexpr int BALDUR = 1;
constexpr double GRADEN = 57.29577951308232;
bool slecht = false;

Punt plek(int bij, int boot) { return s(bij).motorboten()[static_cast<size_t>(boot)].boot.plek; }
Punt lig(int bij, int nr) { return s(bij).ligplaats_boot(nr).boot.plek; }
const net::Vaartuig& server(int slot) { return w.huis.spellen[0]->motorboten()[static_cast<size_t>(slot)]; }
double koers(const Houding& h) { return std::atan2(h.x.x, -h.x.z) * GRADEN; }

/// Anna zet deze boot op open water en stapt er weer uit: ze gaat verder in een andere.
void laat_achter(int boot, double x, double z) {
	s(ANNA).leg_motorboot(boot, x, z, 90.0);
	w.loop(1.0);
	s(ANNA).neem_motorboot(BALDUR);
	w.tot(60.0, [&] { return server(boot).rekent == 0; });
	w.loop(2.0);
}

/// Anna vaart met de Baldur haaks tegen het midden van iets dat op deze plek ligt.
template <class F> void ram(const char* wat, F&& waar, int slot, double aanloop, double meer) {
	const Punt was = waar(CASPER);
	s(ANNA).leg_motorboot(BALDUR, was.x, was.z + aanloop, 0.0);
	w.loop(0.5);
	w.kijk(server(slot).rekent == 0 && ver(waar(CASPER), was) < 0.05, std::string(wat) + " ligt stil en is van niemand");
	in(ANNA).gas = 1.0;
	double naast = 0.0;
	w.tot(15.0, [&] { return naast = std::fmax(naast, ver(waar(CASPER), waar(ANNA))), false; });
	const double weg = ver(waar(CASPER), was);
	w.kijk(weg > meer && naast < (slecht ? 2.0 : 1.0), std::string(wat) + " gaat opzij, Casper ziet " + getal(weg) + " m, hooguit " + getal(naast) + " m naast waar Anna hem heeft");
	w.kijk(server(slot).rekent != 0 && server(slot).schipper == 0, "Anna rekent hem uit, zonder dat ze erin vaart");
	in(ANNA).gas = 0.0;
	const Punt h = waar(ANNA);
	s(ANNA).leg_motorboot(BALDUR, h.x, h.z + 40.0, 0.0);
	w.kijk(w.tot(400.0, [&] { return server(slot).rekent == 0; }), "daarna ligt hij stil en is hij weer van niemand");
	w.loop(2.0);
	const double mis = std::fmax(ver(waar(ANNA), waar(CASPER)), ver(waar(ANNA), waar(BRAM)));
	w.kijk(mis < 0.3 && ver(waar(CASPER), was) > meer, "bij iedereen op dezelfde plek, " + getal(mis) + " m mis");
}

/// Uitstappen terwijl je vaart, en meteen in een andere boot: de eerste drijft uit in plaats van stil te vallen.
void uitdrijven() {
	s(ANNA).leg_motorboot(THOR, 0.0, 60.0, 90.0);
	in(ANNA).gas = 1.0;
	w.loop(10.0);
	w.tot(5.0, [] { return in(ANNA).gas = s(ANNA).meters().gas > 0.02 ? -1.0 : 0.0, s(ANNA).meters().gas <= 0.02; });      // de hendel in neutraal, anders vaart hij door
	in(ANNA).gas = 0.0;
	s(ANNA).neem_motorboot(BALDUR);
	w.loop(0.5);
	const Punt was = plek(CASPER, THOR);
	w.loop(3.0);
	w.kijk(ver(plek(CASPER, THOR), was) > 1.0 && server(THOR).schipper == 0, "de Thor drijft uit als Anna overstapt, " + getal(ver(plek(CASPER, THOR), was)) + " m in 3 s");
	w.kijk(w.tot(400.0, [] { return server(THOR).rekent == 0; }), "en ligt daarna stil van niemand");
}

/// Een vlet van de club die iemand los op het water achterliet.
void clubboot() {
	int nr = -1;
	double af = 0.0;
	for (int i = 0; i < 6; i++) if (s(ANNA).ligplaats_te_zien(i) && ver(lig(ANNA, i), s(ANNA).boot().plek) > af) nr = i, af = ver(lig(ANNA, i), s(ANNA).boot().plek);
	const Houding h = s(ANNA).ligplaats_boot(nr).boot;
	s(ANNA).leg_motorboot(THOR, h.plek.x + h.x.x * 8.0 - h.x.z * 4.5, h.plek.z + h.x.z * 8.0 + h.x.x * 4.5, koers(h) + 90.0);
	w.loop(0.2);
	in(ANNA).slepen = true;
	w.loop(0.3);
	const std::string wie = s(ANNA).meters().sleep_wie;
	for (int i = 0; i < 9; i++) if (wie == "de " + std::string(boten::VLOOT[i].naam)) nr = i;
	w.kijk(!wie.empty(), "Anna sleept " + wie);
	in(ANNA).gas = 1.0;
	w.loop(30.0);
	in(ANNA).gas = 0.0;
	in(ANNA).vastmaken = true;
	w.loop(1.0);
	const int slot = net::MOTORBOTEN + nr;
	w.tot(90.0, [&] { return server(slot).rekent == 0; });
	s(ANNA).leg_motorboot(THOR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	ram("de losse vlet", [nr](int bij) { return lig(bij, nr); }, slot, 9.0, 1.0);
}
}  // namespace

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	slecht = argc > 2;
	w.kijk(w.open(48971, false, 1.0), "de server is open");
	for (int i = 0; i < 3; i++) {
		w.erbij(NAMEN[i]);
		s(i).vul_haven(true);
		if (slecht) w.doe_mee(w.p[static_cast<size_t>(i)], 49041 + i, 0.05, 0.045);
		else w.doe_mee(w.p[static_cast<size_t>(i)]);
	}
	w.kijk(w.tot(12.0, [] { for (int i = 0; i < 3; i++) if (!s(i).samen() || s(i).anderen().size() < 2) return false; return true; }), "drie spelers doen mee" + std::string(slecht ? " over slechte wifi" : ""));
	w.loop(1.0);
	laat_achter(THOR, 0.0, 60.0);
	ram("de Thor", [](int bij) { return plek(bij, THOR); }, THOR, 10.0, 3.0);
	uitdrijven();
	clubboot();
	w.p.clear();
	std::printf("samen met velen: %d fout\n", w.mis);
	return w.mis != 0;
}
