// Roepen bij samen zeilen: bladeren met de toets, meteen uit het actiewiel, aan wal met de controller, en wat de anderen ervan zien.
//   test_samen_roepen <map van het spel> [map voor een plaatje van de lijst en het wiel]
#include "../../gereedschap/svg.h"
#include "meterbeeld.h"
#include "pad.h"
#include "roepen.h"
#include "test_samen_velen.h"

using namespace velen;

namespace {
/// Wat er bij een speler onderin komt te staan met dit erin, binnen zoveel s.
std::string hoort(int wie, const std::string& deel, double tijd = 1.0) {
	std::string uit;
	w.tot(tijd, [&] {
		if (const std::string& b = s(wie).meters().bericht; b.find(deel) != std::string::npos) uit = b;
		return !uit.empty();
	});
	return uit;
}
void druk(int wie) {
	in(wie).roepen = true;
	w.loop(1.0 / 60.0);
	in(wie).roepen = false;
}
std::string svg_map;
void plaat(const std::string& naam, const std::vector<MeterDing>& beeld) {
	if (svg_map.empty()) return;
	if (std::FILE* f = std::fopen((svg_map + "/samen_roep_" + naam + ".svg").c_str(), "w")) {
		schrijf_svg(f, beeld);
		std::fclose(f);
	}
}
bool staat_er(const std::vector<MeterDing>& beeld, const std::string& tekst) {
	for (const MeterDing& d : beeld) if (d.tekst.find(tekst) != std::string::npos) return true;
	return false;
}
}

int main(int argc, char** argv) {
	setvbuf(stdout, nullptr, _IONBF, 0);
	w.map = argc > 1 ? argv[1] : ".";
	svg_map = argc > 2 ? argv[2] : "";
	w.p.reserve(3);
	for (int i = 0; i < 3; i++) w.erbij(NAMEN[i]);
	if (!w.open(48967, false)) return 1;
	w.kijk(!s(ANNA).meters().samen && wiel_bladen(s(ANNA).meters(), "").back().titel != "Roepen", "alleen op het water is er niets te roepen");
	w.doe_mee(w.p[ANNA]);
	w.tot(5.0, [] { return s(ANNA).samen(); });
	w.loop(1.0);
	in(ANNA).roep = 1;
	const std::string alleen = hoort(ANNA, "niemand");
	in(ANNA).roep = 0;
	w.kijk(!alleen.empty(), "zonder anderen: " + alleen);
	for (int i : {BRAM, CASPER}) w.doe_mee(w.p[static_cast<size_t>(i)]);
	w.tot(5.0, [] { return s(BRAM).samen() && s(CASPER).samen(); });
	w.loop(3.0);

	// met de toets: twee keer drukken is de tweede zin
	druk(ANNA);
	MeterVraag v;
	w.kijk(s(ANNA).meters().roept == 0 && staat_er(meterbeeld(s(ANNA).meters(), v), "Wacht op mij!"), "de toets opent de lijst");
	druk(ANNA);
	w.kijk(s(ANNA).meters().roept == 1, "nog een keer drukken is de volgende zin");
	plaat("lijst", meterbeeld(s(ANNA).meters(), v));
	const std::string b = hoort(BRAM, "roept", 3.0);
	w.kijk(b == "Anna roept: Wacht op mij!", "even wachten en Bram leest: " + b);
	w.loop(0.2);
	const AndereBoot* a = w.boot(CASPER, "Anna");
	w.kijk(a && bordnaam(a->naam, a->roept) == "Anna: Wacht op mij!", "bij Casper staat het boven haar boot");
	w.kijk(s(ANNA).meters().roept == -1, "de lijst is weer dicht");
	w.loop(6.5);
	a = w.boot(CASPER, "Anna");
	w.kijk(a && a->roept.empty(), "na een paar tellen staat haar naam er weer gewoon");

	// helemaal doorbladeren is toch niets
	for (int i = 0; i <= ROEP_ZINNEN; i++) druk(BRAM);
	w.kijk(s(BRAM).meters().roept == ROEP_ZINNEN && hoort(ANNA, "roept", 3.0).empty(), "\"Toch niets\" roept niets");

	// het wiel: elke zin heeft zijn vak
	const WielBlad blad = wiel_bladen(s(BRAM).meters(), "").back();
	bool goed = blad.titel == "Roepen" && static_cast<int>(blad.knoppen.size()) == ROEP_ZINNEN;
	for (const WielKnop& k : blad.knoppen) goed = goed && heeft_icoon(k.icoon);
	w.kijk(goed, "het actiewiel heeft een blad Roepen, met een plaatje bij elke zin");
	PadUit uit;
	Invoer kies;
	Pad rad;
	PadStand houdt;
	houdt.knop[PAD_L3] = true;
	for (int i = 0; i < 30; i++) {
		houdt.knop[PAD_LINKS] = i == 25;      // een blad terug is het laatste blad
		rad.volg(1.0 / 60.0, houdt, s(BRAM).meters(), "", kies, uit);
	}
	plaat("wiel", rad.beeld(v.breed, 960.0, 540.0, s(BRAM).meters()));
	blad.knoppen[4].doe(kies, uit);
	in(BRAM).roep = kies.roep;
	w.loop(1.0 / 60.0);
	in(BRAM).roep = 0;
	const std::string h = hoort(ANNA, "roept");
	w.kijk(h == "Bram roept: Help, ik zit vast!", "uit het wiel gaat het meteen: " + h);

	// wie blijft drukken komt er niet steeds doorheen
	int keer = 0;
	std::string was;
	for (int i = 0; i < 180; i++) {
		in(CASPER).roep = 1 + i % 2;
		w.loop(1.0 / 60.0);
		const std::string& nu = s(ANNA).meters().bericht;
		keer += nu.find("Casper roept") == 0 && nu != was;
		was = nu;
	}
	in(CASPER).roep = 0;
	w.kijk(keer >= 1 && keer <= 3, "drie tellen lang drukken: " + std::to_string(keer) + " keer te horen");
	w.loop(2.0);

	// aan wal
	s(CASPER).zet_start(-541.3, -73.7, 138.4);
	w.loop(1.0);
	in(CASPER).in_uit = true;
	w.loop(4.0);
	Pad pad;
	PadStand stand;
	Invoer wal;
	PadUit weg;
	stand.knop[PAD_OP] = true;
	pad.volg(1.0 / 60.0, stand, s(CASPER).meters(), "", wal, weg);
	w.kijk(s(CASPER).te_voet() && wal.roepen, "te voet blader je met het pijltje omhoog");
	in(CASPER).roep = 1;
	w.loop(0.3);
	const AndereLoper* l = w.loper(ANNA, "Casper");
	w.kijk(l && bordnaam(l->naam, l->roept) == "Casper: Hoi!", "en bij Anna staat het boven zijn hoofd");
	std::printf("samen roepen: %d fout\n", w.mis);
	const int mis = w.mis;
	w.p.clear();
	return mis;
}
