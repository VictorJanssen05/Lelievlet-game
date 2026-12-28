// Samen zeilen als er halverwege iemand weggaat of binnenkomt: de baas van een wedstrijd op de server, en iemand die bij een ponton oefent.
//   test_samen_halfweg <map van het spel> [race|ponton]
#include <chrono>
#include <thread>

#include "test_samen_velen.h"

namespace {
velen::Proef w;
using namespace vletspel;
constexpr int ANNA = 0, BRAM = 1, CAS = 2;
const std::string SLEUTEL = "sleutel-van-anna-1234";

VletSpel& s(int i) { return *w.p[static_cast<size_t>(i)].s; }
bool staat(int i, const std::string& zin) {
	std::string alles;
	for (const MeterDing& d : s(i).scherm(1920, 0.0, {}, false, 1, 0)) alles += d.tekst + " ";
	return alles.find(zin) != std::string::npos;
}
const net::Speler* speler(const std::string& naam) {
	for (const net::Speler& p : w.huis.spellen[0]->spelers) if (p.naam == naam) return &p;
	return nullptr;
}
bool baas(const std::string& naam) { return speler(naam) && speler(naam)->beheerder; }
void mee(int i, const std::string& sleutel = "") { s(i).samen_verder("127.0.0.1," + std::to_string(w.poort) + "," + sleutel); }

void race() {
	const auto stand = [] { return *w.huis.spellen[0]->wedstrijd(); };
	w.huis.spellen[0]->wens({net::Wens::RACE_KEUS, 0, 20.0, 1.0, 0});      // de baas drukt op start
	mee(ANNA, SLEUTEL);
	w.tot(4.0, [] { return s(ANNA).samen(); });
	mee(BRAM);
	w.tot(4.0, [] { return s(BRAM).samen(); });
	w.loop(1.0);
	s(ANNA).sluit_scherm();
	w.kijk(baas("Anna") && !baas("Bram") && staat(BRAM, "Wacht op de start"), "Anna is de baas, Bram wacht op haar");
	s(ANNA).sluit_samen();
	w.loop(1.5);
	w.kijk(baas("Bram") && staat(BRAM, "Start de wedstrijd"), "Anna gaat weg: Bram kan de wedstrijd starten");
	mee(ANNA, SLEUTEL);
	w.tot(4.0, [] { return s(ANNA).samen(); });
	w.loop(1.0);
	w.kijk(baas("Anna") && !baas("Bram"), "ze komt terug en is weer de baas");
	for (int i : {ANNA, BRAM}) s(i).sluit_scherm();
	w.huis.spellen[0]->wens({net::Wens::RACE_START, 0, 0.0, 0.0, 0});
	w.tot(25.0, [&] { return stand().fase == net::Wedloop::BEZIG; });
	w.loop(net::WedloopLeider::NAKOMER + 2.0);
	mee(CAS);
	w.tot(4.0, [] { return s(CAS).samen(); });
	w.loop(8.0);
	w.kijk(stand().vaarders.size() == 2 && staat(CAS, "Je kijkt mee") && !staat(BRAM, "Je kijkt mee"), "Cas is te laat en ziet dat hij meekijkt");
	s(ANNA).sluit_samen();
	s(BRAM).sluit_samen();
	w.loop(2.0);
	w.kijk(stand().fase == net::Wedloop::WACHT && stand().vaarders.size() == 1 && baas("Cas") && staat(CAS, "Start de wedstrijd"), "de anderen gaan weg: Cas kan meteen zelf een ronde starten");
}

void ponton() {
	for (int i : {ANNA, BRAM}) w.doe_mee(w.p[static_cast<size_t>(i)], i == BRAM ? w.poort + 1 : 0);
	w.tot(4.0, [] { return s(ANNA).samen() && s(BRAM).samen(); });
	const Punt p = s(ANNA).pontons()[0].plek, langs = s(ANNA).pontons()[0].x, weg = s(ANNA).pontons()[0].z;
	for (int i : {ANNA, BRAM}) {
		const double kant = i == ANNA ? -12.0 : 12.0;
		s(i).zet_start(p.x + weg.x * 30.0 + langs.x * kant, p.z + weg.z * 30.0 + langs.z * kant, 0.0);
		w.p[static_cast<size_t>(i)].in.hijs_groot = w.p[static_cast<size_t>(i)].in.hijs_fok = true;
	}
	w.loop(1.0);
	s(ANNA).begin_oefening(0, "hogerwal", false);
	w.loop(0.5);
	s(BRAM).begin_oefening(0, "opschieter", false);
	w.loop(0.5);
	w.kijk(staat(ANNA, "Volgorde: jij, Bram") && staat(BRAM, "Volgorde: Anna, jij"), "ze oefenen om de beurt");
	w.p[BRAM].net->weg = true;
	const double echt = net::seconden();
	while (net::seconden() - echt < 45.0 && !s(BRAM).anderen().empty()) {      // zijn spel merkt het pas na tien echte seconden; reken intussen rustig, anders drijven ze van het ponton weg
		std::this_thread::sleep_for(std::chrono::milliseconds(50));
		w.loop(0.1);
	}
	w.kijk(s(BRAM).anderen().empty() && s(BRAM).oefent() && !staat(BRAM, "Volgorde"), "de wifi van Bram valt weg: hij oefent alleen door");
	w.p[BRAM].net->weg = false;
	w.tot(20.0, [] { return s(BRAM).anderen().size() == 1; });
	w.loop(1.5);
	// begon Anna ondertussen aan een nieuwe ronde, dan sloot zij achteraan
	const bool anna_eerst = staat(ANNA, "Volgorde: jij, Bram") && staat(BRAM, "Volgorde: Anna, jij"), bram_eerst = staat(ANNA, "Volgorde: Bram, jij") && staat(BRAM, "Volgorde: jij, Anna");
	w.kijk(anna_eerst || bram_eerst, std::string("hij is terug en staat weer in de rij") + (bram_eerst ? ", voor Anna" : ""));
	s(ANNA).sluit_samen();
	w.loop(1.0);
	w.kijk(s(BRAM).oefent() && !staat(BRAM, "Volgorde") && !staat(BRAM, "is aan de beurt"), "Anna gaat weg: Bram hoeft niet meer te wachten");
}
}

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IOLBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	const bool bij_ponton = argc > 2 && std::string(argv[2]) == "ponton";
	w.kijk(w.open(48985, !bij_ponton), "de server is open");
	w.huis.spellen[0]->inst.sleutel = SLEUTEL;
	w.huis.spellen[0]->inst.gebied = bij_ponton ? 1 : 0;
	for (const char* n : {"Anna", "Bram", "Cas"}) if (!bij_ponton || w.p.size() < 2) w.erbij(n, bij_ponton ? 1 : 0);
	bij_ponton ? ponton() : race();
	w.p.clear();
	std::printf("samen halverwege: %d fout\n", w.mis);
	return w.mis != 0;
}
