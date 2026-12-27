// De windroos: de boot van boven met zijn zeilen, waar de wind vandaan komt en waar het noorden is.
#include "meterbeeld.h"

#include <cmath>
#include <cstdio>

namespace vletspel {

namespace {

using namespace kleur;

constexpr double R = 116.0;
constexpr uint32_t ROOD_LICHT = 0xFF8A78FF;      // het gewone rood is te donker voor een kleine letter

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

/// N, O, Z en W op de rand; ze draaien mee, want de boeg wijst altijd omhoog.
void streken(Doek& d, double koers, double mx, double my) {
	const char* const LETTER[] = {"N", "O", "Z", "W"};
	for (int i = 0; i < 4; i++) {
		std::vector<float> p;
		rond(p, mx, my, R + 11.0, i * 90.0 - koers);
		d.tekst(p[0], p[1] - 11.0, LETTER[i], i == 0 ? ROOD_LICHT : DIM, 20, 0);
	}
}

/// De wind zoals je hem aan boord voelt, met de vaart van de boot erbij: een dunne gele pijl.
void voel_wind(Doek& d, double hoek, double mx, double my) {
	std::vector<float> steel, punt;
	rond(steel, mx, my, R + 6.0, hoek);
	rond(steel, mx, my, R - 34.0, hoek);
	d.lijn(steel, GEEL, 3.5);
	rond(punt, mx, my, R - 54.0, hoek);
	rond(punt, mx, my, R - 32.0, hoek + 5.5);
	rond(punt, mx, my, R - 32.0, hoek - 5.5);
	d.vlak(punt, GEEL);
}

}  // namespace

void windroos(Doek& d, const Meters& m, double mx, double my, bool schijnbaar) {
	d.vlak(boog(mx, my, R + 22.0, 0.0, 360.0, 48), ACHTER);
	// waar de vlet niet kan zeilen: 42 graden aan weerskanten van de wind
	std::vector<float> dood{static_cast<float>(mx), static_cast<float>(my)};
	const std::vector<float> rand = boog(mx, my, R, m.wind_hoek - 42.0, m.wind_hoek + 42.0, 14);
	dood.insert(dood.end(), rand.begin(), rand.end());
	d.vlak(dood, (ROOD & 0xFFFFFF00) | 0x48);
	d.lijn(boog(mx, my, R, 0.0, 360.0, 60), LEEG, 3.0);
	streken(d, m.koers, mx, my);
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
	if (schijnbaar) voel_wind(d, m.wind_schijn, mx, my);
	char t[32];
	std::snprintf(t, sizeof t, m.vlaag ? "Wind %d, vlaag!" : "Wind %d", static_cast<int>(std::lround(m.windkracht)));
	d.pil(mx, my - R - 76.0, t, m.vlaag ? GEEL : BLAUW, 28);
}

}  // namespace vletspel
