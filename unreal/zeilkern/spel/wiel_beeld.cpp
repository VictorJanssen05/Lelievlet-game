// Het actiewiel en de knoppenkaart van de controller tekenen (scripts/input/actiewiel.gd en pad_lagen.gd). Het wiel is een doorzichtige
// ring om je boot heen: het midden blijft leeg, zodat je hem blijft zien. Wat elke knop doet staat ernaast.
#include <algorithm>
#include <cmath>

#include "pad.h"
#include "toetsen.h"

namespace vletspel {

namespace {
using namespace kleur;

constexpr double HOOG = 1080.0, BINNEN = 307.0, BUITEN = 487.0;      // de ring past net op het scherm
constexpr uint32_t VAK_GEWOON = 0x0E142290, VAK_KIES = 0xBF382BC0, RAND = 0xFFFFFF48;

/// Stuk van de ring met overal evenveel ruimte tot de buren; graden, 0 is boven.
std::vector<float> ringstuk(double mx, double my, double r0, double r1, double van, double tot, double ruimte) {
	constexpr int STUKKEN = 16;
	const double g0 = ruimte / r0 * 57.29578, g1 = ruimte / r1 * 57.29578;
	std::vector<float> p;
	for (int i = 0; i <= STUKKEN; i++) {
		const double t = static_cast<double>(i) / STUKKEN;
		rond(p, mx, my, r0, van + g0 + (tot - van - 2.0 * g0) * t);
		rond(p, mx, my, r1, van + g1 + (tot - van - 2.0 * g1) * t);
	}
	return p;
}

double hoogte(const std::string& t, double maat, double breed) { return t.empty() ? 0.0 : static_cast<double>(regels_van(t, maat, breed).size()) * maat * REGEL_HOOG; }

void vak(Doek& d, const WielKnop& k, bool kies, double mx, double my, double midden, double half, int aantal) {
	const double r1 = BUITEN + (kies ? 12.0 : 0.0), van = midden - half, tot = midden + half;
	d.strook(ringstuk(mx, my, BINNEN, r1, van, tot, 4.0), kies ? VAK_KIES : VAK_GEWOON);
	d.lijn(boog(mx, my, r1, van + 0.5, tot - 0.5, 20), RAND, 2.5);
	if (k.aan) d.lijn(boog(mx, my, r1 - 7.0, van + 2.0, tot - 2.0, 20), GEEL, 6.0);
	const std::string stand = kies || k.trek ? k.stand : "";      // het plaatje zegt genoeg; de rest pas als je hem aanwijst
	if (k.trek) {
		const double deel = std::clamp(k.deel, 0.0, 1.0);
		d.lijn(boog(mx, my, BINNEN + 15.0, van + 5.0, tot - 5.0, 20), 0xFFFFFF4C, 9.0);
		if (deel > 0.01) d.lijn(boog(mx, my, BINNEN + 15.0, van + 5.0, van + 5.0 + (tot - van - 10.0) * deel, 20), GEEL, 9.0);
	}
	std::vector<float> plek;
	rond(plek, mx, my, (BINNEN + BUITEN) * 0.5, midden);
	const double breed = std::fmin(172.0, 6.2832 * 397.0 / aantal - 30.0), icoon = kies ? 42.0 : 38.0, hoog = hoogte(k.naam, 21.0, breed), sub = hoogte(stand, 19.0, breed);
	double y = plek[1] - (hoog + sub + icoon * 2.0 + 6.0) * 0.5;
	wiel_icoon(d, k.icoon, plek[0], y + icoon, icoon);
	y += icoon * 2.0 + 6.0;
	d.blok(plek[0], y, breed, k.naam, WIT, 21.0, 0);
	if (!stand.empty()) d.blok(plek[0], y + hoog, breed, stand, GEEL, 19.0, 0);
}

struct KaartRegel { std::string knop; const char* wat; };

std::vector<KaartRegel> kaart_regels(const Meters& m, std::string& titel) {
	const auto n = [](PadKnop k) { return pad_naam(k); };
	const KaartRegel kijk{n(PAD_STICK_R), "rondkijken"}, zoom{n(PAD_R3), "dichterbij of verder weg"}, camera{n(PAD_Y), "andere camera"}, menu{n(PAD_MENU), "menu"};
	if (m.te_voet) {
		titel = "Lopen met de controller";
		return {{n(PAD_STICK_L), "lopen"}, kijk, {n(PAD_A), "springen"}, {n(PAD_B), "vasthouden = rennen"}, {n(PAD_LT), "vasthouden = bukken"}, {n(PAD_X), "instappen, stuur pakken"}, {n(PAD_LB), "landvast los of vast"}, camera,
				{n(PAD_L3), "vasthouden = wiel, tik = rennen aan of uit"}, zoom, menu};
	}
	if (m.motor_soort == "rib") {
		titel = "Varen met de RIB";
		return {{n(PAD_STICK_L), "sturen"}, kijk, {n(PAD_RT), "gas"}, {n(PAD_LT), "achteruit"}, {n(PAD_RB), "motor uittrimmen (boeg omhoog)"}, {n(PAD_LB), "motor intrimmen"},
				{n(PAD_X), "uitstappen, of overboord springen"}, camera, {n(PAD_L3), "vasthouden = wiel met alle andere knoppen"}, zoom, menu};
	}
	if (!m.motorboot.empty()) {
		titel = "Varen met de " + m.motorboot;
		std::vector<KaartRegel> r{{n(PAD_STICK_L), "stuurwiel"}, kijk, {n(PAD_RT), "gas naar voren"}, {n(PAD_LT), "gas naar achteren"}, {n(PAD_LB), "gas in het midden"}, {n(PAD_B), m.motor_soort == "avontuur" ? "alle landvasten los of vast" : "je boot slepen, of weer los"},
				{n(PAD_X), m.op_schip ? "stuurwiel loslaten" : "uitstappen, of overboord springen"}, camera, {n(PAD_L3), "vasthouden = wiel met alle andere knoppen"}, zoom, menu};
		if (m.motor_soort == "thor" || m.motor_soort == "avontuur") r.insert(r.begin() + 5, {n(PAD_A), "scheepshoorn"});
		return r;
	}
	titel = "Zeilen met de controller";
	return {{n(PAD_STICK_L), "sturen"}, kijk, {n(PAD_RT), "grootschoot aantrekken (zeilen neer: vooruit wrikken of roeien)"}, {n(PAD_RB), "grootschoot vieren"},
			{n(PAD_LT), "fokkenschoot aantrekken (zeilen neer: achteruit)"}, {n(PAD_LB), "fokkenschoot vieren"}, {n(PAD_A), "fok over"}, {n(PAD_B), "zwaard op of neer"},
			{n(PAD_X), m.in_race ? "alleen buiten een wedstrijd" : m.in_les ? "opnieuw proberen" : "vastmaken aan de kant, anders uitstappen"}, camera, {n(PAD_PIJLTJES), "uitzitten, bemanning naar voren of achteren"},
			{n(PAD_L3), "vasthouden = wiel, tik = vanzelf uitzitten"}, zoom, menu};
}

}  // namespace

std::vector<MeterDing> Pad::beeld(double breed, double boot_x, double boot_y, const Meters& m) {
	Doek d;
	if (kaart) teken_kaart(d, breed, m);
	else if (open && !lijst.empty()) teken_wiel(d, breed, boot_x, boot_y);
	return d.uit;
}

void Pad::teken_wiel(Doek& d, double breed, double boot_x, double boot_y) {
	const double rand = BUITEN + 18.0, x = std::clamp(boot_x, std::fmin(rand, breed * 0.5), std::fmax(breed - rand, breed * 0.5)), y = std::clamp(boot_y, rand, HOOG - rand);
	if (wiel_x < 0.0) {
		wiel_x = x;
		wiel_y = y;
	}
	wiel_x += (x - wiel_x) * 0.15;      // rustig volgen, niet meedeinen met elke golf
	wiel_y += (y - wiel_y) * 0.15;
	const WielBlad& b = lijst[static_cast<size_t>(blad_nr)];
	const int n = static_cast<int>(b.knoppen.size()), bladen = static_cast<int>(lijst.size());
	for (int i = 0; i < n; i++) vak(d, b.knoppen[static_cast<size_t>(i)], i == keuze, wiel_x, wiel_y, 360.0 * i / n, 180.0 / n, n);

	// het bord ernaast: welk blad, wat de knoppen doen en wat er links en rechts naast zit
	constexpr double B = 300.0, H = 262.0;
	const bool trimt = keuze >= 0 && b.knoppen[static_cast<size_t>(keuze)].trek;
	const std::string uitleg = muis ? (trimt ? "linkermuisknop meer, rechter minder" : keuze >= 0 ? toets_naam(WIEL_TOETS) + " loslaten = doen\nklik = doen en open houden" : "muis = kiezen") : trimt ? pad_naam(PAD_LT) + " minder, " + pad_naam(PAD_RT) + " meer" : keuze >= 0 ? pad_naam(PAD_L3) + " loslaten = doen\n" + pad_naam(PAD_A) + " = doen en open houden" : pad_naam(PAD_STICK_R) + " = kiezen";
	double bx = wiel_x - BUITEN - 24.0 - B * 0.5;
	if (bx - B * 0.5 < 9.0) bx = wiel_x + BUITEN + 24.0 + B * 0.5;
	bx = std::clamp(bx, B * 0.5 + 9.0, breed - B * 0.5 - 9.0);
	const double by = wiel_y - H * 0.5;
	d.vak(bx - B * 0.5, by, B, H, DICHT);
	d.tekst(bx, by + 14.0, b.titel, GEEL, 28.0, 0);
	for (int i = 0; i < bladen; i++) {
		const double r = i == blad_nr ? 7.0 : 5.0;
		d.vak(bx + (i - (bladen - 1) * 0.5) * 24.0 - r, by + 62.0 - r, r * 2.0, r * 2.0, i == blad_nr ? GEEL : DIM, r);
	}
	d.blok(bx, by + 82.0, B - 24.0, uitleg, WIT, 21.0, 0);
	const auto naast = [&](int stap) { return lijst[static_cast<size_t>((blad_nr + stap + bladen) % bladen)].titel; };
	if (muis) {
		d.blok(bx, by + 150.0, B - 24.0, "scrollen: " + naast(1) + "\nmuis in het midden: sluiten", DIM, 21.0, 0);
		d.vak(wiel_x + wijs_x - 6.0, wiel_y + wijs_y - 6.0, 12.0, 12.0, WIT, 6.0);      // waar je muis is
		return;
	}
	d.blok(bx, by + 150.0, B - 24.0, pad_naam(PAD_RB) + "  " + naast(1) + "\n" + pad_naam(PAD_LB) + "  " + naast(-1) + "\n" + pad_naam(PAD_B) + "  sluiten", DIM, 21.0, 0);
}

void Pad::teken_kaart(Doek& d, double breed, const Meters& m) const {
	std::string titel;
	const std::vector<KaartRegel> regels = kaart_regels(m, titel);
	constexpr double B = 1060.0, KOL = 250.0, MAAT = 28.0, STAP = 47.0;
	const double h = 200.0 + STAP * static_cast<double>(regels.size()), x = (breed - B) * 0.5;
	double y = (HOOG - h) * 0.5;
	d.vak(0.0, 0.0, breed, HOOG, 0x081018A0, 0.0);
	d.vak(x, y, B, h, DICHT, 24.0);
	d.tekst(x + 44.0, y + 28.0, titel, WIT, 42.0);
	y += 104.0;
	for (const KaartRegel& r : regels) {
		d.tekst(x + KOL, y, r.knop, GEEL, MAAT, 1);
		d.tekst(x + KOL + 32.0, y, r.wat, WIT, MAAT);
		y += STAP;
	}
	d.tekst(breed * 0.5, y + 24.0, "Druk op een knop om verder te gaan", DIM, 26.0, 0);
}

}  // namespace vletspel
