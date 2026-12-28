// Samen zeilen met acht spelers op slechte wifi: berichten komen laat, door elkaar of niet aan, en af en toe hapert alles even.
//   test_samen_wifi <map van het spel> [vrij|race]
#include "test_samen_velen.h"

#include <algorithm>

#include "../route/sluizen.h"

using namespace velen;

namespace {
constexpr double KWIJT = 0.05, TRAAG = 0.045, HAPERT = 0.35;      // deel, s enkele reis, en s elke vijf seconden

/// Hoe schokkerig iets beweegt: hoeveel een stap in een beeld verschilt van de vorige stap.
struct Schok {
	Punt p[2];
	int n = 0;
	std::vector<double> alle;
	void kijk(const Punt& q) {
		if (n++ > 1) alle.push_back(std::hypot(q.x - 2.0 * p[0].x + p[1].x, q.z - 2.0 * p[0].z + p[1].z));
		p[1] = p[0];
		p[0] = q;
	}
	double deel(double f) {
		if (alle.empty()) return 1e9;
		std::sort(alle.begin(), alle.end());
		return alle[static_cast<size_t>(f * static_cast<double>(alle.size() - 1))];
	}
};

void meedoen() {
	for (int i = 0; i < ALLEN; i++) {
		w.doe_mee(w.p[static_cast<size_t>(i)], 49011 + i, KWIJT, TRAAG);
		w.p[static_cast<size_t>(i)].net->hapert = HAPERT;
	}
	const bool er = w.tot(12.0, [] { for (int i = 0; i < ALLEN; i++) if (!s(i).samen() || s(i).anderen().size() < 7) return false; return true; });
	w.kijk(er, "acht spelers doen mee over slechte wifi");
}

void vloeiend() {
	for (int i = 0; i < ALLEN; i++) {
		in(i).automaat = true;
		in(i).koers_doel = 100.0 + 12.0 * i;
	}
	s(GUUS).leg_motorboot(0, -489.0, 33.0, 180.0);      // in open water: uit de haven raakt hij soms een steiger of de oever, en dan schokt hij echt
	in(GUUS).gas = 1.0;
	in(GUUS).roer = 0.4;
	w.loop(10.0);
	Schok boten, rib, eigen;
	std::vector<Schok> per(ALLEN);
	double klok = 0.0, traagst = 1e9;
	w.tot(20.0, [&] {
		for (int k = 1; k < ALLEN; k++) if (const AndereBoot* b = k == GUUS ? nullptr : w.boot(ANNA, NAMEN[k])) per[k].kijk(b->boot.plek);
		rib.kijk(s(ANNA).motorboten()[0].boot.plek);
		eigen.kijk(s(GUUS).vaartuig().plek);
		traagst = std::fmin(traagst, s(GUUS).meters().vaart_kn);
		for (int k = 1; k < ALLEN; k++) klok = std::fmax(klok, std::fabs(s(k).tijd() - s(ANNA).tijd()));
		return false;
	});
	for (Schok& q : per) boten.alle.insert(boten.alle.end(), q.alle.begin(), q.alle.end());
	w.kijk(klok < 0.05, "de klokken schelen hooguit " + getal(klok * 1000.0) + " ms");
	w.kijk(boten.deel(1.0) < 0.04, "zes vletten varen vloeiend: hooguit " + getal(boten.deel(1.0) * 100.0) + " cm schok in een beeld, meestal onder " + getal(boten.deel(0.99) * 100.0));
	w.kijk(traagst > 15.0, "de RIB vaart nergens tegenaan, minstens " + getal(traagst) + " kn");
	w.kijk(rib.deel(1.0) < 0.10, "de RIB ook, " + getal(s(GUUS).meters().vaart_kn) + " kn: hooguit " + getal(rib.deel(1.0) * 100.0) + " cm, meestal onder " + getal(rib.deel(0.99) * 100.0) + "; bij Guus zelf " + getal(eigen.deel(1.0) * 100.0));
	for (int i = 0; i < ALLEN; i++) in(i) = {};
}

/// Eva stuurt de Thor met Daans vlet erachter; Daan staat aan dek. Zijn vlet hangt bij hemzelf aan de boot zoals die over het net binnenkomt.
void slepen() {
	in(DAAN).hijs_groot = in(DAAN).hijs_fok = true;
	w.loop(15.0);
	s(DAAN).neem_sleper(THOR);
	w.loop(0.6);
	in(DAAN).gas = 0.6;
	w.tot(6.0, [] { return !s(DAAN).meters().motor_vast; });
	in(DAAN).vastmaken = true;
	w.loop(0.3);
	in(DAAN).gas = 0.0;
	in(DAAN).in_uit = true;
	w.loop(1.5);
	const Houding h = s(DAAN).motorboten()[THOR].boot;
	s(EVA).leg_motorboot(THOR, h.plek.x, h.plek.z, std::atan2(h.x.x, -h.x.z) * 180.0 / 3.14159265);
	w.loop(1.5);
	w.kijk(s(EVA).meters().motor_soort == "thor", "Eva neemt het stuur van de Thor over");
	in(EVA).gas = 0.6;
	w.loop(10.0);
	Schok vlet, dek;
	double lijn = 0.0;
	w.tot(20.0, [&] {
		const Houding& thor = s(DAAN).motorboten()[THOR].boot;
		vlet.kijk(s(DAAN).boot().plek);
		if (const AndereLoper* l = w.loper(ANNA, "Daan")) dek.kijk(in_boot(s(ANNA).motorboten()[THOR].boot, l->plek));
		lijn = std::fmax(lijn, ver(s(DAAN).boot().plek, thor.plek));
		return false;
	});
	w.kijk(!s(DAAN).meters().sleper.empty() && lijn < 16.0, "de sleep houdt, hooguit " + getal(lijn) + " m erachter");
	w.kijk(vlet.deel(1.0) < 0.03, "de vlet aan de lijn rukt niet, hooguit " + getal(vlet.deel(1.0) * 100.0) + " cm in een beeld");
	w.kijk(dek.n > 1000 && dek.deel(1.0) < 0.02, "Daan staat bij Anna stil aan dek, " + getal(dek.deel(1.0) * 100.0) + " cm");
	in(EVA) = {};
}

/// Drie keer drukt iemand op de knop, twee keer met zijn tweeen tegelijk; iedereen ziet steeds dezelfde deuren en hetzelfde water.
void sluis() {
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(w.map, "route.json"))["sluizen"]);
	const route::Sluis& sl = kaart.lijst[0];
	const double koers = std::atan2(zeil::getal(sl.r.x), -zeil::getal(sl.r.y)) * 180.0 / 3.14159265;
	in(BRAM).hijs_groot = in(BRAM).hijs_fok = in(FINN).hijs_groot = in(FINN).hijs_fok = true;
	w.loop(6.0);
	for (const int i : {BRAM, FINN}) {
		const zeil::Vector2 p = sl.a + sl.r * (sl.lang * 0.5 + (i == BRAM ? -4.0 : 4.0));
		s(i).zet_start(p.x, p.y, koers);
	}
	w.loop(0.5);
	in(BRAM).vastmaken = in(FINN).vastmaken = true;      // landvasten om een bolder, anders drijven ze eruit
	w.loop(1.0);
	double water = 0.0, rust = 0.0;
	int keer = 0;
	for (int ronde = 0; ronde < 3; ronde++) {
		const bool was = s(BRAM).sluisdeuren()[0].groen;
		in(BRAM).sluis = true;
		in(FINN).sluis = ronde > 0;
		w.loop(1.0);
		w.tot(44.0, [&] {
			for (int i = 0; i < ALLEN; i++) water = std::fmax(water, std::fabs(s(i).sluisdeuren()[0].kolk - s(BRAM).sluisdeuren()[0].kolk));
			return false;
		});
		keer += s(FINN).sluisdeuren()[0].groen != was && s(BRAM).sluisdeuren()[0].groen != was;
		rust = std::fmax(rust, std::fabs(s(BRAM).boot().plek.y - s(FINN).boot().plek.y));
	}
	w.kijk(keer == 3, "drie keer schutten lukt, ook als er twee tegelijk drukken (" + std::to_string(keer) + ")");
	w.kijk(water < 0.02 && rust < 0.2, "het water staat bij iedereen even hoog, hooguit " + getal(water * 100.0) + " cm verschil, en de twee boten ook, " + getal(rust * 100.0) + " cm");
}

void race() {
	const auto stand = [] { return *w.huis.spellen[0]->wedstrijd(); };
	w.huis.spellen[0]->wens({net::Wens::RACE_START, 0, 0.0, 0.0, 0});
	for (int i = 0; i < ALLEN; i++) {
		in(i).automaat = true;
		in(i).koers_doel = 285.0 + 5.0 * i;
	}
	double eerst = 1e9, laatst = 0.0;
	std::vector<bool> ging(ALLEN);
	w.tot(24.0, [&] {
		for (int i = 0; i < ALLEN; i++) {
			if (ging[i] || !s(i).meters().toeter) continue;
			ging[i] = true;
			eerst = std::fmin(eerst, w.nu);
			laatst = std::fmax(laatst, w.nu);
		}
		return false;
	});
	w.kijk(std::count(ging.begin(), ging.end(), true) == ALLEN && laatst - eerst < 0.1, "de toeter gaat bij alle acht tegelijk, " + getal((laatst - eerst) * 1000.0) + " ms verschil");
	w.loop(10.0);
	w.kijk(stand().fase == net::Wedloop::BEZIG && stand().vaarders.size() == 8, "alle acht varen de wedstrijd");
}
}

int main(int argc, char** argv) {
	std::setvbuf(stdout, nullptr, _IONBF, 0);
	if (argc < 2) return 1;
	w.map = argv[1];
	const bool is_race = argc > 2 && std::string(argv[2]) == "race";
	w.kijk(w.open(49010, is_race), "de server is open");
	for (const char* n : NAMEN) w.erbij(n);
	meedoen();
	if (is_race) race();
	else {
		vloeiend();
		slepen();
		sluis();
	}
	w.p.clear();
	std::printf("samen op slechte wifi: %d fout\n", w.mis);
	return w.mis != 0;
}
