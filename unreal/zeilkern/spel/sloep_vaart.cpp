// Hoe een sloep vaart: zijn lijn volgen, op tijd zien wie er aankomt, en wijken voor wie voorrang heeft.
#include "sloepen.h"

namespace vletspel {

using namespace wedstrijd;

namespace {
constexpr double PLAS_MS = 1.35, ROTTE_MS = 1.6, SLUIS_MS = 1.0, KOLK_MS = 0.6;      // m/s: 5 km/u op de plas en 6 op de Rotte is het hoogste dat mag (folder Vaarnetwerk Rotte)
constexpr double TREK = 0.18, REM = 0.35;                        // m/s2; de schroef achteruit remt harder dan hij trekt
constexpr double DRAAI = 0.30, DRAAI_IN = 0.35;                  // rad/s, en rad/s2: hij komt langzaam in zijn bocht
constexpr double ZIE_VER = 9.0;                                  // m: zo ver vooruit op zijn lijn stuurt hij
constexpr double ZIET_S = 30.0, RUIM = 14.0, NOOD_S = 9.0, NOOD = 5.0;      // s en m: een boot die zo dichtbij komt telt mee; en dit is ook voor wie voorrang heeft te dichtbij
constexpr double GROOT_RUIM = 20.0;                              // m om een schip van 20 m of meer
constexpr double KANT = 1.8, KANT_RUIM = 5.0;                    // m vrij water: minder kan niet, en liever zoveel
constexpr double HOEKEN[] = {0.0, 12.0, -12.0, 25.0, -25.0, 40.0, -40.0, 60.0, -60.0, 85.0, -85.0};      // graden, + is naar bakboord
constexpr double SNEL[] = {1.0, 0.5, 0.0};
}

double VletSpel::Binnen::Sloepen::water(const Vector2& p) const {
	return -b.plas.land_sdf(p.x, p.y);
}

double VletSpel::Binnen::Sloepen::vaart_hier(const Sloep& s) const {
	const SloepWeg::Sluis& q = s.weg->sluis[mini(s.sluis, 1)];
	if (s.fase == ERIN || s.fase == LIGT) return s.m < q.erin - 14.0 ? SLUIS_MS : KOLK_MS;
	if (s.fase == ERUIT) return s.m - LANG * 0.5 < q.eruit ? KOLK_MS : SLUIS_MS;
	if (s.sluis < 2 && s.m > q.wacht - 25.0) return SLUIS_MS;
	return b.plas.op_route(s.nu.plek.x) ? ROTTE_MS : PLAS_MS;
}

/// Loopt zijn eigen weg vrij van andere boten? Wie voor hem uit vaart en harder gaat, telt niet.
bool VletSpel::Binnen::Sloepen::vrij_voor(const Sloep& s, double tot) const {
	const bool krap = s.fase != VAART;
	for (const Buur& q : buren) {
		if (q.zelf == &s || q.v.plek.distance_to(s.nu.plek) > tot - s.m + 25.0) continue;
		for (double m = s.m + LANG * 0.5 - 0.5; m <= tot; m += 0.75) {
			if (afstand_lijnstuk(s.weg->op(m), q.a, q.b) > BREED * 0.5 + q.r + (krap ? 0.25 : 0.9)) continue;
			if (q.v.vaart.dot(s.weg->langs(m)) > s.vaart + 0.2 && m > s.m + LANG) break;
			return false;
		}
	}
	return true;
}

/// Tien keer per seconde: wie komt er aan, en hoe blijf ik daar vrij van? Bij de sluis is er geen ruimte om uit te wijken; daar wacht hij.
void VletSpel::Binnen::Sloepen::kijk(Sloep& s) {
	const Vector2 naar = s.weg->op(minf(s.m + ZIE_VER, s.weg->lang())) - s.nu.plek;
	const Vector2 recht = naar / maxf(naar.length(), 1e-6);
	const double v = maxf(vaart_hier(s), 0.4);
	if (s.fase != VAART || (s.sluis < 2 && s.m > s.weg->sluis[s.sluis].wacht - 12.0)) {
		s.wijk = 0.0;
		s.hard = vrij_voor(s, s.m + LANG * 0.5 + (s.fase == VAART ? 7.0 : 2.5)) ? 1.0 : 0.0;
		return;
	}
	const Vector2 wind = b.env.wind_vec();
	struct Let { const Buur* q; double ruim; };
	std::vector<Let> let;
	for (const Buur& q : buren) {
		if (q.zelf == &s) continue;
		Vaartuig ik{"", s.nu.plek, recht * v, std::atan2(-getal(recht.y), getal(recht.x)), Vaartuig::MOTOR, LANG};
		const Nadering c = nadering(ik, q.v);
		const double dik = q.r + (q.v.lengte >= 20.0 ? q.a.distance_to(q.b) * 0.5 : 0.0);
		if (c.nu > 90.0 || (!c.nadert && c.nu > RUIM + dik)) continue;
		if (c.afstand < NOOD + dik && c.t < NOOD_S) {
			let.push_back({&q, NOOD + dik});
			if (!q.voorrang) continue;
		}
		if (c.afstand > RUIM + dik || c.t > ZIET_S) continue;
		if (!q.voorrang || q.v.vaart.length() < 0.2 || beslis(ik, q.v, wind).wijkt != ANDER) let.push_back({&q, (q.v.lengte >= 20.0 ? GROOT_RUIM : RUIM) + dik});
	}
	if (let.empty()) {
		s.wijk = 0.0;
		s.hard = 1.0;
		return;
	}
	double beste = 1e9, wijk = 0.0, hard = 0.0;
	for (const double graden : HOEKEN) {
		const double om = deg_to_rad(graden);
		const Vector2 r(recht.x * std::cos(om) + recht.y * std::sin(om), recht.y * std::cos(om) - recht.x * std::sin(om));
		double kant = 1e9;
		for (double ver = 4.0; ver <= 32.0; ver += 4.0) kant = minf(kant, water(s.nu.plek + r * ver) + (graden == 0.0 ? 1.5 : 0.0) + ver * 0.02);      // zijn eigen lijn is al goedgekeurd
		if (kant < KANT) continue;
		const double wal = graden == 0.0 ? 0.0 : 1.2 * clampf((KANT_RUIM - kant) / (KANT_RUIM - KANT), 0.0, 1.0);
		for (const double deel : SNEL) {
			if (deel == 0.0 && graden != 0.0) continue;
			double prijs = absf(graden) / 60.0 + (graden > 0.0 ? 0.35 : 0.0) + (deel == 1.0 ? 0.0 : deel == 0.0 ? 1.4 : 0.5) + wal;      // liever naar stuurboord en achterlangs
			if (absf(om - s.wijk) < 0.05 && absf(deel - s.hard) < 0.1) prijs -= 0.3;      // niet steeds van gedachten wisselen
			for (const Let& l : let) {
				const Vaartuig ik{"", s.nu.plek, r * (v * deel), 0.0, Vaartuig::MOTOR, LANG};
				const Nadering c = nadering(ik, l.q->v);
				const double t = minf(c.t, ZIET_S), dichtst = c.t > ZIET_S ? (l.q->v.plek - ik.plek + (l.q->v.vaart - ik.vaart) * t).length() : c.afstand;
				if (dichtst < l.ruim) prijs += (4.0 + 8.0 * (1.0 - t / ZIET_S)) * (l.ruim - dichtst) / l.ruim;
				if (c.nadert && dichtst < l.ruim * 1.5 && l.q->v.vaart.length() > 0.4 && (ik.plek + ik.vaart * t - l.q->v.plek - l.q->v.vaart * t).dot(l.q->v.boeg()) > 0.0) prijs += 0.8;      // voor zijn boeg langs
			}
			if (prijs < beste) beste = prijs, wijk = om, hard = deel;
		}
	}
	s.wijk = wijk;
	s.hard = hard;
}

/// Langs zijn eigen lijn terug, tot hij weer buiten de deuren ligt.
void VletSpel::Binnen::Sloepen::achteruit(Sloep& s) {
	bool vrij = true;
	for (const Buur& q : buren) if (q.zelf != &s) vrij = vrij && afstand_lijnstuk(s.weg->op(s.m - LANG * 0.5 - 2.0), q.a, q.b) > BREED * 0.5 + q.r + 0.3;
	s.vaart = move_toward(s.vaart, vrij ? -0.45 : 0.0, TREK * STAP);
	s.m += s.vaart * STAP;
	s.nu.plek = s.nu.plek + (s.weg->op(s.m) - s.nu.plek) * minf(1.0, 2.0 * STAP) + s.weg->langs(s.m) * (s.vaart * STAP);
	const Vector2 v = s.weg->langs(s.m);
	s.nu.yaw += wrapf(std::atan2(-getal(v.y), getal(v.x)) - s.nu.yaw, -GD_PI, GD_PI) * STAP;
}

void VletSpel::Binnen::Sloepen::stuurwiel(Sloep& s) { s.nu.roer = lerpf(s.nu.roer, clampf(-s.draait / DRAAI, -1.0, 1.0), 0.08); }

/// Een rekenstap varen.
void VletSpel::Binnen::Sloepen::vaar(Sloep& s) {
	s.nu.plek = s.nu.plek + s.duw * STAP;
	s.duw = s.duw * std::exp(-STAP / 1.5);
	deint(s);
	if (s.fase == TERUG) return achteruit(s);
	const double was_m = s.m;
	s.m = s.weg->zoek(s.nu.plek, s.m);
	const Vector2 naar = s.weg->op(minf(s.m + (s.fase == VAART ? ZIE_VER : 5.0), s.weg->lang())) - s.nu.plek;
	const double moet = std::atan2(-getal(naar.y), getal(naar.x)) + s.wijk, mis = wrapf(moet - s.nu.yaw, -GD_PI, GD_PI);
	const double stil = rem_voor(s) - s.m;
	double doel = vaart_hier(s) * s.hard * clampf(1.35 - absf(mis), 0.35, 1.0);
	doel = stil <= 0.05 ? 0.0 : minf(doel, std::sqrt(2.0 * 0.6 * TREK * stil));
	s.vaart = move_toward(s.vaart, doel, (doel < s.vaart ? REM : TREK) * STAP);
	const double wil = naar.length() > 0.5 ? clampf(mis * 0.9, -DRAAI, DRAAI) * minf(1.0, s.vaart / 0.5) : 0.0;
	s.draait = move_toward(s.draait, wil, DRAAI_IN * STAP);
	s.nu.yaw = wrapf(s.nu.yaw + s.draait * STAP, -GD_PI, GD_PI);
	s.nu.plek = s.nu.plek + s.boeg() * (s.vaart * STAP);
	stuurwiel(s);
	s.stil_t = s.vaart > 0.1 || s.m > was_m + 0.02 ? 0.0 : s.stil_t + STAP;
}

/// Op de golven, rustig: hij is zwaar en breed.
void VletSpel::Binnen::Sloepen::deint(Sloep& s) const {
	const Vector2 v = s.boeg(), z(-v.y, v.x);
	const double t = b.env.sim_time;
	const auto hoog = [&](const Vector2& p) { return b.plas.water_y(b.env, p.x, p.y, t); };
	const double boeg = hoog(s.nu.plek + v * (LANG * 0.35)), hek = hoog(s.nu.plek - v * (LANG * 0.35)), sb = hoog(s.nu.plek + z * (BREED * 0.35)), bb = hoog(s.nu.plek - z * (BREED * 0.35));
	const double traag = 1.0 - std::exp(-STAP / 0.35);
	s.nu.hoogte = lerpf(s.nu.hoogte, (boeg + hek + sb + bb) * 0.25, traag);
	s.nu.duik = lerpf(s.nu.duik, std::atan2(boeg - hek, LANG * 0.7) + 0.008 * s.vaart, traag);
	s.nu.helling = lerpf(s.nu.helling, -0.7 * std::atan2(sb - bb, BREED * 0.7) + 0.05 * s.draait * s.vaart, traag);
}

}  // namespace vletspel
