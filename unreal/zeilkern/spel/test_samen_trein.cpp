// Samen zeilen: een lange sleep met de vletten van andere spelers, elk vast aan de boot ervoor, en een schip met een schipper dat ook getrokken wordt.
//   test_samen_trein <map van het spel> [trein|boeg|haven] [wifi]
#include "test_samen_velen.h"

using namespace velen;

namespace {
constexpr int BALDUR = 1;
constexpr double GRADEN = 57.29577951308232;
bool slecht = false;

const Houding& schip(int bij, int boot) { return s(bij).motorboten()[static_cast<size_t>(boot)].boot; }
double koers(const Houding& h) { return std::atan2(h.x.x, -h.x.z) * GRADEN; }
Punt langs(const Houding& h, double x) { return {h.plek.x + h.x.x * x, 0.0, h.plek.z + h.x.z * x}; }
void tik(int wie, bool Invoer::*wat, double na = 1.0) { in(wie).*wat = true, w.loop(na); }
const std::vector<net::Vaartuig>& server() { return w.huis.spellen[0]->motorboten(); }
int stukjes(const std::vector<Houding>& v) {
	int n = 0;
	for (const Houding& h : v) n += h.zichtbaar ? 1 : 0;
	return n;
}
/// Leg de zeilboot van deze speler neer, met de zeilen omlaag.
void vlet_neer(int wie, const Punt& q, double k) {
	s(wie).zet_start(q.x, q.z, k);
	if (s(wie).meters().grootzeil_op) in(wie).hijs_groot = true;
	if (s(wie).meters().fok_op) in(wie).hijs_fok = true;
	w.loop(0.3);
}

/// Leg de Avontuur vlak voor de vlet van Casper, zonder landvasten.
void schip_voor(int wie) {
	const Houding h = s(CASPER).boot();
	const Punt q = langs(h, 19.5);
	s(wie).leg_motorboot(AVONTUUR, q.x, q.z, koers(h));
	w.loop(0.3);
	if (s(wie).meters().motor_vast) tik(wie, &Invoer::vastmaken, 0.3);
}

/// Bram vaart de Avontuur; Casper en Daan hangen met hun eigen vlet achter hem, Daan aan die van Casper.
void trein() {
	vlet_neer(CASPER, {0.0, 0.0, 60.0}, 90.0);
	vlet_neer(DAAN, {-9.0, 0.0, 60.0}, 90.0);
	w.loop(8.0);      // tot de zeilen neer zijn
	schip_voor(BRAM);
	tik(BRAM, &Invoer::slepen);
	std::printf("       %s\n", s(BRAM).meters().sleep_wie.c_str());
	tik(BRAM, &Invoer::slepen);
	w.kijk(s(BRAM).meters().sleep_wie == "de boot van Casper en de boot van Daan", "Bram sleept " + s(BRAM).meters().sleep_wie);
	w.kijk(s(CASPER).meters().sleper == "Avontuur" && s(DAAN).meters().sleper == "boot van Casper", "Casper hangt achter de " + s(CASPER).meters().sleper + ", Daan achter de " + s(DAAN).meters().sleper);
	const Punt was = s(DAAN).boot().plek;
	in(BRAM).gas = 1.0;
	double verst = 0.0, dichtst = 1e9, schok = 0.0;
	Punt p[2] = {was, was};
	int n = 0;
	const auto meet = [&](double tijd) {
		n = 0;
		w.tot(tijd, [&] {
			const Punt q = s(DAAN).boot().plek;
			if (n++ > 120) {
				const double af = ver(q, s(CASPER).boot().plek);
				verst = std::fmax(verst, af), dichtst = std::fmin(dichtst, af);
				schok = std::fmax(schok, std::hypot(q.x - 2.0 * p[0].x + p[1].x, q.z - 2.0 * p[0].z + p[1].z) * 3600.0);
			}
			p[1] = p[0], p[0] = q;
			return false;
		});
	};
	meet(35.0);
	w.kijk(ver(s(DAAN).boot().plek, was) > 40.0, "de hele sleep vaart, " + getal(ver(s(DAAN).boot().plek, was)) + " m");
	const double c = ver(s(CASPER).boot().plek, schip(CASPER, AVONTUUR).plek);
	w.kijk(verst < 14.0 && dichtst > 5.0 && c < 25.0, "netjes achter elkaar: Casper " + getal(c) + " m achter het midden van het schip, Daan " + getal(dichtst) + " tot " + getal(verst) + " m achter Casper");
	w.kijk(schok < (slecht ? 25.0 : 15.0), "zonder rukken, hooguit " + getal(schok) + " m/s2");
	in(BRAM).roer = 0.4;
	meet(30.0);
	in(BRAM).roer = 0.0;
	w.kijk(verst < 14.0 && !s(DAAN).meters().sleper.empty(), "ook door de bocht, hooguit " + getal(verst) + " m");
	const AndereBoot *bc = w.boot(ANNA, "Casper"), *bd = w.boot(ANNA, "Daan");
	w.kijk(bc && bd && stukjes(bc->sleeplijn) >= 10 && stukjes(bd->sleeplijn) >= 10 && ver(bc->boot.plek, bd->boot.plek) < 14.0, "Anna ziet twee lijnen en twee vletten achter elkaar");
	w.doe_mee(w.p[EVA]);
	w.loop(4.0);
	const AndereBoot* be = w.boot(EVA, "Daan");
	w.kijk(be && stukjes(be->sleeplijn) >= 10, "Eva komt er later bij en ziet dezelfde sleep");
	in(BRAM).gas = 0.0;
	tik(CASPER, &Invoer::vastmaken);
	w.kijk(s(CASPER).meters().sleper.empty() && s(BRAM).meters().sleep_wie.empty() && s(DAAN).meters().sleper == "boot van Casper" && s(CASPER).meters().sleep_wie == "de boot van Daan", "Casper gooit los en houdt Daan achter zich: " + s(CASPER).meters().bericht);
	tik(DAAN, &Invoer::vastmaken);
	w.kijk(s(DAAN).meters().sleper.empty() && s(CASPER).meters().sleep_wie.empty(), "Daan ook los");
	bool los = true;
	for (const net::Vaartuig& v : server()) los = los && v.achter < 0;
	w.kijk(los, "en de server weet het");
}

/// Bram vaart de Avontuur, Casper hangt erachter. Anna trekt met de Baldur aan de boeg. Daan is aan het zeilen: die haakt niemand aan.
void boeg() {
	vlet_neer(CASPER, {0.0, 0.0, 60.0}, 90.0);
	w.loop(8.0);
	schip_voor(BRAM);
	tik(BRAM, &Invoer::slepen);
	const Houding a = schip(BRAM, AVONTUUR);
	const Punt q = langs(a, 11.5 + 7.0);
	s(ANNA).leg_motorboot(BALDUR, q.x, q.z, koers(a));
	w.loop(0.4);
	w.kijk(s(ANNA).meters().haak_wie == "de Avontuur, aan de voorkant", "Anna kan aan " + s(ANNA).meters().haak_wie);
	tik(ANNA, &Invoer::slepen);
	w.kijk(s(BRAM).meters().gesleept == "Baldur" && s(ANNA).meters().sleep_wie == "de Avontuur, aan de voorkant en de boot van Casper", "de hele sleep hangt aan de Baldur: " + s(ANNA).meters().sleep_wie);
	const Punt was = schip(BRAM, AVONTUUR).plek;
	in(ANNA).gas = 1.0;
	w.loop(40.0);
	const double weg = ver(schip(BRAM, AVONTUUR).plek, was), samen = ver(schip(DAAN, AVONTUUR).plek, schip(DAAN, BALDUR).plek);
	w.kijk(weg > 8.0 && samen < 26.0, "Bram heeft geen gas en gaat mee, " + getal(weg) + " m, " + getal(samen) + " m achter de Baldur");
	const Punt tussen = schip(BRAM, AVONTUUR).plek;
	in(BRAM).gas = 0.5;
	w.loop(15.0);
	w.kijk(ver(schip(BRAM, AVONTUUR).plek, tussen) > 8.0 && !s(ANNA).meters().sleep_wie.empty(), "Bram geeft gas bij, " + getal(ver(schip(BRAM, AVONTUUR).plek, tussen)) + " m");
	in(ANNA).gas = in(BRAM).gas = 0.0;
	tik(BRAM, &Invoer::slepen);
	w.kijk(s(BRAM).meters().gesleept.empty() && s(ANNA).meters().sleep_wie.empty() && s(BRAM).meters().sleep_wie == "de boot van Casper", "Bram gooit de Baldur los en houdt Casper: " + s(BRAM).meters().sleep_wie);
	const Houding d = s(DAAN).boot();
	if (!s(DAAN).meters().grootzeil_op) tik(DAAN, &Invoer::hijs_groot, 15.0);
	const Houding e = s(DAAN).boot();
	const Punt r = langs(e, 7.5);
	s(ANNA).leg_motorboot(BALDUR, r.x, r.z, koers(e));
	w.loop(0.2);
	tik(ANNA, &Invoer::slepen);
	w.kijk(s(DAAN).meters().sleper.empty() && s(ANNA).meters().sleep_wie.empty(), "Daan zeilt en wordt niet aangehaakt: " + s(ANNA).meters().bericht);
	s(BRAM).sluit_samen();
	w.loop(3.0);
	w.kijk(server()[AVONTUUR].schipper == 0 && !s(CASPER).meters().sleper.empty() && s(CASPER).meters().sleper == "Avontuur", "Bram gaat weg: Casper ligt nog achter de " + s(CASPER).meters().sleper);
	tik(CASPER, &Invoer::vastmaken);
	w.kijk(s(CASPER).meters().sleper.empty(), "en kan gewoon los");
}

/// Anna haalt met de Thor drie lege vletten van de steiger; Bram ziet ze achter elkaar, en neemt daarna de Thor over.
void haven() {
	const auto lig = [](int bij, int nr) { return s(bij).ligplaats_boot(nr).boot.plek; };
	int nr = -1;
	double af = 0.0;
	for (int i = 0; i < 6; i++) if (s(ANNA).ligplaats_te_zien(i) && ver(lig(ANNA, i), s(ANNA).boot().plek) > af) nr = i, af = ver(lig(ANNA, i), s(ANNA).boot().plek);
	const Houding h = s(ANNA).ligplaats_boot(nr).boot;
	vlet_neer(ANNA, {-60.0, 0.0, 60.0}, 90.0);      // haar eigen boot uit de weg
	s(ANNA).leg_motorboot(THOR, h.plek.x + h.x.x * 8.0 - h.x.z * 4.5, h.plek.z + h.x.z * 8.0 + h.x.x * 4.5, koers(h) + 90.0);
	w.loop(0.3);
	for (int k = 0; k < 3; k++) tik(ANNA, &Invoer::slepen, 1.0), std::printf("       %s\n", s(ANNA).meters().sleep_wie.c_str());
	in(ANNA).gas = 1.0;
	w.loop(20.0);
	std::vector<int> rij;
	for (int voor = THOR, n = 0; n < 5; n++) for (int i = net::MOTORBOTEN; i < net::ZEILERS; i++) if (server()[static_cast<size_t>(i)].achter == voor) { rij.push_back(i - net::MOTORBOTEN), voor = i; break; }
	w.kijk(rij.size() == 3, "drie lege vletten achter elkaar: " + s(ANNA).meters().sleep_wie);
	const auto goed = [&](int bij, const char* wie) {
		Punt vorig = schip(bij, THOR).plek;
		double verst = 0.0, dichtst = 1e9;
		for (const int i : rij) verst = std::fmax(verst, ver(lig(bij, i), vorig)), dichtst = std::fmin(dichtst, ver(lig(bij, i), vorig)), vorig = lig(bij, i);
		w.kijk(verst < 15.0 && dichtst > 5.0, std::string(wie) + " ziet ze op een rij, " + getal(dichtst) + " tot " + getal(verst) + " m achter de vorige");
	};
	goed(ANNA, "Anna");
	goed(BRAM, "Bram");
	in(ANNA).gas = 0.0;
	w.loop(3.0);
	s(ANNA).neem_motorboot(0);
	w.loop(1.0);
	s(BRAM).stap_over(THOR);
	w.loop(1.0);
	const Punt was = lig(CASPER, rij[2]);
	std::printf("       Bram: %s | %s\n", s(BRAM).meters().sleep_wie.c_str(), s(BRAM).meters().bericht.c_str());
	in(BRAM).gas = 1.0;
	in(BRAM).roer = 0.2;      // vrij van de overkant
	w.loop(16.0);
	in(BRAM).roer = 0.0;
	std::printf("       de Thor vaart %.2f m/s op %.1f, %.1f\n", s(BRAM).meters().vaart_ms, schip(BRAM, THOR).plek.x, schip(BRAM, THOR).plek.z);
	w.kijk(server()[THOR].schipper != 0 && !s(BRAM).meters().sleep_wie.empty() && ver(lig(CASPER, rij[2]), was) > 20.0, "Bram neemt de Thor over met de sleep, " + getal(ver(lig(CASPER, rij[2]), was)) + " m");
	goed(CASPER, "Casper");
	in(BRAM).gas = 0.0;
	tik(BRAM, &Invoer::vastmaken);
	bool los = true;
	for (const net::Vaartuig& v : server()) los = los && v.achter < 0;
	w.kijk(los && s(BRAM).meters().sleep_wie.empty(), "alles los");
}
}  // namespace

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	const std::string deel = argc > 2 ? argv[2] : "trein";
	slecht = argc > 3;
	w.kijk(w.open(48970, false), "de server is open");
	const int doen = deel == "haven" ? 3 : 4;
	for (int i = 0; i < (deel == "trein" ? 5 : doen); i++) w.erbij(NAMEN[i]);
	if (deel == "haven") for (int i = 0; i < doen; i++) s(i).vul_haven(true);
	for (int i = 0; i < doen; i++) {
		if (slecht) w.doe_mee(w.p[static_cast<size_t>(i)], 49031 + i, 0.05, 0.045);
		else w.doe_mee(w.p[static_cast<size_t>(i)]);
	}
	w.kijk(w.tot(12.0, [&] { for (int i = 0; i < doen; i++) if (!s(i).samen() || static_cast<int>(s(i).anderen().size()) < doen - 1) return false; return true; }), "iedereen doet mee" + std::string(slecht ? " over slechte wifi" : ""));
	w.loop(1.0);
	if (deel == "trein") trein();
	if (deel == "boeg") boeg();
	if (deel == "haven") haven();
	w.p.clear();
	std::printf("samen met velen: %d fout\n", w.mis);
	return w.mis != 0;
}
