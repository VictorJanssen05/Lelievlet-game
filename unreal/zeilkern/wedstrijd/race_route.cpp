// Waar een computerboot langs moet: wachten achter de lijn, op tijd starten, om de boeien en terug als hij iets mist
// (scripts/gameplay/wedstrijd_mode.gd).
#include "race.h"

namespace wedstrijd {

static constexpr double ROND = 7.0, RUIMTE = 9.0, WACHT_ACHTER = 30.0;      // m
static constexpr double NAAR_LIJN = 1.3;                                    // m/s, waarmee ze schatten wanneer ze naar de lijn moeten
static constexpr double RUIM_AANLOPEN = 14.0;                               // m opzij extra: de draai kost ruimte, en afvallen kan altijd nog
static constexpr double VRIJ_VAN_WAL = 35.0;                               // m: dichter bij de kant kan hij niet keren
static const double AAN_DE_WIND = deg_to_rad(57.0);                         // wat ze echt halen, met verlijeren
using Punten = std::vector<Vector2>;

static Punten samen(std::initializer_list<Punten> stukken) {
	Punten uit;
	for (const Punten& p : stukken) uit.insert(uit.end(), p.begin(), p.end());
	return uit;
}

bool Race::in_de_wind(const Vector2& d) const { return d.dot(richting_van(baan.wind_van)) > std::cos(deg_to_rad(boten::Schipper::DOOD)); }

/// De richting zelf, of de dichtstbijzijnde koers die nog te zeilen is.
Vector2 Race::bezeild(const Vector2& d) const {
	if (!in_de_wind(d)) return d;
	return richting_van(baan.wind_van + (wrapf(kompas_van(d) - baan.wind_van, -GD_PI, GD_PI) >= 0.0 ? AAN_DE_WIND : -AAN_DE_WIND));
}

/// Richting waarin je bij poort i aankomt.
Vector2 Race::heen(size_t i) const {
	const auto& p = baan.poorten;
	if (i >= p.size() || i == 0) return p[std::min(i, p.size() - 1)].richting;
	return (p[i].midden - p[i - 1].midden).normalized();
}

/// Een lijn die in de wind ligt: begin schuin erachter (kant 1 = rechts), dan haalt hij hem over één boeg.
Vector2 Race::aanloop(const Tegenstander& a, double kant) const {
	const size_t i = a.loop->volgende;
	const Poort& g = baan.poorten[i < baan.poorten.size() ? i : 0];      // wie binnen is, vaart terug naar achter de startlijn
	return g.midden - g.richting * a.achter + rechts_van(g.richting) * kant * (a.achter * std::tan(AAN_DE_WIND) + RUIM_AANLOPEN);
}
Punten Race::over_een_boeg(const Tegenstander& a, double kant) const {
	const size_t i = a.loop->volgende;
	const Poort& g = baan.poorten[i];
	return {aanloop(a, kant), g.midden, g.midden + (g.richting - rechts_van(g.richting) * kant * std::tan(AAN_DE_WIND)) * (4.0 + ROND), punten(a, i + 1)[0]};
}

/// Boeien liggen links: eerst rechts ernaast, dan erachterlangs.
Punten Race::punten(const Tegenstander& a, size_t i) const {
	if (i >= baan.poorten.size()) return {baan.poorten.back().midden + heen(baan.poorten.size() - 1) * 40.0};
	const Poort& g = baan.poorten[i];
	if (g.soort != Poort::BOEI) return {g.midden + rechts_van(g.richting) * a.opzij + g.richting * (4.0 + ROND)};
	const Vector2 r1 = rechts_van(heen(i)), r2 = rechts_van(heen(i + 1));
	return {g.midden + r1 * RUIMTE, g.midden + (r1 + r2).normalized() * RUIMTE * 1.1, g.midden + r2 * RUIMTE};
}

void Race::wacht_rondje(Tegenstander& a) {
	const Poort& g = baan.poorten.front();
	if (in_de_wind(g.richting)) {
		a.schipper.route({aanloop(a, 1.0), aanloop(a, -1.0)});
		return;
	}
	const Vector2 midden = g.midden - g.richting * WACHT_ACHTER, langs = richting_van(baan.wind_van + GD_PI * 0.5);      // wind van opzij, dat kan altijd
	a.schipper.route({midden + langs * 22.0, midden - langs * 22.0});
}

/// Bij een boei telt of hij er al omheen is, niet of hij precies over zijn punt voer. Anders draait hij rondjes.
void Race::schuif_op(Tegenstander& a) const {
	const Poort* g = a.loop->doel();
	auto& s = a.schipper;
	if (g == nullptr || g->soort != Poort::BOEI || s.nu + 1 >= s.punten.size()) return;
	const Vector2 bij = s.boot.plek() - g->midden, punt = s.punten[s.nu] - g->midden;
	if (bij.length() >= g->straal || punt.length() >= RUIMTE * 1.5) return;
	const double verder = -wrapf(std::atan2(getal(bij.y), getal(bij.x)) - std::atan2(getal(punt.y), getal(punt.x)), -GD_PI, GD_PI);
	if (verder > 0.0 && verder < GD_PI * 0.6) s.nu++;
}

void Race::stuur(Tegenstander& a) {
	auto& s = a.schipper;
	BaanLoop& l = *a.loop;
	const Vector2 plek = s.boot.plek();
	if (l.af()) return;
	if (klok >= AFTELLEN + voorsprong) {
		l.volg(plek, Vector2(std::cos(s.boot.yaw()), -std::sin(s.boot.yaw())), tijd());
		if (l.af()) {
			a.tijd = l.stand == BaanLoop::BINNEN ? tijd() + l.straf : -1.0;
			wacht_rondje(a);      // uit de weg: terug achter de startlijn
			return;
		}
	}
	const Poort& eerste = baan.poorten.front();
	if (a.poort < 0) {
		const bool op = in_de_wind(eerste.richting);
		const double nog = op ? plek.distance_to(s.punten[s.nu]) + a.achter / std::cos(AAN_DE_WIND) : (eerste.midden - plek).dot(eerste.richting);
		if (tot_start() + voorsprong > 0.5 + nog / NAAR_LIJN) return;
		if (op) {
			a.poort = 0;
			s.route(over_een_boeg(a, signf((s.punten[s.nu] - eerste.midden).dot(rechts_van(eerste.richting)))));
			return;
		}
	}
	schuif_op(a);
	const size_t i = l.volgende;
	const Poort& g = baan.poorten[i];
	const Punten hier = punten(a, i), hierna{punten(a, i + 1)[0]};
	const bool gemist = g.soort != Poort::BOEI && (plek - g.midden).dot(g.richting) > 3.0 && (s.punten[s.nu] - g.midden).dot(g.richting) > 0.0;
	if (static_cast<int>(i) != a.poort) {
		a.poort = static_cast<int>(i);
		a.keren = 0;
		s.route(samen({hier, hierna}));
	} else if (s.nu + 1 >= s.punten.size() || gemist) {      // alles gehad en toch niet door de poort of om de boei: nog een keer, met aanloop
		if (g.soort != Poort::BOEI && in_de_wind(g.richting)) {
			a.achter = minf(a.achter + 10.0, 45.0);      // met een langere aanloop
			s.route(over_een_boeg(a, (plek - g.midden).dot(rechts_van(g.richting)) >= 0.0 ? 1.0 : -1.0));
			return;
		}
		const Vector2 op = bezeild(heen(i));
		if (g.soort == Poort::BOEI) {      // recht op zijn punt naast de boei af, dan kruist hij er niet aan de verkeerde kant langs
			// Lukt het weer niet, dan met een langere aanloop en meer ruimte naar rechts: in de draai verliest hij hoogte, en anders
			// vaart hij steeds hetzelfde rondje. Met de wind van links kan dat niet, dan haalt hij het punt niet meer.
			const int keer = a.keren++ % 4;
			const bool wind_links = in_de_wind(heen(i)) && richting_van(baan.wind_van).dot(rechts_van(op)) < 0.0;
			const Vector2 naast = g.midden + rechts_van(op) * RUIMTE, ruim = rechts_van(op) * (wind_links ? 0.0 : 10.0 * keer);
			double terug = 32.0 + 16.0 * keer;
			Vector2 begin = naast - op * terug + ruim;
			while (plas != nullptr && terug > 20.0 && plas->land_sdf(begin.x, begin.y) > -VRIJ_VAN_WAL) begin = naast - op * (terug -= 6.0) + ruim;
			s.route(samen({{begin, naast}, {hier[1], hier[2]}, hierna}));
			return;
		}
		s.route(samen({{g.midden - op * 30.0}, hier, hierna}));
	}
}

}  // namespace wedstrijd
