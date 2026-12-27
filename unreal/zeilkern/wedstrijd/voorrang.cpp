// De beslisboom voor voorrang en het oordeel achteraf (scripts/gameplay/bpr_referee.gd).
#include "voorrang.h"

#include <algorithm>

namespace wedstrijd {

static constexpr double GROOT_M = 20.0, GEVAAR_M = 14.0, GEVAAR_S = 18.0, BOTSING_M = 2.5, KRAP_M = 5.0, VOORLANGS_M = 15.0;
static constexpr double STRAF = 10.0, STRAF_BOTSING = 20.0;      // s

Nadering nadering(const Vaartuig& a, const Vaartuig& b) {
	const Vector2 r = b.plek - a.plek, w = b.vaart - a.vaart;
	const double w2 = w.length_squared(), t = w2 > 1e-9 ? maxf(0.0, -r.dot(w) / w2) : 0.0;
	return {t, (r + w * t).length(), r.length(), r.dot(w) < 0.0};
}

/// Hoek tussen de boeg van a en de richting naar b.
static double van_de_boeg(const Vaartuig& a, const Vaartuig& b) {
	const Vector2 r = b.plek - a.plek, f = a.boeg();
	return r.length_squared() < 1e-9 ? 0.0 : absf(std::atan2(getal(f.x) * r.y - getal(f.y) * r.x, f.dot(r)));
}
static bool loopt_op(const Vaartuig& a, const Vaartuig& b) { return van_de_boeg(b, a) > deg_to_rad(112.5) && a.vaart.dot(b.boeg()) > b.vaart.dot(b.boeg()) + 0.05; }
static bool wind_van_stuurboord(const Vaartuig& v, const Vector2& wind) { return -wind.dot(v.stuurboord()) >= 0.0; }

Besluit beslis(const Vaartuig& a, const Vaartuig& b, const Vector2& wind) {
	const bool groot_a = a.lengte >= GROOT_M, groot_b = b.lengte >= GROOT_M;
	if (groot_a != groot_b) return {groot_b ? IK : ANDER, GROOT};
	if (loopt_op(a, b)) return {IK, OPLOPEN};
	if (loopt_op(b, a)) return {ANDER, OPLOPEN};
	if (a.soort != b.soort) return {a.soort < b.soort ? IK : ANDER, SOORT};
	if (a.soort == Vaartuig::ZEIL) {
		const bool sa = wind_van_stuurboord(a, wind), sb = wind_van_stuurboord(b, wind);
		if (sa != sb) return {sa ? ANDER : IK, BOEG};
		return {(a.plek - b.plek).dot(-wind) > 0.0 ? IK : ANDER, LOEF};
	}
	if (van_de_boeg(a, b) < deg_to_rad(10.0) && van_de_boeg(b, a) < deg_to_rad(10.0)) return {BEIDE, RECHT_OP};
	return {(b.plek - a.plek).dot(a.stuurboord()) > 0.0 ? IK : ANDER, KRUISEN};
}

std::string uitleg(const Besluit& b, const Vaartuig& ik, const Vector2& wind) {
	const bool wijk = b.wijkt != ANDER;
	const std::string kop = b.regel == RECHT_OP ? "Allebei naar rechts." : wijk ? "Jij moet wijken. Ga achter hem langs." : "Jij hebt voorrang. Houd je koers.";
	switch (b.regel) {
		case GROOT: return kop + (wijk ? " Een groot schip gaat voor." : " Kleine boten wijken voor jou.");
		case OPLOPEN: return kop + (wijk ? " Wie inhaalt, wijkt." : " Hij haalt jou in, dus hij wijkt.");
		case SOORT: return kop + " Motor wijkt voor roeien, en roeien voor zeilen.";
		case BOEG: return kop + (wind_van_stuurboord(ik, wind) ? " Jij hebt de wind van stuurboord." : " Jij hebt de wind van bakboord.");
		case LOEF: return kop + (wijk ? " Jij ligt aan de kant van de wind (loef)." : " Hij ligt aan de kant van de wind (loef).");
		case KRUISEN: return kop + (wijk ? " Hij komt van rechts." : " Jij komt van rechts.");
		default: return kop;
	}
}

/// Aan welke kant van zijn boeg ligt de speler: 1 stuurboord, -1 bakboord, 0 = achter hem.
static int kant_van_boeg(const Vaartuig& ik, const Vaartuig& ander) {
	const Vector2 r = ik.plek - ander.plek;
	return r.dot(ander.boeg()) <= 0.0 ? 0 : r.dot(ander.stuurboord()) > 0.0 ? 1 : -1;
}

std::vector<Oordeel> Scheidsrechter::kijk(const Vaartuig& ik, const std::vector<Vaartuig>& anderen, const Vector2& wind, const std::vector<std::string>& geraakt) {
	std::vector<Oordeel> uit;
	raad.clear();
	double eerst = 1e9;
	for (const Vaartuig& b : anderen) {
		const Nadering c = nadering(ik, b);
		const bool gevaar = c.afstand < GEVAAR_M && c.t < GEVAAR_S && (c.nadert || c.nu < GEVAAR_M);
		auto i = bezig.find(b.naam);
		if (i == bezig.end()) {
			if (!gevaar) continue;
			const Besluit d = beslis(ik, b, wind);
			i = bezig.emplace(b.naam, Ontmoeting{d, uitleg(d, ik, wind), kant_van_boeg(ik, b)}).first;
		}
		Ontmoeting& o = i->second;
		const bool wijk = o.besluit.wijkt != ANDER;
		if (!o.geraakt && (c.nu < BOTSING_M || std::find(geraakt.begin(), geraakt.end(), b.naam) != geraakt.end())) {
			o.geraakt = o.fout = true;
			uit.push_back({Oordeel::AANVARING, "Botsing! Ook als je voorrang hebt, ga je op tijd opzij.", b.naam, STRAF_BOTSING});
		}
		if (wijk && !o.fout) {
			const int kant = kant_van_boeg(ik, b);
			const bool voorlangs = kant != 0 && o.kant != 0 && kant != o.kant && c.nu < VOORLANGS_M;
			if (kant != 0) o.kant = kant;
			if (voorlangs || c.nu < KRAP_M) {
				o.fout = true;
				uit.push_back({Oordeel::OVERTREDING, voorlangs ? "Je ging vlak voor hem langs. Ga de volgende keer achter hem langs." : "Je kwam te dichtbij. Jij moest wijken.", b.naam, STRAF});
			}
		}
		if (!gevaar && !c.nadert) {
			if (wijk && !o.fout) uit.push_back({Oordeel::GOED, "Netjes uitgeweken!", b.naam, 0.0});
			bezig.erase(i);
			continue;
		}
		if (c.t < eerst) {
			eerst = c.t;
			raad = o.zin;
			raad_wijken = wijk;
		}
	}
	return uit;
}

}  // namespace wedstrijd
