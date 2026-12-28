// Een spel met vrienden vinden, erin gaan en zelf openen, en vooral wat je ziet als dat niet lukt.
//   test_samen_begin <map van het spel> [map voor plaatjes van elk scherm, als svg]
#include "../../gereedschap/svg.h"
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
	zelf_openen();
	a.sluit_samen();
	b.sluit_samen();
	huis.stop();
	std::printf("samen beginnen: %d fout\n", mis);
	return mis != 0;
}
