// Samen zeilen zonder beeld: twee keer het hele spel, met een server ertussen. De klok loopt mee met de rekenstappen, niet met de echte tijd.
//   test_samen <map van het spel> [vrij|race]
#include <cmath>
#include <cstdio>

#include "../boten/vloot.h"
#include "../net/huis.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
int mis = 0;
double nu = 1000.0;
net::Huis huis;
VletSpel a, b;

void kijk(bool goed, const std::string& wat) {
	if (!goed) mis++;
	std::printf("%s samen: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
}
std::string tekst(VletSpel& s) {
	std::string alles;
	for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) alles += d.tekst + " ";
	return alles;
}
void klik(VletSpel& s, const std::string& naam) {
	SchermInvoer in;
	for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) {
		if (in.klik || d.tekst.rfind(naam, 0) != 0) continue;
		in.klik = true;
		in.x = d.punten[0];
		in.y = d.punten[1] + 10.0;
	}
	if (!in.klik) kijk(false, "geen knop " + naam + " in: " + tekst(s));
	s.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
}
void typ(VletSpel& s, const std::string& t) {
	for (const char c : t) {
		SchermInvoer in;
		in.getypt = std::string(1, c);
		s.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
	}
	SchermInvoer in;
	in.ok = true;
	s.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
}
template <class F> bool tot(double s, F&& klaar, const Invoer& ia = {}, const Invoer& ib = {}) {
	for (int i = 0; i < s * 60; i++) {
		nu += 1.0 / 60.0;
		huis.verder(nu);
		Invoer ja = ia, jb = ib;
		if (i > 0) for (Invoer* in : {&ja, &jb}) in->in_uit = in->sluis = in->vastmaken = in->hijs_groot = in->hijs_fok = false;      // een tik
		a.verder(1.0 / 60.0, ja);
		b.verder(1.0 / 60.0, jb);
		if (klaar()) return true;
	}
	return false;
}
void loop(double s, const Invoer& ia = {}, const Invoer& ib = {}) { tot(s, [] { return false; }, ia, ib); }
double ver(const Punt& p, const Punt& q) { return std::hypot(p.x - q.x, p.z - q.z); }

void begin(bool race) {
	net::Instellingen i;
	i.naam = "Proefspel";
	i.spelversie = net::SPELVERSIE;
	i.poort = 48950 + (race ? 20 : 0);
	i.race = race;
	i.wind = {4.0, 225.0};
	i.keus.zelf_start = false;
	i.keus.aftellen = 20;
	kijk(huis.begin(i, true, nu), "de server is open");
	const std::string adres = "127.0.0.1:" + std::to_string(i.poort);
	for (VletSpel* s : {&a, &b}) {
		s->open_samen();
		klik(*s, "Je naam");
		typ(*s, s == &a ? "Anna" : "Bram");
		klik(*s, "Meedoen op een adres");
		typ(*s, adres);
	}
	kijk(tot(4.0, [] { return a.samen() && b.samen(); }) && !a.scherm_open(), "twee spelers doen mee via het adres");
	kijk(tot(2.0, [] { return a.anderen().size() == 1 && b.anderen().size() == 1; }) && a.anderen()[0].naam == "Bram" && b.anderen()[0].naam == "Anna", "ze zien elkaar, met naam");
	if (a.anderen().empty() || b.anderen().empty()) return;
	kijk(a.boot_nr() != b.boot_nr() && a.anderen()[0].vloot == b.boot_nr(), "ieder zijn eigen boot");
	const double d = ver(a.boot().plek, b.boot().plek);
	kijk(d > 6.0 && d < 40.0, "ze beginnen naast elkaar, " + std::to_string(d) + " m");
}

void vrij() {
	Invoer oost, west;
	oost.automaat = west.automaat = true;
	oost.koers_doel = 73.0;
	west.koers_doel = 150.0;
	double plek = 0.0, water = 0.0, tijd = 0.0, stand = 0.0;
	std::vector<Punt> spoor;
	const Punt thuis = b.motorboten()[0].boot.plek;
	loop(2.0, oost, west);
	tot(12.0, [&] {
		spoor.push_back(a.boot().plek);
		if (spoor.size() < 10) return false;
		const Punt& p = b.anderen()[0].boot.plek;
		double best = 1e9;      // hij is een tel geleden
		for (size_t i = spoor.size() - 10; i < spoor.size(); i++) best = std::fmin(best, ver(p, spoor[i]));
		plek = std::fmax(plek, best);
		stand = std::fmax(stand, std::fabs(b.anderen()[0].boot.y.z - a.boot().y.z));
		tijd = std::fmax(tijd, std::fabs(a.tijd() - b.tijd()));
		water = std::fmax(water, std::fabs(a.waterhoogte(p.x, p.z) - b.waterhoogte(p.x, p.z)));
		return false;
	}, oost, west);
	kijk(plek < 0.15 && stand < 0.12, "Anna vaart bij Bram waar ze echt vaart, hooguit " + std::to_string(plek) + " m mis");
	kijk(tijd < 0.02 && water < 0.01, "dezelfde klok en golven, " + std::to_string(tijd * 1000.0) + " ms en " + std::to_string(water * 100.0) + " cm verschil");
	huis.spellen[0]->zet_wind({6.0, 270.0});
	loop(1.0);
	kijk(a.meters().windkracht == 6.0 && b.meters().windkracht == 6.0 && std::fabs(b.meters().wind_van - 270.0) < 15.0, "de nieuwe wind bij allebei");
	Invoer harder;
	harder.windkracht = 1;
	a.verder(0.0, harder);
	loop(0.3);
	kijk(a.meters().windkracht == 6.0, "wie het spel niet opende, verandert de wind niet");
	huis.spellen[0]->zet_wind({4.0, 225.0});
	loop(0.5);
	// Bram ligt stil dwars voor Anna: ze vaart ertegenaan en niet erdoorheen
	Invoer rem;
	rem.hijs_groot = rem.hijs_fok = true;
	b.verder(1.0 / 60.0, rem);
	loop(10.0);
	const Punt stil = b.boot().plek;
	a.zet_start(stil.x - 0.956 * 14.0, stil.z + 0.292 * 14.0, 73.0);
	double dicht = 1e9, klap = 0.0;
	tot(14.0, [&] {
		dicht = std::fmin(dicht, ver(a.boot().plek, b.boot().plek));
		klap = std::fmax(klap, std::fmax(a.meters().klap_ms, b.meters().klap_ms));
		return false;
	}, oost, {});
	kijk(klap > 0.1 && dicht > 1.4 && dicht < 5.6, "een aanvaring van " + std::to_string(klap) + " m/s, nooit dichter dan " + std::to_string(dicht) + " m");
	const Zeil& z = a.anderen()[0].zeil[1];
	double hoog = 0.0;
	for (const Punt& p : z.punten) hoog = std::fmax(hoog, p.y);
	kijk(hoog < 2.0, "zijn gestreken fok ligt beneden, " + std::to_string(hoog) + " m");
	Invoer erbij;
	erbij.scouts = true;
	a.verder(1.0 / 60.0, erbij);
	loop(0.5);
	kijk(a.meters().scouts == 4 && b.anderen()[0].scouts == 4 && a.anderen()[0].scouts == 3, "met z'n vieren aan boord, ook bij Bram in beeld");
	Invoer reef;
	reef.rif = true;
	for (int i = 0; i < 3; i++) a.verder(1.0 / 60.0, reef);
	reef.rif = false;
	reef.stormfok = true;
	a.verder(1.0 / 60.0, reef);
	loop(25.0, oost, west);
	const auto top = [](const Zeil& v) { double h = 0.0; for (const Punt& p : v.punten) h = std::fmax(h, p.y); return h; };
	const AndereBoot& bij = b.anderen()[0];
	const double zakt = bij.gaffel.plek.y - a.deel(GAFFEL).plek.y, fok = top(bij.zeil[1]) - top(a.zeil(1));
	kijk(a.meters().rif == 3 && a.meters().stormfok && std::fabs(zakt) < 0.05 && std::fabs(fok) < 0.1, "drie riffen en de stormfok staan bij Bram net zo, " + std::to_string(zakt) + " en " + std::to_string(fok) + " m verschil");
	reef.stormfok = false;
	reef.rif_stap = -6;
	a.verder(1.0 / 60.0, reef);
	reef.rif_stap = 0;
	reef.stormfok = true;
	a.verder(1.0 / 60.0, reef);
	loop(25.0, oost, west);
	// een schouw
	b.zet_boot(boten::VLETTEN);
	loop(1.0);
	kijk(b.schouw() && a.anderen()[0].schouw && a.anderen()[0].vloot == boten::VLETTEN, "Bram stapt over in een schouw en Anna ziet dat");
	b.zet_boot(a.boot_nr());
	loop(1.0);
	kijk(b.boot_nr() != a.boot_nr(), "in de boot van een ander kan niet");
	// motorboot
	a.neem_sleper(0);
	Invoer gas;
	gas.gas = 1.0;
	loop(4.0, gas);
	const MotorBeeld &ma = a.motorboten()[0], &mb = b.motorboten()[0];
	kijk(mb.bemand && ver(ma.boot.plek, mb.boot.plek) < 3.0 && a.meters().vaart_kn > 5.0, "de RIB van Anna vaart ook bij Bram, " + std::to_string(ver(ma.boot.plek, mb.boot.plek)) + " m verschil bij " + std::to_string(a.meters().vaart_kn) + " knopen");
	b.neem_motorboot(0);
	loop(0.2, gas);
	kijk(b.aan_stuur() < 0 && a.aan_stuur() == 0, "Bram kan er niet ook in");
	kijk(b.anderen()[0].bemand == false, "in Anna's vlet zit zolang niemand aan het roer");
	kijk(a.anderen()[0].man && a.anderen()[0].bemand && !a.anderen()[0].man->punten().empty(), "en bij Bram wel");
	Invoer uit;
	uit.roep_motorboot = true;      // nog een keer roepen: weer in de vlet, de RIB gaat terug
	a.verder(1.0 / 60.0, uit);
	loop(1.0);
	kijk(a.aan_stuur() < 0 && !mb.bemand && ver(ma.boot.plek, thuis) < 1.0 && ver(mb.boot.plek, thuis) < 1.0, "de RIB ligt weer thuis, bij allebei, " + std::to_string(std::fmax(ver(ma.boot.plek, thuis), ver(mb.boot.plek, thuis))) + " m");
	b.neem_motorboot(0);
	loop(0.5);
	kijk(b.aan_stuur() == 0 && a.motorboten()[0].bemand, "nu mag Bram");
	b.verder(1.0 / 60.0, uit);
	loop(1.0);
	// allebei een eigen RIB
	const auto ribben = [](const VletSpel& s) { int n = 0; for (const MotorBeeld& m : s.motorboten()) n += m.zichtbaar && m.sleutel == "rib" ? 1 : 0; return n; };
	a.verder(1.0 / 60.0, uit);
	b.verder(1.0 / 60.0, uit);
	loop(1.5);
	const int ra = a.aan_stuur(), rb = b.aan_stuur();
	kijk(ra >= 0 && rb >= 0 && ra != rb && a.meters().motor_soort == "rib" && b.meters().motor_soort == "rib", "Anna en Bram roepen tegelijk een RIB en krijgen er allebei een, nummer " + std::to_string(ra) + " en " + std::to_string(rb));
	kijk(ra >= 0 && rb >= 0 && a.motorboten()[rb].zichtbaar && b.motorboten()[ra].zichtbaar && ver(a.motorboten()[rb].boot.plek, b.motorboten()[rb].boot.plek) < 1.0, "en ze zien elkaars RIB");
	a.verder(1.0 / 60.0, uit);
	b.verder(1.0 / 60.0, uit);
	loop(1.5);
	kijk(ribben(a) == 1 && ribben(b) == 1, "daarna ligt er weer een RIB in de haven, " + std::to_string(ribben(a)) + " bij Anna en " + std::to_string(ribben(b)) + " bij Bram");
	// slepen: de lijn van Anna's vlet naar de motorboot staat ook bij Bram in beeld
	huis.spellen[0]->zet_wind({2.0, 225.0});
	a.zet_start(-283.0, -351.0, 73.0);
	loop(0.3);
	a.verder(1.0 / 60.0, rem);
	loop(20.0);
	a.neem_sleper(1);
	loop(0.4, gas);
	Invoer haak;
	haak.vastmaken = true;
	a.verder(1.0 / 60.0, haak);
	loop(8.0, gas);
	size_t stukjes = 0;
	for (const Houding& h : b.anderen()[0].sleeplijn) stukjes += h.zichtbaar ? 1 : 0;
	double mis_lijn = 1e9;
	if (stukjes == 10 && a.lijnen().size() >= 10) mis_lijn = ver(b.anderen()[0].sleeplijn[9].plek, a.lijnen().back().plek);
	kijk(!a.meters().sleper.empty() && stukjes == 10 && mis_lijn < 0.5, "Bram ziet de sleeplijn van Anna, " + std::to_string(stukjes) + " stukjes, het eind " + std::to_string(mis_lijn) + " m mis");
	a.verder(1.0 / 60.0, haak);
	loop(1.0);
	kijk(a.meters().sleper.empty() && b.anderen()[0].sleeplijn.empty(), "losgegooid: de lijn is ook bij Bram weg");
	a.neem_motorboot(1);
	loop(0.5);
	// aan wal, bij de steiger van Maasgroep 18
	huis.spellen[0]->zet_wind({3.0, 225.0});
	loop(0.3);
	a.zet_start(-530.6, -61.6, 335.6);
	Invoer vast, stap, knop;
	vast.vastmaken = stap.in_uit = knop.sluis = true;
	a.verder(1.0 / 60.0, rem);
	tot(20.0, [] { return a.meters().vaart_kn < 0.9 && a.meters().kan_vast != 0; });
	loop(5.0, vast);
	loop(0.5, stap);
	kijk(a.te_voet() && b.andere_lopers().size() == 1 && ver(b.andere_lopers()[0].plek, a.loper()) < 0.3 && b.andere_lopers()[0].naam == "Anna", "Bram ziet Anna op de steiger");
	// de sluis: Anna drukt op de knop, bij Bram gaat het water ook omhoog
	loop(0.2, stap);
	a.zet_start(-827.0, 127.6, 294.0);
	loop(6.0, rem);
	loop(0.5, knop);
	kijk(!b.sluisdeuren().empty() && b.sluisdeuren()[1].groen == a.sluisdeuren()[1].groen && !b.sluisdeuren()[1].groen, "de sluis gaat ook bij Bram dicht");
	loop(45.0);
	kijk(b.sluisdeuren()[0].groen && std::fabs(b.waterhoogte(-827.0, 127.6) - a.waterhoogte(-827.0, 127.6)) < 0.01, "en het water staat er bij allebei even hoog, " + std::to_string(b.waterhoogte(-827.0, 127.6)) + " m");
	// Bram gaat weg en laat de RIB ergens achter; de beheerder haalt hem terug
	b.neem_motorboot(0);
	loop(6.0, {}, gas);
	const bool mocht = huis.spellen[0]->naar_huis(0);
	b.sluit_samen();
	loop(1.0);
	const double weg = ver(a.motorboten()[0].boot.plek, thuis);
	const bool lukt = huis.spellen[0]->naar_huis(0);
	loop(1.0);
	const double terug = ver(a.motorboten()[0].boot.plek, thuis);
	kijk(!mocht && lukt && weg > 5.0 && terug < 1.0, "de beheerder legt de RIB terug, maar niet terwijl Bram erin vaart: van " + std::to_string(weg) + " m naar " + std::to_string(terug) + " m");
}

void race() {
	kijk(a.in_les() && b.in_les(), "allebei achter de startlijn");
	const std::string t = tekst(a);
	kijk(t.find("Blijf achter de startlijn") != std::string::npos && t.find("Bram") != std::string::npos, "de stand staat in beeld");
	Invoer in;
	in.automaat = true;
	in.koers_doel = 280.0;
	loop(22.0);
	kijk(tekst(a).find("0:0") != std::string::npos && tekst(b).find("Start!") != std::string::npos, "na het aftellen gaat de toeter");
	loop(20.0, in, in);
	const net::Wedloop* w = huis.spellen[0]->wedstrijd();
	kijk(w && w->fase == net::Wedloop::BEZIG && w->vaarders.size() == 2, "de server weet dat ze varen");
	huis.spellen[0]->wens({net::Wens::RACE_OPNIEUW, 0, 0, 0, 0});
	loop(1.0);
	kijk(ver(a.boot().plek, b.boot().plek) > 6.0 && ver(a.boot().plek, b.boot().plek) < 20.0 && tekst(a).find("Blijf achter") != std::string::npos, "een nieuwe ronde: weer in het startvak");
}
}

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	const std::string spel = argv[1];
	const bool is_race = argc > 2 && std::string(argv[2]) == "race";
	for (VletSpel* s : {&a, &b}) {
		const std::string fout = s->laad([&](const char* n) { return lees_los(spel, n); });
		if (!fout.empty()) return std::printf("[FOUT] %s\n", fout.c_str()), 1;
		s->samen_klok([] { return nu; });
	}
	begin(is_race);
	if (mis == 0) is_race ? race() : vrij();
	const Punt hier = a.boot().plek;
	a.sluit_samen();
	loop(2.0);
	kijk(!a.samen() && b.anderen().empty() && (is_race || ver(hier, a.boot().plek) < 12.0), "Anna gaat weg en vaart alleen verder");
	huis.stop();
	kijk(tot(3.0, [] { return !b.samen(); }), "de server stopt: Bram vaart ook alleen verder");
	std::printf("samen: %d fout\n", mis);
	return mis != 0;
}
