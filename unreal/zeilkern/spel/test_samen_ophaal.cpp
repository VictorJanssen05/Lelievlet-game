// Met zijn tweeen een lange sleep maken: Anna ligt met de Avontuur op de plas, Bram haalt met de Baldur vletten van de steiger en hangt ze een voor een
// achter haar. Daarna stapt Bram over op de Avontuur en vaart weg met de hele rij. Ook met twee sleepboten aan het schip.
//   test_samen_ophaal <map van het spel> [ophaal|varend|trekkers] [wifi]   varend: Anna vaart rustig rond terwijl Bram brengt
#include <functional>

#include "test_samen_velen.h"

using namespace velen;

namespace {
constexpr double GRADEN = 57.29577951308232;
bool varend = false, slecht = false, spoor = false;      // spoor: zeg steeds waar de Baldur is

const Houding& schip(int bij, int boot) { return s(bij).motorboten()[static_cast<size_t>(boot)].boot; }
constexpr int VAN_CASPER = 100;      // geen boot van de steiger, maar die waar Casper in zit
Punt lig(int bij, int nr) { return nr >= net::ZEILERS - net::MOTORBOTEN ? s(CASPER).boot().plek : s(bij).ligplaats_boot(nr).boot.plek; }
double koers(const Houding& h) { return std::atan2(h.x.x, -h.x.z) * GRADEN; }
void tik(int wie, bool Invoer::*wat, double na = 1.0) { in(wie).*wat = true, w.loop(na); }
const std::vector<net::Vaartuig>& server() { return w.huis.spellen[0]->motorboten(); }
int touwen(int bij, int boot) {
	int n = 0;
	for (const Houding& h : s(bij).motorboten()[static_cast<size_t>(boot)].touwen) n += h.zichtbaar ? 1 : 0;
	return n;
}
/// De vletten achter een motorboot, op volgorde, zoals de server het weet.
std::vector<int> rij(int voor) {
	std::vector<int> uit;
	for (int i = server()[static_cast<size_t>(voor)].na; i >= 0 && uit.size() < 10; i = server()[static_cast<size_t>(i)].na) uit.push_back(i - net::MOTORBOTEN);
	return uit;
}

/// Bram stuurt de Baldur naar een punt, tot hij er is of klaar() ja zegt.
template <class F> bool vaar(const std::function<Punt()>& doel, double gas, double tijd, F&& klaar) {
	int stil = 0, terug = 0;      // zit hij tegen de kant, dan een paar tellen achteruit, zoals iedereen doet
	const bool ja = w.tot(tijd, [&] {
		const Houding& h = schip(BRAM, BALDUR);
		const Punt d = doel();
		const double fout = std::remainder(std::atan2(d.z - h.plek.z, d.x - h.plek.x) - std::atan2(h.x.z, h.x.x), 6.283185307179586);
		in(BRAM).roer = std::fmax(-1.0, std::fmin(1.0, fout * 2.0));
		in(BRAM).gas = gas;
		stil = s(BRAM).meters().vaart_ms < 0.15 ? stil + 1 : 0;
		if (stil > 360 && terug == 0) terug = 480, stil = 0, std::printf("       Bram zit vast op %.0f,%.0f en vaart achteruit\n", h.plek.x, h.plek.z);
		if (terug > 0) terug--, in(BRAM).gas = -0.6, in(BRAM).roer = 0.0;
		if (static int n = 0; spoor && n++ % 120 == 0) std::printf("  . %.0f,%.0f naar %.0f,%.0f, %.1f m/s, Avontuur %.0f,%.0f met %.1f m/s\n", h.plek.x, h.plek.z, d.x, d.z, s(BRAM).meters().vaart_ms, schip(ANNA, AVONTUUR).plek.x, schip(ANNA, AVONTUUR).plek.z, s(ANNA).meters().vaart_ms);
		return klaar() || ver(h.plek, d) < 3.0;
	});
	in(BRAM).gas = in(BRAM).roer = 0.0;
	return ja;
}

/// Bram haalt een vlet van de steiger en hangt hem achter wat er al achter de Avontuur hangt.
void haal(int nr, size_t hoeveel) {
	const bool vrij = nr == VAN_CASPER;
	const auto bij = [&](double x, double z) {      // in de assen van de Avontuur, vanaf de achterste
		const Houding& a = schip(BRAM, AVONTUUR);
		const std::vector<int> r = rij(AVONTUUR);
		const Punt e = r.empty() ? Punt{a.plek.x - a.x.x * 12.6, 0.0, a.plek.z - a.x.z * 12.6} : lig(BRAM, r.back());
		return Punt{e.x + a.x.x * x - a.x.z * z, 0.0, e.z + a.x.z * x + a.x.x * z};
	};
	if (vrij) {      // hij komt achter de sleep liggen en strijkt zijn zeilen
		const Punt q = bij(-32.0, 7.0);
		s(CASPER).zet_start(q.x, q.z, koers(schip(BRAM, AVONTUUR)));
		w.loop(0.3);
		if (s(CASPER).meters().grootzeil_op) in(CASPER).hijs_groot = true;
		if (s(CASPER).meters().fok_op) in(CASPER).hijs_fok = true;
		w.loop(12.0);
	}
	const Houding h = vrij ? s(CASPER).boot() : s(BRAM).ligplaats_boot(nr).boot;
	const double opzij = vrij ? 0.0 : 4.5;
	s(BRAM).leg_motorboot(BALDUR, h.plek.x + h.x.x * 8.0 - h.x.z * opzij, h.plek.z + h.x.z * 8.0 + h.x.x * opzij, koers(h) + (vrij ? 0.0 : 90.0));
	w.loop(0.5);
	tik(BRAM, &Invoer::slepen);
	std::printf("       haalt %s, de Avontuur ligt op %.0f, %.0f\n", s(BRAM).meters().sleep_wie.c_str(), schip(BRAM, AVONTUUR).plek.x, schip(BRAM, AVONTUUR).plek.z);
	w.kijk(!s(BRAM).meters().sleep_wie.empty(), "Bram heeft een vlet aan de Baldur");
	const auto kan = [&] { return !s(BRAM).meters().geef_wie.empty(); };
	const auto ooit = [] { return false; };
	if (!vrij) for (const Punt& q : {Punt{-536.0, 0.0, -57.0}, Punt{-523.0, 0.0, -53.0}, Punt{-516.0, 0.0, -20.0}, Punt{-506.0, 0.0, 6.0}}) vaar([&] { return q; }, 0.5, 60.0, ooit);      // langs de steiger en de haven uit
	if (varend) {      // Anna draait rondjes tot Bram in de buurt is, en vaart dan even rechtuit
		vaar([&] { return schip(BRAM, AVONTUUR).plek; }, 0.8, 300.0, [] { return ver(schip(BRAM, BALDUR).plek, schip(BRAM, AVONTUUR).plek) < 70.0; });
		in(ANNA).roer_naar = 0.0;
	}
	for (int poging = 0; poging < 3 && !kan(); poging++) {      // mist hij, dan vaart hij nog een rondje
		if (poging > 0) vaar([&] { return bij(0.0, 40.0); }, 0.6, 60.0, ooit);
		vaar([&] { return bij(-30.0, poging > 0 ? 20.0 : 6.0); }, varend ? 0.8 : 0.6, 150.0, ooit);
		vaar([&] { return bij(-12.0, 5.0); }, varend ? 0.5 : 0.35, 60.0, kan);
		if (!kan()) vaar([&] { return bij(14.0, 4.5); }, varend ? 0.4 : 0.25, 60.0, kan);
	}
	w.kijk(kan(), "Bram is erlangs: sleep achter " + s(BRAM).meters().geef_wie + ", de Avontuur vaart " + getal(s(ANNA).meters().vaart_ms) + " m/s");
	w.loop(0.3);
	std::string zin;
	in(BRAM).vastmaken = true;      // een tik is genoeg
	in(BRAM).gas = -0.4;      // remmen
	w.tot(8.0, [&] {
		if (!s(BRAM).meters().bericht.empty()) zin += (zin.empty() ? "" : " > ") + s(BRAM).meters().bericht;
		if (s(BRAM).meters().vaart_ms < 0.5) in(BRAM).gas = 0.0;
		return s(BRAM).meters().sleep_wie.empty();
	});
	in(BRAM).gas = 0.0;
	tik(BRAM, &Invoer::vastmaken, 0.5);      // nog een tik, van allebei: dat verandert niets
	tik(ANNA, &Invoer::vastmaken, 0.5);
	if (varend) in(ANNA).roer_naar = 0.6;
	w.loop(1.0);
	w.kijk(server()[AVONTUUR].langs < 0 && server()[BALDUR].langs < 0 && server()[BALDUR].na < 0 && s(ANNA).meters().gesleept.empty(), "nog een tik van Bram en van Anna verandert niets");
	w.kijk(rij(AVONTUUR).size() == hoeveel && s(BRAM).meters().sleep_wie.empty(), "nu " + std::to_string(hoeveel) + " achter de Avontuur: " + s(ANNA).meters().sleep_wie + " | " + zin);
}

void op_een_rij(int bij, const char* wie) {
	Punt vorig = schip(bij, AVONTUUR).plek;
	double verst = 0.0, dichtst = 1e9, eerste = 0.0;
	for (const int i : rij(AVONTUUR)) {
		const double af = ver(lig(bij, i), vorig);
		if (eerste == 0.0) eerste = af;
		else verst = std::fmax(verst, af), dichtst = std::fmin(dichtst, af);
		vorig = lig(bij, i);
	}
	w.kijk(eerste < 26.0 && verst < 15.0 && dichtst > 5.0, std::string(wie) + " ziet ze op een rij: de eerste " + getal(eerste) + " m achter het midden van het schip, dan steeds " + getal(dichtst) + " tot " + getal(verst) + " m");
}

void ophaal() {
	std::vector<int> los{8, 7, 6, VAN_CASPER};      // van buiten naar binnen, en als laatste de boot van Casper, die achter de sleep komt liggen
	if (varend) los.pop_back();
	if (varend) s(ANNA).leg_motorboot(AVONTUUR, -480.0, 25.0, 45.0);      // op de plas, buiten de haven
	else s(ANNA).leg_motorboot(AVONTUUR, -430.0, 110.0, 225.0);      // verder weg: met de kop in de wind ligt haar sleep naar het noorden, en daar steekt een landtong uit
	w.loop(1.0);
	if (s(ANNA).meters().motor_vast) tik(ANNA, &Invoer::vastmaken);
	std::printf("       %zu vletten, de Avontuur op %.1f, %.1f\n", los.size(), schip(ANNA, AVONTUUR).plek.x, schip(ANNA, AVONTUUR).plek.z);
	if (!varend) {      // voor anker: anders drijft ze in die tien minuten weg, en ligt de landtong naast de haven tussen haar en de Baldur
		in(ANNA).anker = 1;
		w.loop(20.0);
		w.kijk(s(ANNA).meters().anker == 2, "de Avontuur ligt voor anker");
	}
	if (varend) in(ANNA).gas = 0.5, w.loop(2.0), in(ANNA).gas = 0.0, in(ANNA).roer_naar = 0.6;      // de hendel blijft staan
	for (size_t k = 0; k < los.size(); k++) haal(los[k], k + 1);
	if (varend) {      // eerst draaien tot ze naar het midden van de plas wijst, anders ligt de kant in de weg
		in(ANNA).roer_naar = 1.0;
		w.kijk(w.tot(240.0, [] {
			const Houding& a = schip(ANNA, AVONTUUR);
			const double x = 0.0 - a.plek.x, z = 100.0 - a.plek.z;
			return (x * a.x.x + z * a.x.z) / std::hypot(x, z) > 0.95;
		}), "de Avontuur wijst naar het midden van de plas");
		in(ANNA).roer_naar = 0.0;
	}
	if (!varend) {
		in(ANNA).anker = 1;
		w.kijk(w.tot(200.0, [] { return s(ANNA).meters().anker == 0; }), "het anker is op");
	}
	in(ANNA).gas = 0.5;
	w.loop(45.0);
	op_een_rij(CASPER, "Casper");
	// Anna gaat van het stuur, Bram neemt het over: het schip vaart door en de rij blijft
	in(ANNA).gas = 0.0;
	const Punt was = schip(CASPER, AVONTUUR).plek;
	s(ANNA).stap_over(0);
	w.loop(8.0);
	w.kijk(server()[AVONTUUR].schipper == 0 && rij(AVONTUUR).size() == los.size() && ver(schip(CASPER, AVONTUUR).plek, was) > 5.0, "Anna stapt in de RIB: het schip vaart door met allemaal, " + getal(ver(schip(CASPER, AVONTUUR).plek, was)) + " m");
	s(BRAM).stap_over(AVONTUUR);
	w.loop(1.5);
	w.kijk(s(BRAM).aan_stuur() == AVONTUUR && rij(AVONTUUR).size() == los.size(), "Bram stapt over op het schip en sleept " + s(BRAM).meters().sleep_wie);
	const Punt dan = lig(CASPER, rij(AVONTUUR).back());
	in(BRAM).gas = 1.0;
	w.loop(30.0);
	w.kijk(ver(lig(CASPER, rij(AVONTUUR).back()), dan) > 25.0, "en vaart weg met de hele rij, de laatste " + getal(ver(lig(CASPER, rij(AVONTUUR).back()), dan)) + " m, het schip op " + getal(schip(CASPER, AVONTUUR).plek.x) + ", " + getal(schip(CASPER, AVONTUUR).plek.z));
	op_een_rij(CASPER, "Casper");
	op_een_rij(ANNA, "Anna");
}

/// Casper vaart de Avontuur; Anna en Bram maken er allebei een sleepboot aan vast, en Bram gaat later weg.
void trekkers() {
	s(CASPER).leg_motorboot(AVONTUUR, 0.0, 60.0, 90.0);
	w.loop(1.0);
	if (s(CASPER).meters().motor_vast) tik(CASPER, &Invoer::vastmaken);
	const Houding a = schip(CASPER, AVONTUUR);
	const auto voor = [&](double x, double z) { return Punt{a.plek.x + a.x.x * x - a.x.z * z, 0.0, a.plek.z + a.x.z * x + a.x.x * z}; };
	const Punt p = voor(18.5, -3.0), q = voor(18.0, 3.0);
	s(ANNA).leg_motorboot(THOR, p.x, p.z, koers(a) - 8.0);
	s(BRAM).leg_motorboot(BALDUR, q.x, q.z, koers(a) + 8.0);
	w.loop(0.5);
	tik(ANNA, &Invoer::vastmaken);
	tik(BRAM, &Invoer::vastmaken);
	w.kijk(s(ANNA).meters().sleep_wie.find("Avontuur") != std::string::npos && s(BRAM).meters().sleep_wie.find("Avontuur") != std::string::npos, "allebei vast: " + s(ANNA).meters().bericht + " | " + s(BRAM).meters().bericht);
	const Punt was = schip(CASPER, AVONTUUR).plek;
	in(ANNA).gas = in(BRAM).gas = 1.0;
	w.loop(30.0);
	w.kijk(ver(schip(CASPER, AVONTUUR).plek, was) > 15.0 && touwen(CASPER, THOR) >= 10 && touwen(CASPER, BALDUR) >= 10, "ze trekken Casper samen vooruit, " + getal(ver(schip(CASPER, AVONTUUR).plek, was)) + " m, en Casper ziet twee lijnen");
	in(ANNA).gas = in(BRAM).gas = 0.0;
	houd(BRAM);
	w.kijk(server()[BALDUR].na < 0 && server()[THOR].na == AVONTUUR && s(CASPER).meters().gesleept == "Thor", "Bram gooit los, Anna blijft vast");
	s(ANNA).sluit_samen();
	w.loop(3.0);
	w.kijk(server()[THOR].na == AVONTUUR || s(CASPER).meters().gesleept.empty(), "Anna gaat weg en niets loopt vast");
}
}  // namespace

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	const std::string deel = argc > 2 ? argv[2] : "ophaal";
	slecht = argc > 3 && std::string(argv[3]) == "wifi";
	varend = deel == "varend";
	spoor = argc > 4;
	w.kijk(w.open(48970, false), "de server is open");
	for (int i = 0; i < 3; i++) w.erbij(NAMEN[i]), s(i).vul_haven(deel != "trekkers");
	for (int i = 0; i < 3; i++) {
		if (slecht) w.doe_mee(w.p[static_cast<size_t>(i)], 49031 + i, 0.05, 0.045);
		else w.doe_mee(w.p[static_cast<size_t>(i)]);
	}
	w.kijk(w.tot(12.0, [] { for (int i = 0; i < 3; i++) if (!s(i).samen() || s(i).anderen().size() < 2) return false; return true; }), "drie spelers doen mee" + std::string(slecht ? " over slechte wifi" : ""));
	w.loop(1.0);
	if (deel == "trekkers") trekkers();
	else ophaal();
	w.p.clear();
	std::printf("samen met velen: %d fout\n", w.mis);
	return w.mis != 0;
}
