// De spelregels van schade. De energie komt uit de contactkracht van de boot; de diepte van een deuk volgt uit plastisch membraan,
// w = sqrt(E / (pi s t)), met s = 235 MPa (gewoon scheepsstaal) en t = 3 mm. De hardheid per materiaal en de drempels zijn geschat.
#include "schade_regels.h"

#include <cstdio>
#include <cstring>

#include "../bron/gd.h"
#include "plaats.h"

namespace eigen {

namespace {
constexpr double VLOEI = 235.0e6, PLAAT = 0.003, ZICHT = 1.5;      // Pa, m; ZICHT: iets dieper, dan zie je hem van de steiger
constexpr double E_KRAS = 28.0, E_LAK = 70.0, E_DEUK = 230.0;      // J, na aftrek van materiaal en stootwil
constexpr double F_SCHUUR = 320.0;                                 // N, na aftrek: lichter glijden laat niets na
constexpr double DICHTBIJ = 0.22;                                  // m: hierbinnen wordt een oude plek erger
constexpr double STOOTWIL = 0.22, STOOT_R = 0.75;                  // deel van de klap dat een stootwil doorlaat, en m eromheen
constexpr double HARD[STEEN + 1] = {0.35, 1.0, 0.95, 0.8, 0.6, 0.05, 0.12, 0.6};      // deel van de energie dat in jouw boot gaat zitten
constexpr double VER = 1e9;

double rond(double v, double stap) { return std::floor(v / stap + 0.5) * stap; }
double meng(double a, double b, double t) { return a + (b - a) * t; }
Plaats rond(const Plaats& p) { return {rond(p.x, 0.001), rond(p.y, 0.001), rond(p.z, 0.001)}; }

/// Hoeveel laat een stootwil hier door? 1 = er hangt er geen.
double stootwil(const Klap& k) {
	if (!k.stoot || std::fabs(k.z) < 0.35) return 1.0;
	double uit = 1.0;
	for (const double x : {-1.0, 0.75}) uit = std::min(uit, meng(STOOTWIL, 1.0, trap(STOOT_R * 0.6, STOOT_R, std::fabs(k.x - x))));
	return uit;
}

int zelf_zaad(const Schade& s, const Klap& k, int64_t tijd) {
	uint64_t h = 1469598103934665603ull;
	for (const int64_t w : {static_cast<int64_t>(std::floor(k.x * 100.0 + 0.5)), static_cast<int64_t>(std::floor(k.z * 100.0 + 0.5)), static_cast<int64_t>(s.plekken.size()), static_cast<int64_t>(s.deuken.size()), tijd})
		h = (h ^ static_cast<uint64_t>(w)) * 1099511628211ull, h ^= h >> 29;
	return static_cast<int>(h % 100000);
}

struct Wens { Zone zone; double x, kant, hoog, r; Soort soort; double ernst, hoek; };

void zet_plek(Schade& s, std::vector<Wijziging>& uit, const Huid& huid, const Wens& w, int zaad, int64_t tijd) {
	Huid::Punt q;
	if (!huid.op(w.zone, std::clamp(w.x, -2.35, 2.4), w.kant, w.hoog, q)) return;
	const bool vol = s.plekken.size() >= static_cast<size_t>(MAX_PLEKKEN);
	SchadePlek* buur = nullptr;
	double bd = vol ? VER : DICHTBIJ;
	for (SchadePlek& p : s.plekken) {
		if (p.zone != w.zone || ver(p.p, q.p) >= bd) continue;
		bd = ver(p.p, q.p);
		buur = &p;
	}
	if (buur) {      // nog een keer op dezelfde plek: die wordt erger
		const double was = buur->ernst;
		double nu = std::max(was, w.ernst);
		if (w.soort != SCHUUR && std::fabs(was - w.ernst) < 0.25) nu = std::min(1.0, nu + 0.06);
		if (nu - was < 0.02 && buur->stap == SCHUREN) return;
		buur->ernst = rond(nu, 0.01);
		buur->stap = SCHUREN;      // half gerepareerd en weer geraakt: opnieuw schuren
		buur->gaaf = false;
		if (w.soort == SCHRAM) buur->soort = SCHRAM;
		uit.push_back({false, buur->id, buur->ernst, 0.0});
		return;
	}
	if (vol) return;
	SchadePlek p;
	p.id = nieuw_id(s);
	p.zone = w.zone;
	p.p = rond(q.p);
	p.n = rond(q.n);
	p.r = rond(w.r, 0.001);
	p.zaad = zaad;
	p.soort = w.soort;
	p.ernst = rond(w.ernst, 0.01);
	p.hoek = rond(w.hoek, 0.01);
	p.tijd = tijd;
	s.plekken.push_back(p);
	uit.push_back({false, p.id, p.ernst, 0.0});
}

double diepte(double e) { return std::min(DIEP_MAX, ZICHT * std::sqrt(std::max(0.0, e) / (zeil::GD_PI * VLOEI * PLAAT))); }
double straal(double diep) { return std::clamp(0.15 + 3.6 * diep, 0.15, 0.33); }

void zet_deuk(Schade& s, std::vector<Wijziging>& uit, const Huid& huid, const Klap& k, double e, double kant, double hoog, int zaad, int64_t tijd) {
	Huid::Punt q;
	if (!huid.op(ROOD, std::clamp(k.x, -2.35, 2.4), kant, hoog < 0.1 ? hoog : zaad % 2 == 0 ? 0.62 : 0.8, q)) return;
	const double diep = diepte(e);
	Deuk* buur = nullptr;
	double bd = s.deuken.size() < static_cast<size_t>(MAX_DEUKEN) ? 0.20 : VER;
	for (Deuk& d : s.deuken) {
		if (ver(d.p, q.p) >= bd) continue;
		bd = ver(d.p, q.p);
		buur = &d;
	}
	if (buur) {      // dezelfde deuk, dieper: arbeid telt op, dus de diepten in het kwadraat
		const double was = buur->diep;
		buur->diep = rond(std::min(DIEP_MAX, std::sqrt(was * was + diep * diep)), 0.0005);
		buur->r = rond(std::max(buur->r, straal(buur->diep)), 0.001);
		if (buur->diep > was) uit.push_back({true, buur->id, 0.0, buur->diep});
		return;
	}
	// de plaat buigt vooral loodrecht op zichzelf, een beetje mee met de richting van de klap
	Plaats n = een_lang(q.n + Plaats{k.nx, 0.0, k.nz} * 0.45);
	if (punt(n, q.n) < 0.5) n = q.n;
	Deuk d;
	d.id = nieuw_id(s);
	d.p = rond(q.p);
	d.n = rond(n);
	d.r = rond(straal(diep), 0.001);
	d.diep = rond(diep, 0.0005);
	d.zaad = zaad;
	d.tijd = tijd;
	s.deuken.push_back(d);
	uit.push_back({true, d.id, 0.0, d.diep});
}
}

bool Huid::lees(const std::string& json) {
	const zeil::Variant d = zeil::Variant::lees_json(json);
	if (!d.has("van") || !d.has("stap")) return false;
	const char* const namen[3] = {"rood", "geel", "beige"};
	for (int z = 0; z < 3; z++) {
		rijen[z].clear();
		if (!d.has(namen[z])) return false;
		for (const zeil::Variant& rij : d[namen[z]]) {
			rijen[z].emplace_back();
			for (const zeil::Variant& q : rij) rijen[z].back().push_back({{0.0, q[0].getal(), q[1].getal()}, {q[2].getal(), q[3].getal(), q[4].getal()}});
		}
		if (rijen[z].empty()) return false;
	}
	van = d["van"].getal();
	stap = d["stap"].getal();
	return stap > 0.0;
}

bool Huid::op(Zone zone, double x, double kant, double hoog, Punt& uit) const {
	if (!er() || zone > BEIGE) return false;
	const std::vector<std::vector<Punt>>& r = rijen[zone];
	const int n = static_cast<int>(r.size()), half = n / 2;
	int i = std::clamp(static_cast<int>(std::lround((x - van) / stap)), 0, n - 1);
	while (r[static_cast<size_t>(i)].empty() && i != half) i += half > i ? 1 : -1;
	const std::vector<Punt>& rij = r[static_cast<size_t>(i)];
	if (rij.empty()) return false;
	const Punt& q = rij[static_cast<size_t>(std::clamp(static_cast<int>(std::lround(hoog * (static_cast<double>(rij.size()) - 1.0))), 0, static_cast<int>(rij.size()) - 1))];
	const double xx = van + i * stap;
	uit.p = {std::fabs(xx - x) < stap ? x : xx, q.p.y, q.p.z * kant};
	uit.n = een_lang({q.n.x, q.n.y, q.n.z * kant});
	return true;
}

std::vector<Wijziging> verwerk(Schade& s, const Klap& k, const Huid& huid, int64_t tijd, int zaad) {
	std::vector<Wijziging> uit;
	const double wil = stootwil(k), hard = HARD[k.stof] * wil, kant = k.z >= 0.0 ? 1.0 : -1.0;
	if (zaad < 0) zaad = zelf_zaad(s, k, tijd);
	if (k.schuur) {
		const double f = k.druk * (0.4 + 0.6 * hard) * wil;
		if (hard < 0.1 || f < F_SCHUUR) return uit;
		const double ernst = std::clamp(0.10 + 0.5 * (f - F_SCHUUR) / 2600.0, 0.10, 0.62);
		zet_plek(s, uit, huid, {zaad % 5 < 3 ? GEEL : BEIGE, k.x, kant, 0.8, std::clamp(k.weg * 0.55, 0.13, 0.22), zaad % 3 > 0 ? SCHUUR : KRAS, ernst, 0.0}, zaad, tijd);
		return uit;
	}
	const double e = k.e * hard;
	if (e < E_KRAS) return uit;
	const double schamp = std::clamp(std::fabs(k.vt) / std::max(0.2, k.v), 0.0, 3.0), ernst = std::clamp(0.12 + 0.30 * std::log(e / E_KRAS), 0.12, 1.0);
	double hoog = 0.75;
	Zone zone = GEEL;
	if (k.wal) {      // langs de grond: onderin
		zone = ROOD;
		hoog = 0.0;
	} else if (e < E_LAK) zone = zaad % 4 < 3 ? GEEL : BEIGE;
	zet_plek(s, uit, huid, {zone, k.x, kant, hoog, meng(0.13, 0.23, ernst), schamp > 1.0 || e < E_LAK ? KRAS : SCHRAM, ernst, 0.25 * std::sin(zaad)}, zaad, tijd);
	if (e >= E_LAK && zone == GEEL)      // stevig: de plaat erboven of eronder mee
		zet_plek(s, uit, huid, {ROOD, k.x + 0.05 * std::sin(zaad * 1.7), kant, zaad % 2 == 0 ? 0.85 : 0.45, meng(0.14, 0.24, ernst), schamp > 1.0 ? KRAS : SCHRAM, std::max(0.15, ernst - 0.12), 0.35 * std::sin(zaad * 2.3)}, zaad + 1, tijd);
	if (e >= E_DEUK) zet_deuk(s, uit, huid, k, e - E_DEUK * 0.6, kant, hoog, zaad, tijd);
	return uit;
}

void oude_schram(Schade& s, const Huid& huid, Zone zone, double x, double kant, double hard, int zaad) {
	std::vector<Wijziging> uit;
	zet_plek(s, uit, huid, {zone, x, kant, 0.3 + 0.1 * (zaad % 6), meng(0.15, 0.24, hard), SCHRAM, meng(0.4, 0.8, hard), 0.0}, zaad, 0);
}

int niveau(const std::vector<Wijziging>& w) {
	int uit = 0;
	for (const Wijziging& q : w) uit = std::max(uit, q.deuk ? (q.diep < 0.018 ? 3 : q.diep < 0.035 ? 4 : 5) : q.ernst < 0.3 ? 1 : 2);
	return uit;
}

std::string uitleg(const Klap& k, int niveau, const std::string& stoottoets) {
	static const char* const WAT[6] = {"", "Een krasje in de lak.", "Au, dat is lakschade.", "Bonk! Een kleine deuk en lakschade.", "BONK! Een flinke deuk in de romp.", "KRAK! Zware schade aan je romp."};
	std::string tip = "Laat de zeilen eerder killen, dan heb je minder vaart.";
	if (k.wal) tip = "Hier is het te ondiep: houd meer afstand van de kant.";
	else if (k.v > 1.2) {
		char vaart[32];
		std::snprintf(vaart, sizeof vaart, "%.1f", k.v * 3.6);
		if (char* p = std::strchr(vaart, '.')) *p = ',';
		tip = "Je kwam aan met " + std::string(vaart) + " km/u. Vier op tijd de schoten en laat de vlet uitlopen.";
	} else if (!k.stoot && std::fabs(k.z) > 0.6) tip = "Hang je stootwillen buiten (" + stoottoets + ") voordat je aanlegt.";
	else if (k.x > 1.8) tip = "Stuur eerder weg en leg langszij aan, dan raakt je boeg niets.";
	return std::string(WAT[std::clamp(niveau, 0, 5)]) + " " + tip;
}

bool verbrand(Schade& s, const Deuk& d, const Huid& huid, int64_t tijd) {
	const double kant = d.p.z >= 0.0 ? 1.0 : -1.0;
	double beste = 0.5;
	for (int i = 0; i < 5; i++) {
		Huid::Punt h, nu;
		if (!huid.op(ROOD, d.p.x, kant, i / 4.0, h)) continue;
		if (!huid.op(ROOD, d.p.x, kant, beste, nu) || ver(d.p, h.p) < ver(d.p, nu.p)) beste = i / 4.0;
	}
	std::vector<Wijziging> uit;
	zet_plek(s, uit, huid, {ROOD, d.p.x, kant, beste, std::clamp(d.r * 0.95, 0.15, 0.24), SCHRAM, 0.95, 0.0}, d.zaad + 7, tijd);
	return !uit.empty();
}

int nieuw_id(Schade& s) {
	for (const SchadePlek& p : s.plekken) s.teller = std::max(s.teller, p.id);
	for (const Deuk& d : s.deuken) s.teller = std::max(s.teller, d.id);
	return ++s.teller;
}

}  // namespace eigen
