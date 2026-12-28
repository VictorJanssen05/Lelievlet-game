// Het water komt uit dezelfde kaart als waar je op vaart, dus zonder eigen plaatje.
#include "routekaart.h"

#include <cmath>
#include <cstdio>

#include "hud_maat.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;

static constexpr double RUIM = 260.0, VAK = 4.0;                         // klein: m van je boot tot de rand, en de maat van een vak
static constexpr double HEEL = 2620.0, HEEL_VAK = 20.0;                  // groot: de hele route
static const Vector2 HEEL_MIDDEN(-3240.0, 1050.0);
static constexpr uint32_t LAND = 0x47703AFF, WATER = 0x295478FF;         // als op het kaartje van de plas (gereedschap/plaskaart.py)
static constexpr double STAP = 4.0;                                      // m langs de vaarweg

void RouteKaart::ververs(const Plas& plas, const Vector2& hier, int groot) {
	const long nx = std::lround(hier.x / VAK), nz = std::lround(hier.y / VAK);
	const bool zelfde = stand == groot && (groot > 1 || (nx == bij_x && nz == bij_z));
	midden = groot > 1 ? HEEL_MIDDEN : hier;
	if (zelfde) return;
	stand = groot, bij_x = nx, bij_z = nz;
	half = groot > 1 ? HEEL : RUIM, vak = groot > 1 ? HEEL_VAK : VAK;
	const Vector2 om = groot > 1 ? HEEL_MIDDEN : Vector2(nx * VAK, nz * VAK);
	const int n = static_cast<int>(half / vak) + 1;      // een vak extra rondom: tussen twee keer zoeken schuift het beeld
	const double kant = groot > 1 ? vak * 0.4 : 0.0;      // op de grote kaart zouden smalle vaarten anders gaten hebben
	water.clear();
	for (int j = -n; j < n; j++) {
		const double z = om.y + j * vak;
		bool open = false;
		for (int i = -n; i < n; i++) {
			const double x = om.x + i * vak;
			const bool nat = plas.land_sdf(x + vak * 0.5, z + vak * 0.5) < kant;
			if (nat && !open) water.push_back({x, x + vak, z});
			else if (nat) water.back().x1 = x + vak;
			open = nat;
		}
	}
}

void RouteKaart::weg(Doek& d, double x, double y, double maat, const std::vector<Vector2>& lijn, const Vector2& hier, bool naar_eind, std::vector<Vlak>& bezet) const {
	std::vector<Vector2> p(lijn);
	if (!naar_eind) p.assign(lijn.rbegin(), lijn.rend());
	size_t bij = 1;
	double t_bij = 0.0, best = 1e18, ver = 0.0;
	for (size_t i = 1; i < p.size(); i++) {
		const Vector2 ab = p[i] - p[i - 1];
		const double t = clampf((hier - p[i - 1]).dot(ab) / maxf(ab.dot(ab), 1e-6), 0.0, 1.0), m = hier.distance_to(p[i - 1] + ab * t);
		if (m < best) best = m, bij = i, t_bij = t;
	}
	const auto punt = [&](const Vector2& w) { return Vector2(x + maat * 0.5 + (w.x - midden.x) / half * maat * 0.5, y + maat * 0.5 + (w.y - midden.y) / half * maat * 0.5); };
	const auto erin = [&](const Vector2& w) { return maxf(std::fabs(w.x - midden.x), std::fabs(w.y - midden.y)) < half; };
	std::vector<float> streep;
	Vector2 rand = hier;
	bool nog = true;
	for (size_t i = bij; i < p.size(); i++) {
		const Vector2 a = i == bij ? p[i - 1] + (p[i] - p[i - 1]) * t_bij : p[i - 1], ab = p[i] - a;
		const double lang = ab.length();
		ver += lang;
		for (double m = 0.0; nog && m <= lang; m += STAP) {
			const Vector2 w = a + ab * (m / maxf(lang, 1e-6));
			if (!(nog = erin(w))) break;
			rand = w;
			const Vector2 q = punt(w);
			streep.push_back(static_cast<float>(q.x)), streep.push_back(static_cast<float>(q.y));
		}
	}
	if (streep.size() >= 4) d.lijn(std::move(streep), GEEL, stand > 1 ? 4.0 : 3.0);
	if (stand > 1 || ver < 60.0) return;      // groot staan de namen er al
	char km[24];
	if (ver < 950.0) std::snprintf(km, sizeof km, "%.0f m", std::round(ver / 50.0) * 50.0);
	else {
		std::snprintf(km, sizeof km, "%.1f km", ver / 1000.0);
		for (char& c : km) if (c == '.') c = ',';
	}
	const std::string t = std::string(naar_eind ? "Coolhaven " : "Plas ") + km;
	constexpr double LETTER = 17.0, HOOG = 24.0;
	const Vector2 q = punt(rand);
	const double b = tekst_breed(t, LETTER) + 12.0;
	const double bx = clampf(q.x - b * 0.5, x + 2.0, x + maat - b - 2.0), onder = bx < x + 34.0 ? 32.0 : bx + b > x + maat - 46.0 ? 48.0 : 2.0;      // niet over de N of de windpijl
	double by = clampf(q.y - HOOG * 0.5, y + onder, y + maat - HOOG - 2.0);
	const auto vrij = [&](double hoogte) {
		if (hoogte < y + onder || hoogte > y + maat - HOOG - 2.0) return false;
		for (const Vlak& v : bezet) if (bx < v.x + v.b && bx + b > v.x && hoogte < v.y + v.h && hoogte + HOOG > v.y) return false;
		return true;
	};
	if (!vrij(by)) {      // niet over de boot of de andere naam: de dichtste vrije plek erboven of eronder
		double beste = 1e9, wil = by;
		for (const Vlak& v : bezet) for (const double h : {v.y - HOOG - 2.0, v.y + v.h + 2.0}) if (vrij(h) && std::fabs(h - wil) < beste) beste = std::fabs(h - wil), by = h;
	}
	bezet.push_back({bx, by, b, HOOG});
	d.vak(bx, by, b, HOOG, DICHT, 6);
	d.tekst(bx + 6.0, by + 1.0, t, naar_eind ? GEEL : WIT, LETTER);
}

std::vector<MeterDing> RouteKaart::beeld(double breed, int groot, MiniKaart::Boot jij, std::vector<MiniKaart::Stip> stippen, const Vector2& wind, const route::Vaarroute& route) const {
	constexpr double BOOT = 15.0;      // px om het midden van de boot die vrij blijven
	Doek d;
	const Vector2 hier(jij.x, jij.z);
	if (groot < 1 || stand != groot || route.lijn.size() < 2 || maxf(std::fabs(hier.x - midden.x), std::fabs(hier.y - midden.y)) > half) return d.uit;
	const double maat = groot > 1 ? MiniKaart::GROOT / hud_maat(breed) : MiniKaart::KLEIN, x = breed - HUD_RAND - maat, y = MiniKaart::BOVEN;
	d.vak(x - 5, y - 5, maat + 10, maat + 10, ACHTER, 8);
	MeterDing vakken;      // alles in een vorm, net als de vlagen op het kaartje van de plas
	vakken.soort = MeterDing::VAKKEN;
	const auto erbij = [&](double x0, double y0, double x1, double y1, uint32_t k) {
		for (const double p : {x0, y0, x1, y1}) vakken.punten.push_back(static_cast<float>(p));
		vakken.kleuren.push_back(k);
	};
	erbij(x, y, x + maat, y + maat, LAND);
	const auto px = [&](double wx) { return clampf(x + maat * 0.5 + (wx - midden.x) / half * maat * 0.5, x, x + maat); };
	const auto py = [&](double wz) { return clampf(y + maat * 0.5 + (wz - midden.y) / half * maat * 0.5, y, y + maat); };
	for (const Rij& r : water) {
		const double x0 = px(r.x0), x1 = px(r.x1), y0 = py(r.z), y1 = py(r.z + vak);
		if (x1 > x0 && y1 > y0) erbij(x0, y0, x1, y1, WATER);
	}
	d.uit.push_back(std::move(vakken));
	std::vector<Vlak> bezet{{px(hier.x) - BOOT, py(hier.y) - BOOT, 2.0 * BOOT, 2.0 * BOOT}};
	weg(d, x, y, maat, route.lijn, hier, false, bezet);
	weg(d, x, y, maat, route.lijn, hier, true, bezet);
	static const char* const SLUIS[] = {"Kralingseverlaat", "Bergsluis"};
	for (size_t i = 0; i < route.sluizen.lijst.size() && i < 2; i++) stippen.push_back({(route.sluizen.lijst[i].a.x + route.sluizen.lijst[i].b.x) * 0.5, (route.sluizen.lijst[i].a.y + route.sluizen.lijst[i].b.y) * 0.5, BLAUW, SLUIS[i]});
	if (groot > 1) {
		stippen.push_back({route.lijn.back().x, route.lijn.back().y, GEEL, "Coolhaven"});
		stippen.push_back({midden.x + half - 45.0, route.lijn.front().y - 20.0, WIT, "Kralingse Plas"});
	}
	for (MiniKaart::Stip& p : stippen) p.x -= midden.x, p.z -= midden.y;
	jij.x -= midden.x, jij.z -= midden.y;
	MiniKaart::bovenop(d, breed, x, y, maat, half, groot, jij, stippen, wind);
	return d.uit;
}

}  // namespace vletspel
