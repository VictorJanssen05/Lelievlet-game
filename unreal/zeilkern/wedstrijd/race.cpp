// Klok, stand en uitwijken in een wedstrijd (scripts/gameplay/wedstrijd_mode.gd en vaarregels.gd).
#include "race.h"

#include <algorithm>

#include "race_baan.h"

namespace wedstrijd {

static constexpr double WIJK_M = 7.0, WIJK_S = 12.0;      // zo dichtbij en zo ver vooruit wijkt een computerboot
static_assert(Race::MAX_BOTEN < boten::VLETTEN, "elke tegenstander heeft een eigen boot");

Race::Race(const Baan& b, int aantal, EnvState& e, const LakeData* p, int eigen) : baan(b), env(e), plas(p) {
	static const double OPZIJ[] = {-12.0, 12.0, -4.0, 4.0}, ACHTER[] = {18.0, 23.0, 28.0, 20.0};
	for (int i = 0; i < std::min(aantal, MAX_BOTEN); i++) {
		Tegenstander a;
		a.boot = boten::tegenstander(eigen, i);
		a.naam = boten::VLOOT[a.boot].naam;
		a.opzij = OPZIJ[i];
		a.achter = ACHTER[i];
		a.loop = std::make_unique<BaanLoop>(baan, [](const std::string&, const std::string&) {});
		const Vector2 s = startplek(i + 1);
		a.schipper.boot.rekenstap = 1.0 / 60.0;
		a.schipper.boot.leg(s.x, s.y, baan.koers);
		a.schipper.boot.u = 1.0;
		a.schipper.rond = 7.0;
		a.schipper.baan = 35.0;
		wacht_rondje(a);
		boten.push_back(std::move(a));
	}
}

Vector2 startplek(const Baan& baan, int n) {
	static const double RIJ[] = {0.0, 1.0, -1.0, 2.0, -2.0};
	const Poort& g = baan.poorten.front();
	return g.midden - g.richting * (ACHTER_LIJN + n / 5 * 12.0) + rechts_van(g.richting) * RIJ[n % 5] * 9.0;
}

std::vector<Vaartuig> Race::vaartuigen() const {
	std::vector<Vaartuig> uit;
	for (const Tegenstander& a : boten) uit.push_back({a.naam, a.schipper.boot.plek(), a.schipper.boot.snelheid(), a.schipper.boot.yaw()});
	return uit;
}

void Race::stap(double dt, const Vaartuig& speler) {
	klok += dt;
	kijk_t -= dt;
	if (kijk_t <= 0.0) {
		kijk_t = 0.1;
		laat_wijken(speler);
	}
	std::vector<boten::Buur> alle{{speler.plek.x, speler.plek.y, speler.yaw}};
	for (const Tegenstander& a : boten) alle.push_back({a.schipper.boot.plek().x, a.schipper.boot.plek().y, a.schipper.boot.yaw()});
	for (size_t i = 0; i < boten.size(); i++) {
		std::vector<boten::Buur> anderen = alle;
		anderen.erase(anderen.begin() + static_cast<std::ptrdiff_t>(i) + 1);
		stuur(boten[i]);
		boten[i].schipper.stap(env, plas, anderen, dt);
	}
}

/// Achter de ander langs, of van hem af als ze naast elkaar varen.
static double wijk_koers(const Vaartuig& a, const Vaartuig& b) {
	const Vector2 va = a.boeg(), vb = b.boeg(), naar = b.plek - a.plek;
	if (va.dot(vb) <= 0.7) return kompas_van(naar - vb * 11.0);
	const double h = -signf(getal(va.x) * naar.y - getal(va.y) * naar.x) * deg_to_rad(25.0);
	return kompas_van(Vector2(va.x * std::cos(h) - va.y * std::sin(h), va.x * std::sin(h) + va.y * std::cos(h)));
}

double uitwijken(const std::vector<Vaartuig>& alle, size_t i, const Vector2& wind) {
	double eerst = WIJK_S, koers = NAN;
	for (size_t j = 0; j < alle.size(); j++) {
		if (i == j) continue;
		const Nadering c = nadering(alle[i], alle[j]);
		if (!c.nadert || c.afstand > WIJK_M || c.t > eerst) continue;
		if (beslis(alle[i], alle[j], wind).wijkt == ANDER && c.nu > 9.0) continue;      // wie voorrang heeft houdt koers, tot het echt misgaat
		eerst = c.t;
		koers = wijk_koers(alle[i], alle[j]);
	}
	return koers;
}

void Race::laat_wijken(const Vaartuig& speler) {
	std::vector<Vaartuig> alle = vaartuigen();
	alle.push_back(speler);
	for (size_t i = 0; i < boten.size(); i++) boten[i].schipper.wijk_koers = uitwijken(alle, i, env.wind_vec());
}

std::vector<Race::Regel> Race::stand(const BaanLoop& speler, const Vector2& plek) const {
	const auto regel = [](const std::string& naam, const BaanLoop& l, const Vector2& p, double tijd, bool jij) {
		return Regel{naam, tijd, l.volgende, l.doel() ? p.distance_to(l.doel()->midden) : 0.0, jij};
	};
	std::vector<Regel> uit{regel("Jij", speler, plek, speler.stand == BaanLoop::BINNEN ? speler.eind_t + speler.straf : -1.0, true)};
	for (const Tegenstander& a : boten) uit.push_back(regel(a.naam, *a.loop, a.schipper.boot.plek(), a.tijd, false));
	std::stable_sort(uit.begin(), uit.end(), [](const Regel& p, const Regel& q) {
		if ((p.tijd >= 0.0) != (q.tijd >= 0.0)) return p.tijd >= 0.0;
		if (p.tijd >= 0.0) return p.tijd < q.tijd;
		return p.poort != q.poort ? p.poort > q.poort : p.nog < q.nog;
	});
	return uit;
}

}  // namespace wedstrijd
