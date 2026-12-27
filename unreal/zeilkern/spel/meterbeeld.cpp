// De meters: snelheid, windroos met de boot van boven, schoten, waarschuwingen en de uitleg van de toetsen.
#include "meterbeeld.h"

#include <cmath>
#include <cstdio>

namespace vletspel {

namespace {

constexpr double PI_GETAL = 3.14159265358979323846;
constexpr uint32_t ACHTER = 0x0C1C29B8, WIT = 0xFFF8ECFF, DIM = 0xA9C0CFFF, GEEL = 0xFFC24DFF, ROOD = 0xD8493AFF, GROEN = 0x5FBF72FF, BLAUW = 0x6FC3F0FF, LEEG = 0x2F5670FF;

struct Doek {
	std::vector<MeterDing> uit;
	void lijn(std::vector<float> p, uint32_t k, double dik) { uit.push_back({MeterDing::LIJN, k, std::move(p), static_cast<float>(dik), -1, {}}); }
	void vlak(std::vector<float> p, uint32_t k) { uit.push_back({MeterDing::VLAK, k, std::move(p), 0.0f, -1, {}}); }
	void vak(double x, double y, double b, double h, uint32_t k, double rond = 16.0) {
		uit.push_back({MeterDing::VAK, k, {static_cast<float>(x), static_cast<float>(y), static_cast<float>(b), static_cast<float>(h)}, static_cast<float>(rond), -1, {}});
	}
	void tekst(double x, double y, const std::string& t, uint32_t k, double maat, int kant = -1) {
		uit.push_back({MeterDing::TEKST, k, {static_cast<float>(x), static_cast<float>(y)}, static_cast<float>(maat), kant, t});
	}
	/// Tekst in een vakje, midden op x.
	void pil(double x, double y, const std::string& t, uint32_t k, double maat) {
		const double b = static_cast<double>(t.size()) * maat * 0.54 + maat * 1.6;
		vak(x - b * 0.5, y, b, maat * 1.9, ACHTER, maat * 0.95);
		tekst(x, y + maat * 0.33, t, k, maat, 0);
	}
};

/// Punt op een cirkel; hoek in graden, 0 is boven (de boeg), + is rechtsom (stuurboord).
void rond(std::vector<float>& p, double mx, double my, double r, double graden) {
	const double h = graden * PI_GETAL / 180.0;
	p.push_back(static_cast<float>(mx + r * std::sin(h)));
	p.push_back(static_cast<float>(my - r * std::cos(h)));
}

std::vector<float> boog(double mx, double my, double r, double van, double tot, int stukken) {
	std::vector<float> p;
	for (int i = 0; i <= stukken; i++) rond(p, mx, my, r, van + (tot - van) * i / stukken);
	return p;
}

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
void uitleg(Doek& d, bool controller) {
	const char* const regels[][3] = {{"A  D", "stick", "sturen"}, {"W  S", "RT  RB", "grootschoot strak, los"}, {"Q  E", "LT  LB", "fokkenschoot strak, los"}, {"F", "A", "fok over"},
			{"Z", "B", "zwaard"}, {"C", "Y", "camera"}, {"9", "X", "vastmaken, los"}, {"R", "View", "opnieuw"}, {"Esc", "Menu", "menu"}, {"H", "", "uitleg weg"}};
	const int n = static_cast<int>(sizeof regels / sizeof regels[0]);
	const double boven = 1052.0 - n * 36.0 - 28.0;
	d.vak(28, boven, 530, n * 36.0 + 28.0, ACHTER);
	for (int i = 0; i < n; i++) {
		const double y = boven + 14.0 + i * 36.0;
		d.tekst(52, y, regels[i][0], controller ? DIM : GEEL, 25);
		d.tekst(136, y, regels[i][1], controller ? GEEL : DIM, 25);
		d.tekst(240, y, regels[i][2], WIT, 25);
	}
}

}  // namespace

std::vector<MeterDing> meterbeeld(const Meters& m, const MeterVraag& v) {
	Doek d;
	snelheid(d, m);
	const double mx = v.breed - 176.0, onder = 1006.0;
	windroos(d, m, mx, 904.0);
	d.vak(mx - 330.0, onder - 194.0, 172, 240, ACHTER);
	schoot(d, "Groot", m.grootschoot, m.grootzeil_op, mx - 286.0, onder, GROEN);
	schoot(d, "Fok", m.fokkenschoot, m.fok_op, mx - 202.0, onder, m.fok_bak ? GEEL : GROEN);

	const std::string negen = v.controller ? "X" : "9";
	double y = 36.0;
	const auto let_op = [&](const std::string& t, uint32_t k) {
		d.pil(v.breed * 0.5, y, t, k, 32);
		y += 72.0;
	};
	if (m.vol) let_op(std::string("Volgelopen! Druk op ") + (v.controller ? "View" : "R"), ROOD);
	else if (m.aan_de_grond && m.vast == 0) let_op("Je ligt aan de wal", GEEL);
	if (m.water_kg > 1.0 && !m.vol) let_op(m.hoost ? "Aan het hozen" : "Water in de boot. Hozen: druk op L", GEEL);
	if (m.fok_bak) let_op(std::string("Fok staat bak: druk op ") + (v.controller ? "A" : "F"), GEEL);
	if (m.vast != 0) let_op(std::string(m.vast == 2 ? "Vast aan de paal" : "Je ligt vast") + ". Los: druk op " + negen, GROEN);
	else if (m.kan_vast != 0) let_op(std::string(m.kan_vast == 2 ? "Lijn om de paal" : "Vastmaken") + ": druk op " + negen, BLAUW);
	if (!v.bericht.empty()) d.pil(v.breed * 0.5, std::fmax(250.0, y + 12.0), v.bericht, WIT, 44);
	if (v.uitleg) uitleg(d, v.controller);
	if (v.fps > 0) d.tekst(v.breed - 28.0, 24.0, std::to_string(v.fps) + " fps", DIM, 22, 1);
	return d.uit;
}

}  // namespace vletspel
