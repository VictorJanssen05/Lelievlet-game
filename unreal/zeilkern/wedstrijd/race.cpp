// Klok, stand en uitwijken in een wedstrijd (scripts/gameplay/wedstrijd_mode.gd en vaarregels.gd).
#include "race.h"

#include <algorithm>

#include "race_baan.h"
#include "uitwijken.h"

namespace wedstrijd {

static constexpr double RUIM = 10.0;      // m tussen twee boten: bij een boei varen ze dichter langs elkaar dan op open water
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
		a.schipper.kijkt_uit = 0.25;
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

void Race::laat_wijken(const Vaartuig& speler) {
	std::vector<Vaartuig> alle = vaartuigen();
	alle.push_back(speler);
	std::vector<double> sturen;
	for (const Tegenstander& a : boten) sturen.push_back(a.schipper.stuurt);
	for (size_t i = 0; i < boten.size(); i++) {
		boten::Schipper& s = boten[i].schipper;
		s.wijk_koers = ruim_uitwijken(alle, i, {s.gewenst, s.wijk_koers, env.wind_from, sturen, plas, RUIM, false});
	}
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
