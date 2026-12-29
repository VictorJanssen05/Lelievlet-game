// Maakt de vaarlijn van een sloep. Bij de sluis en op de plas staan de punten vast; op de Rotte volgt hij de stuurboordwal van de vaarroute.
#include "sloep_weg.h"

#include <algorithm>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double STAPJE = 4.0;                                   // m tussen twee punten van de lijn
constexpr double WAL = 2.4, DEEL = 0.27, MEEST = 7.0;            // m uit de wal; en zo ver uit het midden: een deel van de breedte, hooguit zoveel m
constexpr double PAAL = 0.8;                                      // m vrij water: minder telt als wal
constexpr size_t BUREN = 4;
constexpr double BEGIN = 100.0, EIND = 1750.0, KIJKT = 40.0;     // m langs de vaarroute vanaf de sluis; en zo ver opzij zoekt hij de wal

// langs en dwars van de sluis (m, deur a is 0); van buiten naar de deur en andersom
const Vector2 ERIN_BOEZEM[] = {{-62.0, -14.0}, {-48.0, -13.5}, {-36.0, -13.0}, {-24.0, -8.0}, {-14.0, -2.5}, {-6.0, -0.1}, {-1.0, 0.0}, {6.0, 0.0}, {21.0, 0.0}};
const Vector2 ERUIT_BOEZEM[] = {{-6.0, 0.0}, {-14.0, -0.6}, {-26.0, -2.8}, {-45.0, -5.5}, {-62.0, -8.0}};
const Vector2 ERIN_PLAS[] = {{160.0, 24.0}, {128.0, 21.0}, {112.0, 19.0}, {100.0, 15.0}, {88.0, 12.5}, {74.0, 10.0}, {62.0, 6.0}, {52.0, 1.6}, {44.0, 0.2}, {34.0, 0.0}, {28.0, 0.0}, {21.0, 0.0}, {6.0, 0.0}};
const Vector2 ERUIT_PLAS[] = {{34.0, 0.0}, {48.0, 0.0}, {58.0, 2.0}, {74.0, 5.0}, {90.0, 7.0}, {104.0, 10.0}, {116.0, 14.0}, {135.0, 16.0}, {160.0, 16.0}};
constexpr double WACHT_BOEZEM = -36.0, WACHT_PLAS = 88.0;        // m langs: hier wacht hij

// rondjes over de plas, op de kaart
const std::vector<Vector2> RONDJE[SLOEP_RONDJES] = {
	{{-600.0, 205.0}, {-480.0, 235.0}, {-330.0, 225.0}, {-180.0, 150.0}, {-160.0, 20.0}, {-260.0, -60.0}, {-380.0, -10.0}, {-440.0, 90.0}, {-520.0, 165.0}, {-600.0, 192.0}},
	{{-600.0, 205.0}, {-450.0, 250.0}, {-250.0, 270.0}, {0.0, 210.0}, {130.0, 60.0}, {60.0, -120.0}, {-110.0, -190.0}, {-260.0, -110.0}, {-390.0, 30.0}, {-500.0, 160.0}, {-600.0, 192.0}},
	{{-600.0, 205.0}, {-440.0, 240.0}, {-230.0, 180.0}, {-60.0, 40.0}, {20.0, -150.0}, {-60.0, -290.0}, {-190.0, -300.0}, {-250.0, -180.0}, {-330.0, -40.0}, {-430.0, 100.0}, {-520.0, 170.0}, {-600.0, 192.0}}};

/// Door elk punt een vloeiende lijn (Catmull-Rom), om de STAPJE m een punt.
std::vector<Vector2> vloeiend(const std::vector<Vector2>& w) {
	std::vector<Vector2> uit;
	for (size_t i = 0; i + 1 < w.size(); i++) {
		const Vector2 a = w[i > 0 ? i - 1 : 0], b = w[i], c = w[i + 1], d = w[std::min(i + 2, w.size() - 1)];
		const int n = maxi(1, static_cast<int>(b.distance_to(c) / STAPJE));
		// rechte stukken langs de deuren blijven recht: de bocht hangt af van de afstand tot de buren
		const double l = b.distance_to(c), lb = maxf(a.distance_to(b), 1e-6), ld = maxf(c.distance_to(d), 1e-6);
		const Vector2 mb = i == 0 ? c - b : ((b - a) * (l / lb) + (c - b)) * 0.5, mc = i + 2 == w.size() ? c - b : ((c - b) + (d - c) * (l / ld)) * 0.5;
		for (int k = 0; k < n; k++) {
			const double t = static_cast<double>(k) / n, t2 = t * t, t3 = t2 * t;
			uit.push_back(b * (2.0 * t3 - 3.0 * t2 + 1.0) + mb * (t3 - 2.0 * t2 + t) + c * (3.0 * t2 - 2.0 * t3) + mc * (t3 - t2));
		}
	}
	uit.push_back(w.back());
	return uit;
}

/// De vaarroute vanaf de sluis de Rotte op, aan de rechterkant voor wie zo vaart (kant 1) of juist terugkomt (-1). Van de sluis af geteld.
std::vector<Vector2> rotte(const route::Vaarroute& r, double kant, const std::function<double(const Vector2&)>& vrij) {
	struct Plaats { Vector2 m, zij; double sb, bb; };
	std::vector<Plaats> rij;
	double som = 0.0, volgende = BEGIN;
	for (size_t i = 2; i < r.lijn.size() && volgende < EIND; i++) {      // lijn[1] ligt voor de sluis
		const Vector2 a = r.lijn[i - 1], d = r.lijn[i] - a;
		const double lang = d.length();
		const Vector2 v = d / lang, zij = Vector2(-v.y, v.x) * kant;
		for (; volgende < som + lang && volgende < EIND; volgende += STAPJE) {
			const Vector2 m = a + v * (volgende - som);
			const auto wal = [&](double op) {
				double ver = 0.0;
				while (ver < KIJKT && vrij(m + zij * (op * ver)) > PAAL) ver += 0.5;
				return ver;
			};
			rij.push_back({m, zij, wal(1.0), wal(-1.0)});
		}
		som += lang;
	}
	std::vector<Vector2> uit;
	for (size_t i = 0; i < rij.size(); i++) {
		double sb = 1e9, bb = 1e9;      // wat er iets verder langs de wal uitsteekt telt ook: hij zwalkt niet tussen de palen door
		for (size_t k = i > BUREN ? i - BUREN : 0; k < std::min(rij.size(), i + BUREN + 1); k++) sb = minf(sb, rij[k].sb), bb = minf(bb, rij[k].bb);
		uit.push_back(rij[i].m + rij[i].zij * minf((sb - bb) * 0.5 + minf((sb + bb) * DEEL, MEEST), sb - WAL));
	}
	for (int ronde = 0; ronde < 12; ronde++) for (size_t i = 1; i + 1 < uit.size(); i++) uit[i] = (uit[i - 1] + uit[i] * 2.0 + uit[i + 1]) * 0.25;
	return uit;
}
}

Vector2 SloepWeg::op(double m) const {
	const size_t i = static_cast<size_t>(std::clamp<std::ptrdiff_t>(std::upper_bound(s.begin(), s.end(), m) - s.begin(), 1, static_cast<std::ptrdiff_t>(s.size()) - 1));
	return p[i - 1] + (p[i] - p[i - 1]) * clampf((m - s[i - 1]) / maxf(s[i] - s[i - 1], 1e-6), 0.0, 1.0);
}

Vector2 SloepWeg::langs(double m) const {
	const Vector2 d = op(minf(m + 1.0, lang())) - op(maxf(m - 1.0, 0.0));
	return d / maxf(d.length(), 1e-6);
}

double SloepWeg::zoek(const Vector2& q, double bij) const {
	double beste = bij, ver = 1e18;
	for (double m = maxf(0.0, bij - 8.0); m <= minf(lang(), bij + 25.0); m += 0.5) {
		const double d = op(m).distance_squared_to(q);
		if (d < ver) ver = d, beste = m;
	}
	return beste;
}

SloepWeg sloep_weg(const Plas& plas, int rondje, const std::function<double(const Vector2&)>& vrij) {
	const route::Sluis& k = plas.route->sluizen.lijst[0];
	SloepWeg uit;
	std::vector<Vector2> w = rotte(*plas.route, -1.0, vrij);      // hij komt eraan, dus de rechterkant is de andere
	std::reverse(w.begin(), w.end());
	const auto erbij = [&](const auto& punten) { for (const Vector2& q : punten) w.push_back(k.a + k.r * q.x + k.q * q.y); };
	erbij(ERIN_BOEZEM);
	erbij(ERUIT_PLAS);
	w.insert(w.end(), RONDJE[rondje].begin(), RONDJE[rondje].end());
	erbij(ERIN_PLAS);
	erbij(ERUIT_BOEZEM);
	const std::vector<Vector2> terug = rotte(*plas.route, 1.0, vrij);
	w.insert(w.end(), terug.begin(), terug.end());
	uit.p = vloeiend(w);
	uit.s.push_back(0.0);
	for (size_t i = 1; i < uit.p.size(); i++) uit.s.push_back(uit.s.back() + uit.p[i].distance_to(uit.p[i - 1]));
	// waar hij de deuren en de wachtplaatsen passeert
	const auto passeert = [&](double langs, size_t vanaf, double& m) {
		for (size_t i = maxi(1, static_cast<int64_t>(vanaf)); i < uit.p.size(); i++) {
			const Vector2 a = uit.p[i - 1] - k.a, b = uit.p[i] - k.a;
			const double la = a.dot(k.r) - langs, lb = b.dot(k.r) - langs;
			if (la * lb > 0.0 || la == lb || absf(b.dot(k.q)) > 30.0) continue;
			m = lerpf(uit.s[i - 1], uit.s[i], la / (la - lb));
			return i;
		}
		return uit.p.size();
	};
	size_t i = passeert(WACHT_BOEZEM, 0, uit.sluis[0].wacht);
	i = passeert(0.0, i, uit.sluis[0].erin);
	i = passeert(k.lang, i, uit.sluis[0].eruit);
	i = passeert(WACHT_PLAS, i, uit.sluis[1].wacht);      // op de heenweg
	i = passeert(WACHT_PLAS, i + 1, uit.sluis[1].wacht);
	i = passeert(k.lang, i, uit.sluis[1].erin);
	passeert(0.0, i, uit.sluis[1].eruit);
	uit.sluis[0].van = 0;
	uit.sluis[1].van = 1;
	return uit;
}

}  // namespace vletspel
