// Samen zeilen: iedereen ziet dezelfde sloepen. De eerste speler rekent ze uit; gaat die weg, dan gaat de volgende ermee verder.
//   test_samen_sloepen <map van het spel> varen|sluis
#include <algorithm>
#include <memory>
#include <string>
#include <vector>

#define private public
#include "vlet_spel.h"
#include "samen.h"
#include "sloepen.h"
#undef private
#include "test_samen.h"

namespace {
constexpr int POORT_HIER = 48986;
constexpr double DT = 1.0 / 60.0;
VletSpel c;
std::vector<VletSpel*> alle{&a, &b, &c};
using Sloepen = VletSpel::Binnen::Sloepen;

Sloepen& bij(VletSpel& s) { return *s.b->sloepen; }
double sprong = 0.0;      // m die een sloep in een rekenstap verschoof, bij wie hem alleen volgt
template <class F> bool wacht(double s, F&& klaar) {
	for (int i = 0; i < static_cast<int>(s * 60.0); i++) {
		nu += DT;
		huis.verder(nu);
		for (VletSpel* q : alle) q->verder(DT, {});
		for (VletSpel* q : alle) for (const Sloepen::Sloep& w : bij(*q).lijst) sprong = std::fmax(sprong, w.nu.plek.distance_to(w.vorig.plek));
		if (klaar()) return true;
	}
	return false;
}
double naast(VletSpel& p, VletSpel& q) {
	const auto &x = bij(p).lijst, &y = bij(q).lijst;
	if (x.size() != y.size() || x.empty()) return 999.0;
	return x[0].nu.plek.distance_to(y[0].nu.plek);
}
}

int main(int n, char** w) {
	if (n < 3) return 2;
	const std::string map = w[1];
	const bool sluis = std::string(w[2]) == "sluis";
	const int poort = POORT_HIER + sluis;
	for (VletSpel* s : alle) {
		const std::string fout = s->laad([&](const char* k) { return lees_los(map, k); }, 0);
		if (!fout.empty()) kijk(false, fout);
		s->samen_klok([] { return nu; });
		s->laat_rondvaren(true);
		bij(*s).volgende = 1e9;
	}
	net::Instellingen i;
	i.naam = "Sloepen";
	i.spelversie = net::SPELVERSIE;
	i.poort = poort;
	i.wind = {2.0, 225.0};
	i.boten = a.vloot().aantal;
	kijk(huis.begin(i, false, nu), "de server draait");
	const char* const NAAM[] = {"Anna", "Bram", "Cas"};
	for (int k = 0; k < 3; k++) {
		alle[k]->zet_samen_keuze(std::string("0 4 5 0 1 0 60 ") + NAAM[k]);
		alle[k]->samen_verder("127.0.0.1," + std::to_string(poort) + ",");
		wacht(4.0, [&] { return alle[k]->samen(); });
	}
	wacht(2.0, [] { return false; });
	kijk(a.samen() && b.samen() && c.samen(), "alle drie binnen");
	kijk(bij(a).reken_ik() && !bij(b).reken_ik() && !bij(c).reken_ik(), "alleen Anna rekent de sloepen uit");
	for (VletSpel* s : alle) bij(*s).volgende = 1e9;

	if (sluis) {
		const auto weg = bij(a).weg(1);
		bij(a).zet(1, weg->sluis[0].wacht - 12.0);
		double verst = 0.0, deur = 0.0;
		bool ligt = false;
		const bool door = wacht(420.0, [&] {
			if (bij(a).lijst[0].m > weg->sluis[0].wacht && naast(a, b) < 900.0) verst = std::fmax(verst, naast(a, b));
			ligt = ligt || (!bij(b).lijst.empty() && bij(b).lijst[0].fase == Sloepen::LIGT);
			const auto &p = a.b->plas.route->sluizen, &q = b.b->plas.route->sluizen;
			for (int k = 0; k < 2; k++) deur = std::fmax(deur, std::fabs(p.deur_open(0, k, a.b->env.sim_time) - q.deur_open(0, k, b.b->env.sim_time)));
			return bij(b).lijst.size() && bij(b).lijst[0].sluis == 1;
		});
		kijk(door && ligt, "Bram ziet hem wachten, in de kolk liggen en eruit varen");
		kijk(verst < 0.4, "in de sluis ligt hij bij allebei op dezelfde plek (m ernaast): " + std::to_string(verst));
		kijk(deur < 0.1, "de deuren staan bij allebei gelijk (deel): " + std::to_string(deur));
		kijk(sprong < 0.08, "nergens een sprong (m per stap): " + std::to_string(sprong));
		return mis > 0;
	}
	// Bram vaart vlakbij, dus de mensen aan boord roepen naar hem
	bij(a).zet(0, 2300.0);
	const Vector2 p = bij(a).lijst[0].nu.plek, r = bij(a).lijst[0].boeg();
	const Vector2 daar = p + r * 40.0 + Vector2(-r.y, r.x) * 10.0;
	b.zet_start(getal(daar.x), getal(daar.y), 0.0);
	double verst = 0.0;
	int zinnen = 0, gelijk = 0, t = 0;
	wacht(60.0, [&] {
		if (++t > 60) verst = std::fmax(verst, std::fmax(naast(a, b), naast(a, c)));
		if (bij(a).lijst.empty() || bij(b).lijst.empty() || bij(a).lijst[0].praat.zegt().empty()) return false;
		zinnen++;
		gelijk += bij(a).lijst[0].praat.zegt() == bij(b).lijst[0].praat.zegt();
		return false;
	});
	kijk(verst < 0.5, "Bram en Cas zien hem waar Anna hem uitrekent (m ernaast): " + std::to_string(verst));
	kijk(zinnen > 200 && gelijk > zinnen * 9 / 10, "ze horen dezelfde zinnen (beelden met een zin, en gelijk): " + std::to_string(zinnen) + ", " + std::to_string(gelijk));
	kijk(sprong < 0.08, "nergens een sprong (m per stap): " + std::to_string(sprong));

	// Cas doet alsof hij de sloepen uitrekent
	net::SloepenStaat vals;
	vals.t = c.b->samen->klant.klok(nu);
	vals.lijst.push_back({9, 0, 0, 0, 100.0, 0.0, 0.0, 0.0});
	c.b->samen->klant.sloepen_uit(vals);
	wacht(0.5, [] { return false; });
	kijk(bij(b).lijst.size() == 1 && bij(b).lijst[0].nr != 9, "een ander dan Anna kan ze niet verzetten");

	// Anna hangt op
	const Vector2 was = bij(b).lijst[0].nu.plek;
	const double m = bij(b).lijst[0].m;
	sprong = 0.0;
	a.sluit_samen();
	bij(a).lijst.clear();
	alle = {&b, &c};
	wacht(2.0, [] { return false; });
	kijk(bij(b).reken_ik() && bij(b).lijst.size() == 1 && bij(b).lijst[0].nu.plek.distance_to(was) < 6.0, "Anna gaat weg: Bram gaat verder met dezelfde sloep");
	bij(b).volgende = 1e9;
	verst = 0.0;
	wacht(25.0, [&] { verst = std::fmax(verst, naast(b, c)); return false; });
	kijk(verst < 0.5 && bij(b).lijst[0].m > m + 15.0, "hij vaart door, en Cas ziet hem bij Bram (m ernaast): " + std::to_string(verst));
	kijk(sprong < 0.08, "ook bij het overnemen geen sprong (m per stap): " + std::to_string(sprong));
	bij(b).lijst.clear();
	wacht(1.0, [] { return false; });
	kijk(bij(c).lijst.empty(), "is hij bij Bram weg, dan ook bij Cas");
	return mis > 0;
}
