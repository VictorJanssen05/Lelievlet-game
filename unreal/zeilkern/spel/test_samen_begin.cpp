// Een spel met vrienden vinden, erin gaan en zelf openen, en vooral wat je ziet als dat niet lukt.
//   test_samen_begin <map van het spel> [map voor plaatjes van elk scherm, als svg]
#include <chrono>
#include <thread>

#include "../../gereedschap/svg.h"
#include "../net/klant.h"
#include "test_samen.h"

namespace {
std::string svg_map;

void teken(const std::string& naam) {
	if (svg_map.empty()) return;
	std::FILE* f = std::fopen((svg_map + "/samen_" + naam + ".svg").c_str(), "w");
	schrijf_svg(f, a.scherm(1920, 0.0, {}, false, 1, 0));
	std::fclose(f);
}
bool staat(const std::string& zin) {      // een zin kan over meer regels lopen
	return tekst(a).find(zin) != std::string::npos;
}
bool open(int poort, const std::string& versie = net::SPELVERSIE, int hooguit = net::MAX_SPELERS) {
	net::Instellingen i;
	i.naam = "Spel van Bram";
	i.spelversie = versie;
	i.poort = poort;
	i.hooguit = hooguit;
	i.wind = {4.0, 225.0};
	return huis.begin(i, true, nu);
}
void adres(VletSpel& s, const std::string& t) {
	klik(s, "Meedoen op een adres");
	typ(s, t);
}
void opnieuw() {
	a.sluit_samen();
	b.sluit_samen();
	loop(0.5);
	huis.stop();
	a.sluit_scherm();
	a.open_samen();
}

void lege_lijst() {
	a.open_samen();
	klik(a, "Je naam");
	typ(a, "Anna");
	kijk(staat("Spellen zoeken"), "eerst zoekt hij");
	loop(6.0);
	kijk(staat("Er is nog geen spel") || staat("lijkt niet op een wifi"), "geen spel: er staat hoe je samen begint");
	teken("leeg");
}

void verkeerd_adres() {
	adres(a, "hallo");
	kijk(staat("Dat adres klopt niet") && staat("hallo"), "een woord is geen adres, en wat je typte blijft staan");
	teken("adres");
	klik(a, "hallo");
	SchermInvoer in;
	in.wis = 5;
	a.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
	typ(a, "127.0.0.300");
	kijk(staat("Dat adres klopt niet"), "een getal boven 255 kan niet");
	a.sluit_scherm();
}

void geen_antwoord() {
	adres(a, "127.0.0.1:48977");
	kijk(staat("We zoeken het spel op"), "tijdens het wachten staat er wat er gebeurt");
	teken("wachten");
	kijk(tot(12.0, [] { return staat("Meedoen lukt niet"); }) && staat("geen antwoord"), "niemand thuis: dat staat er, met wat je kunt nakijken");
	teken("mislukt");
	klik(a, "Adres verbeteren");
	typ(a, "");
	kijk(tot(12.0, [] { return staat("Meedoen lukt niet"); }), "het adres staat er nog, met Enter probeer je het weer");
	kijk(open(48977), "nu gaat het spel open");
	klik(a, "Nog eens proberen");
	kijk(tot(4.0, [] { return a.samen(); }) && !a.scherm_open(), "nog eens proberen: Anna doet mee");
}

void geweigerd() {
	opnieuw();
	kijk(open(48978, net::SPELVERSIE, 1), "een spel voor een speler");
	b.open_samen();
	adres(b, "127.0.0.1:48978");
	kijk(tot(4.0, [] { return b.samen(); }), "Bram zit erin");
	adres(a, "127.0.0.1:48978");
	kijk(tot(4.0, [] { return staat("Dit spel is vol"); }) && !staat("Kijk dit na"), "vol: dat staat er, zonder tips over de wifi");
	teken("vol");
	for (const auto& [versie, zin] : {std::pair{"999", "Jij hebt een oudere"}, {"0", "draait op een oudere versie"}}) {
		opnieuw();
		open(48979, versie);
		adres(a, "127.0.0.1:48979");
		kijk(tot(4.0, [&] { return staat(zin); }), std::string("andere versie: ") + zin);
	}
}

void uit_de_lijst() {
	opnieuw();
	kijk(open(net::POORT), "een spel op de wifi");
	kijk(tot(2.5, [] { return staat("Spel van Bram"); }), "het komt vanzelf in de lijst");
	teken("lijst");
	SchermInvoer in;
	in.ok = true;
	a.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
	kijk(tot(4.0, [] { return a.samen(); }), "een keer op de knop: Anna zit in het spel van Bram");
	a.open_samen();
	kijk(staat("Spel van Bram") && staat("Anna"), "in het spel zie je wie er meedoet");
	teken("binnen");
}

/// Een spel van een andere versie kun je niet in, maar je moet wel weten dat het er is.
void andere_versie() {
	opnieuw();
	net::Roeper ander;
	kijk(ander.open(net::ZOEK_POORTEN[0]), "iemand met een nieuwere versie op de wifi");
	kijk(tot(3.0, [&] {
		net::Roeper::Post p;
		while (ander.haal(p)) ander.stuur(p.ip, p.poort, "LELIEVLET-U999\t!\t1\t0\tdoos\nwat er in een nieuwe versie staat");
		return staat("Jij hebt een oudere");
	}), "de lijst zegt dat er een spel is en wie er moet bijwerken");
	teken("andere_versie");
	ander.sluit();
	loop(6.0);
	kijk(!staat("Jij hebt een oudere"), "is dat spel weg, dan die regel ook");
	open(net::POORT);
	ander.open(0);
	std::string vraag = "LELIEVLET-U1\t?\t7\t";
	vraag.resize(600, '.');
	int versie = 0;
	for (int i = 0; i < 100 && versie == 0; i++) {
		if (i % 20 == 0) for (const int p : net::ZOEK_POORTEN) ander.stuur("127.0.0.1", p, vraag);
		loop(0.05);
		net::Roeper::Post p;
		if (ander.haal(p)) versie = net::briefje_versie(p.tekst);
	}
	kijk(versie == net::VERSIE, "wie een oude versie heeft krijgt ook antwoord");
}

/// Binnenkomen als de toeter al ging: een minuut lang mag je nog mee, daarna wacht je op de volgende ronde.
void late_wedstrijd() {
	opnieuw();
	net::Instellingen i;
	i.naam = "Race van Bram";
	i.spelversie = net::SPELVERSIE;
	i.race = true;
	i.wind = {4.0, 225.0};
	i.keus.zelf_start = false;
	i.keus.aftellen = 10;
	kijk(huis.begin(i, true, nu), "een wedstrijd");
	const std::string hier = "127.0.0.1:" + std::to_string(net::POORT);
	b.open_samen();
	adres(b, hier);
	loop(5.0);
	kijk(staat("Race van Bram") && staat("Wedstrijd,"), "in de lijst staat een wedstrijd");
	kijk(tot(12.0, [] { return staat("Wedstrijd is bezig"); }), "na de toeter staat er dat hij bezig is");
	loop(5.0);
	adres(a, hier);
	kijk(tot(4.0, [] { return staat("De start is al geweest"); }), "iets te laat: vaar snel over de startlijn");
	a.sluit_samen();
	loop(65.0);
	a.open_samen();
	adres(a, hier);
	kijk(tot(4.0, [] { return staat("Deze wedstrijd is al bezig"); }), "veel te laat: bij de volgende ronde doe je mee");
	huis.spellen[0]->wens({net::Wens::RACE_OPNIEUW, 0, 0, 0, 0});
	loop(1.0);
	kijk(huis.spellen[0]->wedstrijd()->vaarders.size() == 2 && !staat("Deze wedstrijd is al bezig"), "de volgende ronde doet Anna mee");
}

/// Anna opent zelf een spel en Bram doet mee: stopt zij, dan krijgt ze eerst een vraag, en Bram ziet wie er stopte. Bram is hier alleen de
/// verbinding, want een programma kan maar een spel openzetten. Haar spel draait op de echte klok, daarom wachten we ook echt.
void stoppen() {
	opnieuw();
	net::Klant bram;
	const auto echt = [&](double s, const auto& klaar) {
		for (int i = 0; i < s * 60; i++) {
			loop(1.0 / 60.0);
			bram.verder(net::seconden());
			if (klaar()) return true;
			std::this_thread::sleep_for(std::chrono::milliseconds(16));
		}
		return false;
	};
	a.samen_klok([] { return net::seconden(); });
	a.sluit_scherm();
	a.open_samen();
	klik(a, "Zelf een spel openen");
	klik(a, "Openen en varen");
	kijk(echt(4.0, [] { return a.samen(); }), "Anna opent zelf een spel");
	net::Hallo h;
	h.spelversie = net::SPELVERSIE;
	h.naam = "Bram";
	h.boot = 1;
	bram.verbind("127.0.0.1", net::POORT, h, net::seconden());
	kijk(echt(4.0, [&] { return bram.stand == net::Klant::BINNEN && bram.spelers.size() == 2; }), "Bram doet mee");
	echt(0.5, [] { return false; });
	a.open_samen();
	klik(a, "Uit dit spel");
	kijk(a.samen() && staat("ook voor Bram"), "Anna ziet dat het ook voor Bram stopt");
	teken("stoppen");
	klik(a, "Blijven varen");
	kijk(a.samen() && !a.scherm_open(), "ze kan blijven varen");
	a.open_lessen();
	kijk(a.samen() && staat("ook voor Bram"), "ook als ze de lessen kiest komt eerst die vraag");
	klik(a, "Stoppen voor iedereen");
	kijk(a.scherm_open() && !staat("Zelf een spel openen"), "daarna gaan de lessen open");
	a.sluit_scherm();
	kijk(!a.samen() && echt(3.0, [&] { return bram.stand == net::Klant::UIT; }) && bram.waarom.rfind("Anna is gestopt met dit spel", 0) == 0, "Bram ziet: " + bram.waarom);
	a.samen_klok([] { return nu; });

	opnieuw();
	open(net::POORT);
	b.open_samen();
	adres(b, "127.0.0.1:" + std::to_string(net::POORT));
	tot(4.0, [] { return b.samen(); });
	loop(1.0);
	huis.stop();
	std::string bericht;
	tot(3.0, [&] {
		if (!b.samen() && bericht.empty()) bericht = b.meters().bericht;
		return !bericht.empty();
	});
	kijk(bericht.find("is gestopt met dit spel") != std::string::npos, "en dat staat in beeld terwijl je verder vaart: " + bericht);
}

/// Alle poorten zijn bezet, dus zelf openen kan niet.
void zelf_openen() {
	opnieuw();
	open(net::POORT);
	for (int k = 0; k < net::KAMERS; k++) huis.open_kamer(huis.spellen[0]->inst, nu);
	klik(a, "Zelf een spel openen");
	klik(a, "Openen en varen");
	kijk(staat("Openen lukt niet") && staat("Nog eens proberen"), "zelf openen lukt niet: " + std::to_string(huis.spellen.size()) + " spellen bezetten de poorten");
	teken("openen_mislukt");
	klik(a, "Naar alle spellen");
	kijk(staat("Samen zeilen"), "terug naar de lijst");
}
}

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	const std::string spel = argv[1];
	if (argc > 2) svg_map = argv[2];
	for (VletSpel* s : {&a, &b}) {
		const std::string fout = s->laad([&](const char* n) { return lees_los(spel, n); });
		if (!fout.empty()) return std::printf("[FOUT] %s\n", fout.c_str()), 1;
		s->samen_klok([] { return nu; });
	}
	lege_lijst();
	verkeerd_adres();
	a.open_samen();
	geen_antwoord();
	geweigerd();
	uit_de_lijst();
	andere_versie();
	late_wedstrijd();
	stoppen();
	zelf_openen();
	a.sluit_samen();
	b.sluit_samen();
	huis.stop();
	std::printf("samen beginnen: %d fout\n", mis);
	return mis != 0;
}
