// Samen zeilen zonder beeld: server en spelers op een computer, met een slecht net ertussen.
//   test_net
#include <cstdio>
#include <thread>

#include "huis.h"
#include "klant.h"
#include "slecht_net.h"
#include "zoeker.h"
#include "../wal/lijf.h"

using namespace net;

namespace {
int fouten = 0;
void ok(bool goed, const std::string& wat) {
	printf("%s  %s\n", goed ? "PASS" : "FAIL", wat.c_str());
	fouten += !goed;
}
void slaap(int ms) { std::this_thread::sleep_for(std::chrono::milliseconds(ms)); }

/// Laat alles lopen tot het waar is, of tot de tijd op is.
template <class F, class G> bool tot(double s, F&& stap, G&& klaar) {
	for (const double eind = seconden() + s; seconden() < eind; slaap(2)) {
		stap();
		if (klaar()) return true;
	}
	return false;
}

Hallo groet(const std::string& naam, int boot, const std::string& sleutel = "") {
	Hallo h;
	h.spelversie = "proef";
	h.naam = naam;
	h.boot = boot;
	h.sleutel = sleutel;
	return h;
}
Instellingen proefspel() {
	Instellingen i;
	i.spelversie = "proef";
	i.naam = "Proef";
	i.sleutel = "sleutel-van-de-baas";
	i.poort = 48900;
	return i;
}

/// Een boot die een rondje vaart.
Staat rondje(double t) {
	Staat s;
	s.t = t;
	s.boot.x = 50.0 * std::sin(t * 0.05);
	s.boot.z = 50.0 * std::cos(t * 0.05);
	s.boot.vx = 2.5 * std::cos(t * 0.05);
	s.boot.vz = -2.5 * std::sin(t * 0.05);
	s.boot.yaw = t * 0.05;
	s.boot.draai = 0.05;
	return s;
}

void berichten() {
	Staat s = rondje(12.0), u;
	s.te_voet = true;
	s.loper.x = 3.5, s.loper.dek = 3, s.loper.soort = vletspel::LijfStand::LAATSTE;
	s.motor = 1;
	s.vaartuig.x = -120.25;
	s.vaartuig.w[2] = 4.0;
	s.vaartuig.anker = {2, true, 17.5, 17.5, -110.0, 4.0, 2.5, 250.0, 0.0};
	s.sleper = 2;
	s.langs = 1, s.duw = {{BOTEN + 3, -850.0, 420.0, 1500.0}};
	s.boot.roeit = true;
	s.boot.scouts = 4, s.boot.rif = 0.42, s.boot.stormfok = true;
	Schrijver b;
	pak(b, s);
	Lezer l(b.b);
	ok(lees(l, u) && l.op() && std::fabs(u.boot.x - s.boot.x) < 0.01 && std::fabs(u.boot.yaw - 0.6) < 1e-3 && u.te_voet && u.loper.dek == 3 && u.motor == 1 && u.sleper == 2 && u.langs == 1 && u.duw.size() == 1 && u.duw[0].nr == BOTEN + 3 && std::fabs(u.duw[0].x + 850.0) < 2.0 && std::fabs(u.duw[0].draai - 1500.0) < 7.0 && u.boot.roeit && !u.boot.wrikt && u.boot.scouts == 4 && u.boot.stormfok && std::fabs(u.boot.rif - 0.42) < 0.01 && std::fabs(u.vaartuig.x + 120.25) < 0.01 && u.vaartuig.anker.fase == 2 && u.vaartuig.anker.grond && std::fabs(u.vaartuig.anker.ketting - 17.5) < 1e-3 && std::fabs(u.vaartuig.anker.lier - 250.0) < 0.01,
		"een stand komt heel over (" + std::to_string(b.b.size()) + " bytes)");
	bool heel = true;
	for (size_t n = 0; n < b.b.size(); n++) {
		Bytes kort(b.b.begin(), b.b.begin() + static_cast<std::ptrdiff_t>(n));
		Lezer k(kort);
		heel = heel && !(lees(k, u) && k.goed);
	}
	ok(heel, "een afgebroken stand wordt geweigerd");
	unsigned r = 1;
	for (int n = 0; n < 200000; n++) {      // onzin mag nooit iets kapot maken
		Bytes x(static_cast<size_t>((r = r * 1103515245u + 12345u) >> 16 & 63));
		for (uint8_t& c : x) c = static_cast<uint8_t>((r = r * 1103515245u + 12345u) >> 16);
		Hallo h; Welkom w; std::vector<Speler> sp; Wind wi; Wedloop wl; std::vector<Vaartuig> v; Wens we;
		lees_hallo(x, h); lees_welkom(x, w); lees_spelers(x, sp); lees_wind(x, wi); lees_wedloop(x, wl); lees_vaartuigen(x, v); lees_wens(x, we); lees_zin(x);
		int nr; bool mag; std::string huis; std::vector<Gevonden> g; Instellingen in;
		const std::string t(x.begin(), x.end());
		is_vraag(t, nr); lees_antwoord(t, nr, huis, mag, g); lees_open(t, in);
	}
	ok(true, "200000 onzinberichten doen niets");
}

void samen() {
	Server::Gedeeld d;
	d.keur = [](const std::string& n) { return n == "Lelijk" ? "Die naam kan niet." : ""; };
	Server s(d);
	ok(s.begin(proefspel(), seconden()), "de server gaat open");
	std::vector<std::unique_ptr<Klant>> k;
	const auto stap = [&] {
		const double nu = seconden();
		s.verder(nu);
		for (auto& i : k) i->verder(nu);
		for (auto& i : k) if (i->klok_klaar()) i->stuur(rondje(i->klok(nu)), nu);
	};
	const auto erbij = [&](const Hallo& h) {
		k.push_back(std::make_unique<Klant>());
		k.back()->verbind("127.0.0.1", 48900, h, seconden());
		return tot(3.0, stap, [&] { return k.back()->stand != Klant::VERBINDEN; }) && k.back()->stand == Klant::BINNEN;
	};
	ok(erbij(groet("Anna", 2, "sleutel-van-de-baas")) && erbij(groet("Anna", 2)) && erbij(groet("Lelijk", 5)), "drie spelers doen mee");
	tot(1.0, stap, [&] { return k[0]->spelers.size() == 3 && k[2]->spelers.size() == 3; });
	ok(k[0]->ik() && k[0]->ik()->beheerder && k[0]->ik()->boot == 2 && !k[1]->ik()->beheerder, "wie de sleutel heeft is de beheerder");
	ok(k[1]->ik()->naam == "Anna 2" && k[1]->ik()->boot != 2, "dezelfde naam en boot: Anna 2 krijgt de volgende boot");
	ok(k[2]->ik()->naam == "Zeiler", "een lelijke naam wordt Zeiler");
	Hallo oud = groet("Oud", 0);
	oud.spelversie = "vorige";
	ok(!erbij(oud) && k.back()->waarom.find("versie") != std::string::npos, "een andere versie komt er niet in, met uitleg");
	k.pop_back();
	Staat u;
	ok(tot(2.0, stap, [&] { return k[0]->toen(k[1]->welkom.id, k[0]->klok(seconden()), u); }), "je ziet waar een ander is");
	k[1]->wens({Wens::WIND, 0, 9.0, 450.0, 0});
	ok(tot(1.0, stap, [&] { return k[0]->welkom.wind.bft == 6.0 && k[2]->welkom.wind.bft == 6.0 && k[2]->welkom.wind.van == 90.0; }), "iedereen kan de wind kiezen, voor iedereen, hooguit 6");
	k[1]->wens({Wens::MOTOR, 1, 0, 0, 0});
	tot(0.3, stap, [&] { return false; });
	k[2]->wens({Wens::MOTOR, 1, 0, 0, 0});
	tot(0.3, stap, [&] { return false; });
	ok(k[0]->vaartuigen.size() > 1 && k[0]->vaartuigen[1].schipper == k[1]->welkom.id && !k[2]->meldingen.empty(), "een motorboot heeft een schipper tegelijk");
	k[1]->stop();
	ok(tot(3.0, stap, [&] { return k[0]->spelers.size() == 2 && k[0]->vaartuigen[1].schipper == 0; }), "wie weggaat laat zijn motorboot achter");
	s.stuur_weg(k[2]->welkom.id, 5.0, seconden());
	ok(tot(3.0, stap, [&] { return k[2]->stand == Klant::UIT; }) && !k[2]->waarom.empty(), "weggestuurd, met uitleg");
	ok(!erbij(groet("Terug", 1)), "en hij komt er niet meteen weer in");
	s.stop();
	ok(tot(8.0, stap, [&] { return k[0]->stand == Klant::UIT; }), "de server stopt, en iedereen merkt het");
}

void slecht_net() {
	Server::Gedeeld d;
	Server s(d);
	s.begin(proefspel(), seconden() - 1000.0);
	SlechtNet net(48900, 48990, 0.05, 0.06);
	Klant a, b;
	a.verbind("127.0.0.1", 48900, groet("Goed", 0), seconden());
	b.verbind("127.0.0.1", 48990, groet("Slecht", 1), seconden());
	double klok = 0.0, ergst = 0.0, ergst_nu = 0.0, sprong = 0.0, vorig_x = 0.0, vorig_t = 0.0;
	int n = 0;
	const double begin = seconden();
	tot(9.0, [&] {
		const double nu = seconden();
		net.stap();
		s.verder(nu);
		for (Klant* i : {&a, &b}) {
			i->verder(nu);
			if (i->klok_klaar()) i->stuur(rondje(i->klok(nu)), nu);
		}
		if (nu - begin < 3.0 || b.stand != Klant::BINNEN) return;
		klok = std::max(klok, std::fabs(a.klok(nu) - b.klok(nu)));
		Staat u;
		const double t = b.klok(nu) - Klant::KIJK_ACHTER;
		if (!b.toen(a.welkom.id, t, u)) return;
		ergst = std::max(ergst, std::hypot(u.boot.x - rondje(t).boot.x, u.boot.z - rondje(t).boot.z));
		if (vorig_t > 0.0) sprong = std::max(sprong, std::fabs(u.boot.x - vorig_x) - 2.5 * (t - vorig_t));
		vorig_x = u.boot.x;
		vorig_t = t;
		if (b.nu(a.welkom.id, b.klok(nu), u)) ergst_nu = std::max(ergst_nu, std::hypot(u.boot.x - rondje(b.klok(nu)).boot.x, u.boot.z - rondje(b.klok(nu)).boot.z));
		n++;
	}, [] { return false; });
	printf("      %d beelden, %d pakketjes, reistijd %.0f ms\n", n, net.door, b.reistijd() * 1000.0);
	ok(n > 500 && klok < 0.03, "slecht net: de klokken schelen hooguit " + std::to_string(klok * 1000.0) + " ms");
	ok(ergst < 0.1 && sprong < 0.1, "een ander vaart vloeiend, hooguit " + std::to_string(ergst) + " m mis, sprong " + std::to_string(sprong) + " m");
	ok(ergst_nu < 0.2, "waar hij nu is klopt op " + std::to_string(ergst_nu) + " m");
}

void race() {
	WedloopLeider l;
	std::vector<Speler> s(2);
	s[0].id = 1;
	s[0].naam = "Anna";
	s[1].id = 2;
	s[1].naam = "Bram";
	l.opnieuw(s);
	l.stap(1.0, s);
	ok(l.stand.fase == Wedloop::WACHT, "de wedstrijd wacht op de beheerder");
	l.wens({Wens::RACE_KEUS, 1, 30.0, 1.0, 0}, s);
	l.wens({Wens::RACE_START, 0, 0, 0, 0}, s);
	l.stap(2.0, s);
	ok(l.stand.fase == Wedloop::AFTELLEN && l.stand.start_t == 32.0 && l.stand.soort == 1, "aftellen tot de toeter");
	l.stap(32.0, s);
	const int r = l.stand.ronde;
	l.voortgang(2, {Wens::VOORTGANG, 2, -1.0, 40.0, r});
	ok(l.stand.vaarders[0].naam == "Bram", "wie verder is staat bovenaan");
	l.voortgang(1, {Wens::VOORTGANG, 5, 300.0, 0.0, r - 1});
	ok(l.stand.vaarders[1].tijd < 0.0, "een melding van de vorige ronde telt niet");
	l.voortgang(1, {Wens::VOORTGANG, 5, 300.0, 0.0, r});
	l.stap(340.0, s);
	ok(l.stand.fase == Wedloop::BEZIG && l.stand.vaarders[0].naam == "Anna", "de eerste is binnen, de rest vaart door");
	l.voortgang(2, {Wens::VOORTGANG, 5, -2.0, 0.0, r});
	l.stap(341.0, s);
	ok(l.stand.fase == Wedloop::UITSLAG && l.stand.vaarders[1].gestopt, "iedereen klaar: de uitslag");
	l.stap(341.0 + WedloopLeider::UITSLAG_S + 1.0, s);
	ok(l.stand.fase == Wedloop::WACHT && l.stand.ronde == r + 1, "daarna een nieuwe ronde");
	l.wens({Wens::RACE_START, 0, 0, 0, 0}, s);
	l.stap(400.0, s);
	l.stap(l.stand.start_t, s);
	const double toeter = l.stand.start_t;
	l.voortgang(1, {Wens::VOORTGANG, 5, 100.0, 0.0, l.stand.ronde});
	l.stap(toeter + 100.0, s);
	ok(l.stand.fase == Wedloop::BEZIG && l.zin.find("Anna is binnen") == 0, "de eerste is binnen: " + l.zin);
	l.stap(toeter + 99.0 + WedloopLeider::NA_EERSTE, s);
	const bool nog = l.stand.fase == Wedloop::BEZIG;
	l.stap(toeter + 101.0 + WedloopLeider::NA_EERSTE, s);
	ok(nog && l.stand.fase == Wedloop::UITSLAG && l.stand.vaarders[1].gestopt, "wie niet finisht laat de rest niet langer wachten");
	l.opnieuw(s);
	l.wens({Wens::RACE_START, 0, 0, 0, 0}, s);
	l.stap(1000.0, s);
	l.stap(l.stand.start_t, s);
	std::vector<Speler> kijker(1);
	kijker[0].id = 3;
	kijker[0].naam = "Casper";
	l.erbij(kijker[0], l.stand.start_t + WedloopLeider::NAKOMER + 1.0);
	l.weg(1);
	l.weg(2);
	l.stap(l.stand.start_t + 70.0, kijker);
	ok(l.stand.fase == Wedloop::WACHT && l.stand.vaarders.size() == 1 && l.stand.vaarders[0].naam == "Casper", "alle vaarders weg: wie toekeek begint meteen aan een nieuwe ronde");
}

void vinden() {
	Gastheer g;
	int poort = 0;
	Instellingen i = proefspel();
	i.stop_zonder_beheerder = true;
	ok(g.start(i, poort) && g.draait(), "een spel openzetten op deze computer");
	Huis club;
	i.naam = "Clubhuis";
	i.stop_zonder_beheerder = false;
	i.vast = true;
	ok(club.begin(i, true, seconden()) && club.spellen[0]->inst.poort != poort, "een tweede ernaast neemt een andere poort");
	Zoeker z;
	z.begin(seconden());
	const auto stap = [&] {
		club.verder(seconden());
		z.verder(seconden());
	};
	const auto naam = [&](const std::string& n) -> const Vindplaats* {
		for (const Vindplaats& v : z.gevonden) for (const Gevonden& s : v.spellen) if (s.naam == n) return &v;
		return nullptr;
	};
	ok(tot(3.0, stap, [&] { return naam("Proef") && naam("Clubhuis"); }) && z.gevonden.size() == 2, "allebei gevonden, elk een keer");
	if (!naam("Clubhuis")) return;
	ok(naam("Clubhuis")->mag_openen && !naam("Proef")->mag_openen, "alleen bij het clubhuis kun je een spel erbij openen");
	Instellingen eigen = proefspel();
	eigen.naam = "Race van Anna";
	eigen.race = true;
	eigen.sleutel = maak_sleutel();
	z.open_spel(*naam("Clubhuis"), eigen, seconden());
	std::string ip, waarom;
	int p2 = 0;
	Zoeker::Opent u = Zoeker::WACHT;
	tot(4.0, stap, [&] { return (u = z.opent(seconden(), ip, p2, waarom)) != Zoeker::WACHT; });
	ok(u == Zoeker::GELUKT && club.spellen.size() == 2, "een eigen spel op de server, poort " + std::to_string(p2) + " " + waarom);
	Klant k;
	k.verbind(ip, p2, groet("Anna", 0, eigen.sleutel), seconden());
	ok(tot(3.0, [&] { stap(); k.verder(seconden()); }, [&] { return k.stand == Klant::BINNEN && k.ik(); }) && k.welkom.race && k.ik()->beheerder, "erin, als beheerder van de wedstrijd");
	Klant baas;
	baas.verbind("127.0.0.1", poort, groet("Baas", 0, i.sleutel), seconden());
	tot(3.0, [&] { baas.verder(seconden()); }, [&] { return baas.stand == Klant::BINNEN; });
	baas.stop();
	ok(tot(8.0, stap, [&] { return !g.draait(); }), "wie het openzette gaat weg: dan stopt het");
}
}

int main() {
	setvbuf(stdout, nullptr, _IONBF, 0);
	berichten();
	race();
	samen();
	slecht_net();
	vinden();
	printf(fouten ? "%d fouten\n" : "Samen zeilen: alles goed.\n", fouten);
	return fouten != 0;
}
