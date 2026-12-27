// De meters: snelheid, windroos met de boot van boven, schoten, waarschuwingen en de uitleg van de toetsen.
#include "meterbeeld.h"
#include "pad_namen.h"

#include <array>
#include <cmath>
#include <cstdio>

namespace vletspel {

namespace {

using namespace kleur;

/// De toets of de knop om op te drukken; pad is de naam op een Xbox-controller.
std::string toets(const MeterVraag& v, const char* toetsenbord, const char* pad) { return v.controller ? pad_tekst(pad) : toetsenbord; }

/// Een zeil van boven: een bolle lijn van a naar b.
std::vector<float> bol(double ax, double ay, double bx, double by, double bolling) {
	std::vector<float> p;
	const double dx = bx - ax, dy = by - ay;
	for (int i = 0; i <= 12; i++) {
		const double t = i / 12.0, k = 4.0 * t * (1.0 - t) * bolling;
		p.push_back(static_cast<float>(ax + dx * t - dy * k));
		p.push_back(static_cast<float>(ay + dy * t + dx * k));
	}
	return p;
}

void snelheid(Doek& d, const Meters& m) {
	const double h = std::fabs(m.wind_hoek);
	const char* koers = h < 42.0 ? "In de wind" : h < 78.0 ? "Aan de wind" : h < 102.0 ? "Halve wind" : h < 165.0 ? "Ruime wind" : "Voor de wind";
	char t[16];
	std::snprintf(t, sizeof t, "%.1f", m.vaart_kn);
	for (char* c = t; *c; c++) if (*c == '.') *c = ',';
	d.vak(28, 28, 286, 146, ACHTER);
	d.tekst(52, 36, t, WIT, 72);
	d.tekst(290, 72, "knopen", DIM, 28, 1);
	d.tekst(52, 124, koers, h < 42.0 ? ROOD : GEEL, 30);
}

void windroos(Doek& d, const Meters& m, double mx, double my) {
	constexpr double R = 116.0;
	d.vlak(boog(mx, my, R + 22.0, 0.0, 360.0, 48), ACHTER);
	// waar de vlet niet kan zeilen: 42 graden aan weerskanten van de wind
	std::vector<float> dood{static_cast<float>(mx), static_cast<float>(my)};
	const std::vector<float> rand = boog(mx, my, R, m.wind_hoek - 42.0, m.wind_hoek + 42.0, 14);
	dood.insert(dood.end(), rand.begin(), rand.end());
	d.vlak(dood, (ROOD & 0xFFFFFF00) | 0x48);
	d.lijn(boog(mx, my, R, 0.0, 360.0, 60), LEEG, 3.0);
	// romp: spits voor, breed in het midden, spiegel achter
	std::vector<float> romp;
	const double vorm[][2] = {{0, -74}, {14, -52}, {23, -22}, {25, 8}, {22, 38}, {15, 60}, {-15, 60}, {-22, 38}, {-25, 8}, {-23, -22}, {-14, -52}};
	for (const auto& p : vorm) {
		romp.push_back(static_cast<float>(mx + p[0]));
		romp.push_back(static_cast<float>(my + p[1]));
	}
	d.vlak(romp, 0x9C2F28FF);
	romp.push_back(romp[0]);
	romp.push_back(romp[1]);
	d.lijn(romp, WIT, 2.5);
	const double giek = m.giek, mast = my - 24.0, bolling = m.wind_hoek >= 0.0 ? -0.10 : 0.10;
	if (m.grootzeil_op) d.lijn(bol(mx, mast, mx + 78.0 * std::sin(giek), mast + 78.0 * std::cos(giek), -bolling), WIT, 6.0);
	else d.lijn({static_cast<float>(mx), static_cast<float>(mast), static_cast<float>(mx + 78.0 * std::sin(giek)), static_cast<float>(mast + 78.0 * std::cos(giek))}, DIM, 4.0);
	if (m.fok_op) {
		const double kant = m.fok_z >= 0.0 ? 1.0 : -1.0;
		d.lijn(bol(mx, my - 72.0, mx + std::fmin(34.0, std::fabs(m.fok_z) * 30.0 + 6.0) * kant, my - 22.0, -0.12 * kant), m.fok_bak ? GEEL : WIT, 5.0);
	}
	// de wind waait van de rand naar de boot
	const double w = m.wind_hoek;
	std::vector<float> steel, punt;
	rond(steel, mx, my, R + 16.0, w);
	rond(steel, mx, my, R - 22.0, w);
	d.lijn(steel, BLAUW, 9.0);
	rond(punt, mx, my, R - 46.0, w);
	rond(punt, mx, my, R - 17.0, w + 9.5);
	rond(punt, mx, my, R - 17.0, w - 9.5);
	d.vlak(punt, BLAUW);
	char t[32];
	std::snprintf(t, sizeof t, "Wind %d", static_cast<int>(std::lround(m.windkracht)));
	d.pil(mx, my - R - 76.0, t, BLAUW, 28);
}

void schoot(Doek& d, const char* naam, double los, bool op, double x, double onder, uint32_t kleur) {
	constexpr double HOOG = 170.0;
	d.vak(x - 13, onder - HOOG, 26, HOOG, LEEG, 13);
	const double vol = op ? std::fmax(0.0, std::fmin(1.0, 1.0 - los)) * HOOG : 0.0;
	if (vol >= 1.0) d.vak(x - 13, onder - std::fmax(vol, 26.0), 26, std::fmax(vol, 26.0), kleur, 13);
	d.tekst(x, onder + 8, naam, op ? WIT : DIM, 24, 0);
}

/// Toetsenbord en controller naast elkaar; waar je nu mee stuurt, is geel.
using Regel = std::array<const char*, 3>;      // toets, controller, wat het doet
const std::vector<Regel> VAREN = {{"A  D", "stick", "sturen"}, {"W  S", "RT  RB", "grootschoot strak, los"}, {"Q  E", "LT  LB", "fokkenschoot strak, los"}, {"F", "A", "fok over"},
			{"Z", "B", "zwaard"}, {"C", "Y", "camera"}, {"9", "X", "vastmaken, los"}, {"Enter", "X", "uitstappen als je vastligt"}, {"R", "L3", "opnieuw"}, {"B", "", "scouts aan boord"}, {"X", "", "krachtpijlen (en T G P O K)"}, {"Esc", "Menu", "menu"}, {"H", "", "uitleg weg"}, {"", "L3", "vasthouden: alle knoppen"}};
const std::vector<Regel> LOPEN = {{"WASD", "stick", "lopen"}, {"Shift", "B", "rennen"}, {"Spatie", "A", "springen"}, {"Ctrl", "LT", "bukken"}, {"Enter", "X", "instappen bij je boot"},
		{"Muis", "R stick", "rondkijken"}, {"C", "Y", "camera"}, {"Esc", "Menu", "menu"}, {"H", "", "uitleg weg"}};

/// Wat er bij een sluis of een lage brug te doen is.
void onderweg(Doek& d, const Meters& m, const MeterVraag& v, double x, double& y) {
	for (const std::string& t : {m.brug, m.sluis.empty() || !m.sluis_knop ? m.sluis : m.sluis + (v.controller ? ": houd " + pad_naam(PAD_L3) + " vast" : ": druk op G")}) {
		if (t.empty()) continue;
		d.pil(x, y, t, t == m.brug ? GEEL : BLAUW, 32);
		y += 72.0;
	}
}

void fps(Doek& d, const MeterVraag& v) {
	if (v.fps <= 0) return;
	d.vak(v.breed - 122.0, 20.0, 102, 36, ACHTER, 12);
	d.tekst(v.breed - 34.0, 24.0, std::to_string(v.fps) + " fps", WIT, 22, 1);
}

void uitleg(Doek& d, bool controller, const std::vector<Regel>& regels) {
	const int n = static_cast<int>(regels.size());
	const double boven = 1052.0 - n * 36.0 - 28.0;
	d.vak(28, boven, 550, n * 36.0 + 28.0, ACHTER);
	for (size_t i = 0; i < regels.size(); i++) {
		const double y = boven + 14.0 + static_cast<double>(i) * 36.0;
		d.tekst(52, y, regels[i][0], controller ? DIM : GEEL, 25);
		d.tekst(136, y, pad_tekst(regels[i][1]), controller ? GEEL : DIM, 25);
		d.tekst(252, y, regels[i][2], WIT, 25);
	}
}

const std::vector<Regel> MOTOR = {{"W  S", "RT  LT", "gas, achteruit"}, {"A  D", "stick", "sturen"}, {"Q  E", "LB  RB", "motor schuin zetten"}, {"Enter", "X", "uitstappen bij de kant"},
		{"R", "L3", "terug naar zijn plek"}, {"F6", "", "terug in de vlet"}, {"C", "Y", "camera"}, {"Esc", "Menu", "menu"}, {"H", "", "uitleg weg"}};
/// Hier blijft de gashendel staan.
const std::vector<Regel> HENDEL = {{"W  S", "RT  LT", "vooruit, achteruit"}, {"Q", "LB", "gas in het midden"}, {"A  D", "stick", "sturen"}, {"9", "B", "je boot slepen, los"}, {"Spatie", "A", "hoorn van de Thor"}, {"Enter", "X", "uitstappen, stuur loslaten"},
		{"R", "L3", "terug naar zijn plek"}, {"F6", "", "terug in de vlet"}, {"C", "Y", "camera"}, {"Esc", "Menu", "menu"}, {"H", "", "uitleg weg"}};

/// In een motorboot: snelheid in km per uur en het gas.
std::vector<MeterDing> motorboot(const Meters& m, const MeterVraag& v) {
	Doek d;
	const double mx = v.breed * 0.5;
	const std::string vaart = std::to_string(static_cast<int>(std::lround(m.vaart_ms * 3.6)));
	d.vak(28, 28, 286, 146, ACHTER);
	d.tekst(52, 36, vaart, WIT, 72);
	d.tekst(290, 72, "km per uur", DIM, 28, 1);
	d.tekst(52, 124, m.vliegt_s > 0.12 ? "Los van het water!" : m.planeert ? "Je planeert" : !m.sleper.empty() ? "Je sleept" : m.motor_vast ? "Ligt vast" : m.vaart_ms > 0.5 ? "Varen" : "Stil", GEEL, 30);
	const double hoog = 170.0, x = v.breed - 120.0, onder = 1006.0, vol = std::fabs(m.gas) * hoog;
	d.vak(x - 60.0, onder - 194.0, 120, 240, ACHTER);
	d.vak(x - 13, onder - hoog, 26, hoog, LEEG, 13);
	if (vol >= 1.0) d.vak(x - 13, onder - std::fmax(vol, 26.0), 26, std::fmax(vol, 26.0), m.gas < 0.0 ? GEEL : GROEN, 13);
	d.tekst(x, onder + 8, m.gas < -0.02 ? "Achteruit" : "Gas", WIT, 24, 0);
	if (m.slaat_om) d.pil(mx, 36.0, "Omgeslagen! Wacht even", ROOD, 32);
	else if (!m.sleper.empty()) d.pil(mx, 36.0, std::string("Je boot hangt aan de lijn. Los: druk op ") + toets(v, "9", "B"), GROEN, 32);
	else if (m.kan_haken) d.pil(mx, 36.0, std::string("Je boot slepen: druk op ") + toets(v, "9", "B"), BLAUW, 32);
	else if (m.kan_uit) d.pil(mx, 36.0, std::string(m.op_schip ? "Stuur loslaten: druk op " : "Uitstappen: druk op ") + toets(v, "Enter", "X"), WIT, 32);
	double y = 108.0;
	onderweg(d, m, v, mx, y);
	if (!v.bericht.empty()) d.pil(mx, std::fmax(250.0, y + 12.0), v.bericht, WIT, 44);
	if (v.uitleg) uitleg(d, v.controller, m.motor_soort == "rib" ? MOTOR : HENDEL);
	fps(d, v);
	return d.uit;
}

/// Aan wal: geen meters, wel wat je hier kunt doen.
std::vector<MeterDing> aan_wal(const Meters& m, const MeterVraag& v) {
	Doek d;
	const double mx = v.breed * 0.5;
	double y = 36.0;
	if (m.bij_wiel) d.pil(mx, y, "Stuur pakken: druk op " + toets(v, "Enter", "X"), GROEN, 32);
	else if (!m.kan_motorboot.empty()) d.pil(mx, y, "In de " + m.kan_motorboot + " stappen: druk op " + toets(v, "Enter", "X"), GROEN, 32);
	else if (m.kan_in) {
		d.pil(mx, y, std::string("Instappen: druk op ") + toets(v, "Enter", "X"), GROEN, 32);
		y += 72.0;
		if (m.vast == 0 && !v.controller) d.pil(mx, y, "Je boot ligt los. Vastmaken: druk op 9", GEEL, 32);
	} else if (m.zwemt) d.pil(mx, y, "Zwem naar de kant of naar je boot", BLAUW, 32);
	y += 72.0;
	onderweg(d, m, v, mx, y);
	if (!v.bericht.empty()) d.pil(mx, std::fmax(250.0, y + 12.0), v.bericht, WIT, 44);
	if (v.uitleg) uitleg(d, v.controller, LOPEN);
	fps(d, v);
	return d.uit;
}

}  // namespace

std::vector<MeterDing> meterbeeld(const Meters& m, const MeterVraag& v) {
	if (!m.motorboot.empty()) return motorboot(m, v);
	if (m.te_voet) return aan_wal(m, v);
	Doek d;
	snelheid(d, m);
	const double mx = v.breed - 176.0, onder = 1006.0;
	windroos(d, m, mx, 904.0);
	d.vak(mx - 330.0, onder - 194.0, 172, 240, ACHTER);
	schoot(d, "Groot", m.grootschoot, m.grootzeil_op, mx - 286.0, onder, GROEN);
	schoot(d, "Fok", m.fokkenschoot, m.fok_op, mx - 202.0, onder, m.fok_bak ? GEEL : GROEN);

	const std::string negen = toets(v, "9", "X"), los = v.controller ? "Los: houd " + pad_naam(PAD_L3) + " vast" : "Los: druk op 9";
	double y = v.les ? 340.0 : 36.0;
	const auto let_op = [&](const std::string& t, uint32_t k) {
		d.pil(v.breed * 0.5, y, t, k, 32);
		y += 72.0;
	};
	if (m.vol) let_op(std::string("Volgelopen! Druk op ") + toets(v, "R", "X"), ROOD);
	else if (m.aan_de_grond && m.vast == 0) let_op("Je ligt aan de wal", GEEL);
	if (m.water_kg > 1.0 && !m.vol) let_op(m.hoost ? std::string("Aan het hozen") : v.controller ? "Water in de boot. Hozen: houd " + pad_naam(PAD_L3) + " vast" : "Water in de boot. Hozen: druk op L", GEEL);
	if (m.fok_bak) let_op(std::string("Fok staat bak: druk op ") + toets(v, "F", "A"), GEEL);
	if (!m.sleper.empty()) let_op("Je hangt aan de " + m.sleper + ". " + los, GROEN);
	else if (m.vast != 0) let_op(m.vast == 2 ? "Vast aan de paal. Los: druk op " + negen : "Je ligt vast. " + los, GROEN);
	else if (m.kan_vast != 0 && !v.les) let_op(std::string(m.kan_vast == 2 ? "Lijn om de paal" : "Vastmaken") + ": druk op " + negen, BLAUW);
	if (!v.les) onderweg(d, m, v, v.breed * 0.5, y);
	if (m.kan_uit && !v.les && (m.vast != 0 || !v.controller)) let_op(std::string("Uitstappen: druk op ") + toets(v, "Enter", "X"), WIT);
	if (!v.bericht.empty() && !v.les) d.pil(v.breed * 0.5, std::fmax(250.0, y + 12.0), v.bericht, WIT, 44);
	if (v.uitleg && !v.les) uitleg(d, v.controller, VAREN);
	fps(d, v);
	return d.uit;
}

}  // namespace vletspel
