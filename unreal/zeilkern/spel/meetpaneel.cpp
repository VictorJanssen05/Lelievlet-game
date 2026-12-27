// Het paneel rechts in beeld: de meetgegevens als lijst, of drie grafieken (scripts/ui/physics_graphs.gd).
#include <cctype>
#include <cmath>
#include <cstdio>

#include "uitleg.h"

namespace vletspel {

namespace {

using namespace kleur;

constexpr double BREED = 500.0, BOVEN = 62.0;

float f(double w) { return static_cast<float>(w); }
std::string zet(const char* vorm, double w) {
	char t[64];
	std::snprintf(t, sizeof t, vorm, w);
	for (char* c = t; *c; c++) if (*c == '.') *c = ',';
	return t;
}

void streep(Doek& d, double x1, double y1, double x2, double y2, uint32_t k, double dik) { d.lijn({f(x1), f(y1), f(x2), f(y2)}, k, dik); }
void stippel(Doek& d, double x1, double y1, double x2, double y2, uint32_t k) {
	const double lang = std::hypot(x2 - x1, y2 - y1);
	for (double s = 0.0; s < lang; s += 12.0) {
		const double a = s / lang, b = std::fmin(1.0, (s + 6.0) / lang);
		streep(d, x1 + (x2 - x1) * a, y1 + (y2 - y1) * a, x1 + (x2 - x1) * b, y1 + (y2 - y1) * b, k, 2.0);
	}
}

void lijst(Doek& d, const Meting& m, double x) {
	double hoog = 20.0;
	for (const Meting::Regel& r : m.regels) hoog += r.waarde.empty() ? 30.0 : 21.5;
	d.vak(x, BOVEN, BREED, hoog, DICHT);
	double y = BOVEN + 6.0;
	for (const Meting::Regel& r : m.regels) {
		if (r.waarde.empty()) {
			d.tekst(x + 18.0, y + 4.0, r.naam, GEEL, 21);
			y += 30.0;
			continue;
		}
		std::string w = r.waarde;
		for (size_t i = 1; i + 1 < w.size(); i++) if (w[i] == '.' && std::isdigit(static_cast<unsigned char>(w[i - 1])) && std::isdigit(static_cast<unsigned char>(w[i + 1]))) w[i] = ',';
		d.tekst(x + 18.0, y, r.naam, DIM, 18);
		d.tekst(x + BREED - 18.0, y, w, WIT, 18, 1);
		y += 21.5;
	}
}

/// Hoe hard een vlet kan bij elke hoek op de wind (4 Bft), en hoe hard jij gaat.
void polair(Doek& d, const Meting& m, double x, double y, double hoog) {
	static const double KAN[][2] = {{36, 1.96}, {40, 2.68}, {44, 3.24}, {48, 3.65}, {52, 3.96}, {56, 4.11}, {60, 4.20}, {70, 4.32}, {80, 4.38}, {90, 4.44}, {100, 4.46}, {110, 4.44}, {120, 4.40}, {130, 4.32},
			{140, 4.09}, {150, 4.07}, {160, 4.03}, {170, 3.99}, {175, 3.97}};
	constexpr double TOP = 6.0;      // knopen
	d.tekst(x + 18.0, y + 8.0, "Snelheid bij elke koers", GEEL, 21);
	const double mx = x + 60.0, my = y + 40.0 + (hoog - 50.0) * 0.5, R = (hoog - 50.0) * 0.5;
	for (const double kn : {2.0, 4.0, 6.0}) {
		d.lijn(boog(mx, my, R * kn / TOP, 0.0, 180.0, 30), LEEG, 2.0);
		d.tekst(mx - 8.0, my - R * kn / TOP - 9.0, zet("%.0f", kn), DIM, 16, 1);
	}
	for (const double h : {45.0, 90.0, 135.0}) {
		std::vector<float> p{f(mx), f(my)};
		rond(p, mx, my, R, h);
		d.lijn(p, LEEG, 1.5);
	}
	const double wind = std::pow(std::fmin(1.35, std::fmax(0.35, m.wind_ms / 6.0)), 0.72);
	std::vector<float> kan, nu{f(mx), f(my)};
	for (const auto& k : KAN) rond(kan, mx, my, R * std::fmin(1.0, k[1] * wind / TOP), k[0]);
	d.lijn(kan, BLAUW, 3.0);
	rond(nu, mx, my, R * std::fmin(1.0, m.vaart_kn / TOP), m.wind_hoek);
	d.lijn(nu, GROEN, 4.0);
	d.vlak(boog(nu[2], nu[3], 7.0, 0.0, 360.0, 16), GEEL);
	const double tx = x + 260.0;
	d.tekst(tx, y + 60.0, zet("Jij: %.1f knopen", m.vaart_kn), GROEN, 20);
	d.tekst(tx, y + 88.0, zet("op %.0f° van de wind", m.wind_hoek), WIT, 20);
	d.tekst(tx, y + 124.0, "Blauw: wat een vlet", BLAUW, 20);
	d.tekst(tx, y + 150.0, "nu ongeveer kan", BLAUW, 20);
	d.tekst(tx, y + 186.0, zet("Tegen de wind in: %+.1f", m.vmg_kn), DIM, 18);
}

/// Hoeveel het grootzeil trekt, van het voorlijk (links) tot het achterlijk.
void zeildruk(Doek& d, const Meting& m, double x, double y, double hoog) {
	constexpr double LAAG = -12.0, HOOG = 42.0;      // Pa
	d.tekst(x + 18.0, y + 8.0, "Druk op het grootzeil", GEEL, 21);
	const double x0 = x + 48.0, breed = BREED - 72.0, onder = y + hoog - 34.0, h = onder - y - 46.0;
	const auto op = [&](double p) { return onder - (std::fmin(HOOG, std::fmax(LAAG, p)) - LAAG) / (HOOG - LAAG) * h; };
	for (const double p : {0.0, 20.0, 40.0}) {
		streep(d, x0, op(p), x0 + breed, op(p), LEEG, p == 0.0 ? 3.0 : 1.5);
		d.tekst(x0 - 8.0, op(p) - 10.0, zet("%.0f", p), DIM, 16, 1);
	}
	const double n = static_cast<double>(m.druk.size()), vak = breed / std::fmax(1.0, n);
	for (size_t i = 0; i < m.druk.size(); i++) {
		const double p = m.druk[i], deel = (static_cast<double>(i) + 0.5) / n, y1 = std::fmin(op(p), op(0.0)), y2 = std::fmax(op(p), op(0.0));
		d.vak(x0 + static_cast<double>(i) * vak + 4.0, y1, vak - 8.0, std::fmax(3.0, y2 - y1), p < -0.3 ? 0x40B8FFFF : p < 2.2 ? 0xFFF28CFF : deel > m.los ? 0xFF4029FF : 0x38F57AFF, 3.0);
	}
	if (m.los < 0.96) stippel(d, x0 + breed * m.los, y + 46.0, x0 + breed * m.los, onder, 0xFF7A5CFF);
	d.tekst(x0, onder + 6.0, "voorlijk", DIM, 18);
	d.tekst(x0 + breed, onder + 6.0, "achterlijk", DIM, 18, 1);
	d.tekst(x + BREED - 18.0, y + 10.0, m.los < 0.96 ? "lucht laat los na de streep" : "in Pa", DIM, 18, 1);
}

/// Hoe hard de boot zichzelf rechtop duwt bij elke helling.
void stabiel(Doek& d, const Meting& m, double x, double y, double hoog) {
	constexpr double ARM = 0.45, HELLING = 50.0;
	d.tekst(x + 18.0, y + 8.0, "Hoe sterk de boot overeind komt", GEEL, 21);
	d.tekst(x + BREED - 18.0, y + 10.0, zet("GM %.2f m", m.gm), DIM, 18, 1);
	const double x0 = x + 48.0, breed = BREED - 72.0, onder = y + hoog - 34.0, h = onder - y - 46.0;
	const auto naar_x = [&](double g) { return x0 + std::fmin(g, HELLING) / HELLING * breed; };
	const auto naar_y = [&](double a) { return onder - std::fmin(1.0, std::fmax(0.0, a / ARM)) * h; };
	streep(d, x0, onder, x0 + breed, onder, LEEG, 3.0);
	for (const double g : {0.0, 10.0, 20.0, 30.0, 40.0, 50.0}) d.tekst(naar_x(g), onder + 6.0, zet("%.0f°", g), DIM, 18, 0);
	for (const double a : {0.2, 0.4}) {
		streep(d, x0, naar_y(a), x0 + breed, naar_y(a), LEEG, 1.5);
		d.tekst(x0 - 8.0, naar_y(a) - 10.0, zet("%.1f", a), DIM, 16, 1);
	}
	std::vector<float> lijn;
	for (const Meting::Arm& a : m.armen) {
		lijn.push_back(f(naar_x(a.graden)));
		lijn.push_back(f(naar_y(a.meter)));
	}
	if (lijn.size() >= 4) d.lijn(lijn, BLAUW, 3.0);
	if (m.kenterhoek < HELLING) {
		stippel(d, naar_x(m.kenterhoek), y + 46.0, naar_x(m.kenterhoek), onder, 0xFF7A5CFF);
		d.tekst(naar_x(m.kenterhoek) - 8.0, onder - 28.0, "boord onder water", 0xFF9A80FF, 18, 1);
	}
	d.vlak(boog(naar_x(m.helling), naar_y(m.arm), 7.0, 0.0, 360.0, 16), GEEL);
}

}  // namespace

std::vector<MeterDing> meetpaneel(const Uitleg& u, double breed) {
	Doek d;
	if (u.meting.regels.empty()) return d.uit;
	const double x = breed - BREED - 20.0;
	if (u.toon & TOON_METEN) lijst(d, u.meting, x);
	if (u.toon & TOON_GRAFIEKEN) {
		constexpr double POLAIR = 226.0, DRUK = 196.0, STABIEL = 196.0;
		d.vak(x, BOVEN, BREED, POLAIR + DRUK + STABIEL, DICHT);
		polair(d, u.meting, x, BOVEN, POLAIR);
		zeildruk(d, u.meting, x, BOVEN + POLAIR, DRUK);
		stabiel(d, u.meting, x, BOVEN + POLAIR + DRUK, STABIEL);
	}
	return d.uit;
}

}  // namespace vletspel
