// Samen zeilen: Anna gooit een bamischijf van het balkon. Bram en Casper (op slechte wifi) zien hem in haar hand, zien hem vliegen en krijgen
// dezelfde vlek; Daan komt later binnen en ziet die vlek ook.   test_samen_frituur <map van het spel>
#include <cmath>
#include <cstdio>
#include <deque>
#include <functional>
#include <map>
#include <memory>
#include <optional>
#include <set>
#include <sstream>
#include <string>
#include <unordered_map>
#include <vector>

#define private public      // de spelers worden hier zelf neergezet
#include "vlet_spel.h"
#include "frituur.h"
#include "samen.h"
#undef private
#include "helling.h"
#include "test_samen_velen.h"

using namespace velen;

namespace {
using Binnen = VletSpel::Binnen;
Binnen& b(int i) { return *s(i).b; }
const std::vector<Bamibaan::Vlek>& vlekken(int i) { return b(i).frituur->baan.vlekken; }
void zet(int i, double a, double d, double y) {
	double x = 0.0, z = 0.0;
	b(i).helling->t.naar_kaart({a, d}, x, z);
	b(i).te_voet = true;
	b(i).aan_stuur = -1;
	b(i).overboord.stop();
	b(i).loper.zet(b(i).kaart, x, z, 0.0, 0.0);
	b(i).loper.y = y;
}
void pak() {
	in(ANNA).gebruiken = in(ANNA).gebruiken_houd = true;
	w.loop(0.1);
	in(ANNA).gebruiken_houd = false;
	w.loop(0.6);
}
void werp(double vast, double a, double d) {
	double x = 0.0, z = 0.0;
	b(ANNA).helling->t.naar_kaart({a, d}, x, z);
	in(ANNA).lopen.kijk = std::atan2(z - b(ANNA).loper.z, -(x - b(ANNA).loper.x));
	in(ANNA).gebruiken_houd = true;
	w.loop(vast);
	in(ANNA).gebruiken_houd = false;
}
}

int main(int argc, char** argv) {
	setvbuf(stdout, nullptr, _IONBF, 0);
	w.map = argc > 1 ? argv[1] : ".";
	w.p.reserve(4);
	for (int i = 0; i < 4; i++) w.erbij(NAMEN[i]);
	if (!w.open(48990, false)) return 1;
	for (int i = 0; i < 3; i++) w.doe_mee(w.p[static_cast<size_t>(i)], i == CASPER ? 48991 : 0, 0.05, 0.08);
	w.kijk(w.tot(8.0, [] { return s(0).samen() && s(1).samen() && s(2).samen(); }), "drie spelers doen mee");
	w.loop(1.0);
	zet(ANNA, 9.95, -9.75, 3.70);
	zet(BRAM, 7.0, -9.5, 3.70);
	w.loop(1.0);
	pak();
	w.kijk(b(ANNA).frituur->heeft() && s(BRAM).frituur().schijven.size() == 1 && s(CASPER).frituur().schijven.size() == 1, "Bram en Casper zien de schijf in haar hand");
	const Punt hand = s(BRAM).frituur().schijven.empty() ? Punt() : s(BRAM).frituur().schijven[0].plek, mijn = s(ANNA).frituur().schijven.empty() ? Punt() : s(ANNA).frituur().schijven[0].plek;
	w.kijk(ver(hand, mijn) < 0.15 && std::fabs(hand.y - mijn.y) < 0.1, "en op dezelfde plek (" + getal(ver(hand, mijn)) + " m)");
	zet(ANNA, 11.0, -8.95, 3.70);
	w.loop(0.5);
	werp(0.05, 20.0, -7.0);
	w.kijk(w.tot(1.0, [] { return b(BRAM).frituur->baan.schijven.size() == 1; }), "Bram ziet hem vliegen");
	w.loop(4.0);
	bool gelijk = true;
	for (int i = 0; i < 3; i++) gelijk = gelijk && vlekken(i).size() == 1 && vlekken(i)[0].plek.distance_to(vlekken(ANNA)[0].plek) < 0.02;
	w.kijk(gelijk, "bij alle drie ligt dezelfde vlek");
	w.kijk(s(ANNA).bami_geworpen() == 1 && s(BRAM).bami_geworpen() == 0, "alleen Anna gooide er een");
	w.loop(20.0);
	w.doe_mee(w.p[DAAN]);
	w.tot(8.0, [] { return s(DAAN).samen(); });
	w.loop(1.0);
	w.kijk(vlekken(DAAN).size() == 1 && vlekken(DAAN)[0].plek.distance_to(vlekken(ANNA)[0].plek) < 0.02 && std::fabs(vlekken(DAAN)[0].oud - vlekken(ANNA)[0].oud) < 2.5, "Daan komt later binnen en ziet hem ook, even oud");
	std::printf("samen frituur: %d fout\n", w.mis);
	const int mis = w.mis;
	w.p.clear();
	return mis;
}
