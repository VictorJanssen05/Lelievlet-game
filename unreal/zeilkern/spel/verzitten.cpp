// Verzitten naar een andere bank (verzitten.h).
#include "verzitten.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"

namespace vletspel {

namespace {
constexpr double PI = 3.14159265358979;
/// Waar op de vloer een enkel kan staan, van achter naar voren, tussen de banken en de dekken; gemeten aan vlet_romp.glb en schouw_romp.glb.
constexpr double VAK[2][3][2] = {{{-1.33, -0.85}, {-0.36, 0.14}, {0.62, 1.10}}, {{-1.50, -0.82}, {-0.22, 0.78}, {1.33, 1.86}}};
constexpr double BANK_HOOG = 0.38;                    // m: bovenkant van een bank
constexpr double SCHOEN = 0.17;                       // m van zijn enkel tot net onder zijn zool, met wat ruimte
constexpr double STAP = 0.32, OVER = 0.58;            // s per stap, en per been dat over een bank gaat
constexpr double PAS = 0.42;                          // m
constexpr double SPREID = 0.10;                       // m: zo ver staan zijn voeten naast de lijn waarover hij gaat
constexpr double LANE = 0.29, LANE_BUITEN = 0.42;     // m uit het midden: naast de zwaardkast en de mast, en nog op de vloer
constexpr double NAAST_ELKAAR = 0.45;                 // m
constexpr double OP = 0.55, ZIT = 0.75;               // s om op te staan en te gaan zitten
constexpr double KAST = 0.17;                         // m: zo ver blijven zijn voeten naast het midden
constexpr double DIEP = 1.62;                         // rad: onder de giek door
constexpr double VOOR_MAST = 0.26;                    // m: zo ver blijven zijn heupen achter de mast
constexpr double MAST_VOOR = 0.06, BIJ_MAST = 0.22;   // m: de mast staat voor het lummelbeslag, en zo ver blijft het midden van zijn hoofd ervandaan
constexpr double HAND_VOOR = 0.30, HAND_OP = 0.16, HAND_ZIJ = 0.20;      // m vanaf zijn heupen: zijn handen onderweg
constexpr double BUIGT = 4.5;                         // rad/s
double glad(double a, double b, double x) { return zeil::smoothstep(a, b, x); }
double kijkt(const std::vector<float>& h) { return std::atan2(-h[8], h[6]); }      // rad naar links vanaf de boeg
int vak(const double (&v)[3][2], double x) { return x < 0.5 * (v[0][1] + v[1][0]) ? 0 : x < 0.5 * (v[1][1] + v[2][0]) ? 1 : 2; }

/// De houding met zijn heupen op nul en recht vooruit.
std::vector<float> kaal(const Lijf& lijf, const std::vector<float>& h) {
	const std::array<double, 3> m = lijf.heup_in(h);
	const double hoek = -kijkt(h), c = std::cos(hoek), s = std::sin(hoek);
	std::vector<float> uit = h;
	for (size_t i = 0; i + 2 < h.size(); i += 3) {
		const bool punt = i % 12 == 9;
		const double x = h[i] - (punt ? m[0] : 0.0), z = h[i + 2] - (punt ? m[2] : 0.0);
		uit[i] = static_cast<float>(c * x + s * z);
		uit[i + 1] = static_cast<float>(h[i + 1] - (punt ? m[1] : 0.0));
		uit[i + 2] = static_cast<float>(-s * x + c * z);
	}
	return uit;
}
}

void Verzitten::begin(const Lijf& lijf, const Stand& nu, const Stand& naar, bool schouw, const std::vector<double>& zitten) {
	loopt = true;
	van = nu;
	t = 0.0;
	stappen.clear();
	for (auto& e : elleboog) std::fill(e, e + 3, 0.0);
	const P3 ha = lijf.heup_in(van), hb = lijf.heup_in(naar);
	P3 a[2], b[2];
	for (int k = 0; k < 2; k++) begin_voet[k] = a[k] = lijf.enkel_in(van, k), b[k] = lijf.enkel_in(naar, k);
	hier = kijkt(van);
	const double daar = kijkt(naar);
	om_zit = std::remainder(daar - hier, 2.0 * PI);
	// hij loopt aan de kant waar hij straks zit; naar het achterdek, aan lij, gaat hij pas op het laatst
	const bool keert = std::fabs(om_zit) > 1.2;
	const bool naar_dek = keert && hb[0] > ha[0];
	const double kant = keert ? (naar_dek ? hb[2] : ha[2]) : std::fabs(hb[2]) < 0.05 || (hb[2] * ha[2] < 0.0 && std::fabs(ha[2]) > 0.2 && hb[0] < ha[0]) ? ha[2] : hb[2];
	zij = std::copysign(std::clamp(std::fabs(kant == ha[2] ? ha[2] : hb[2]), LANE, LANE_BUITEN), kant);
	if (!keert) for (const double z : zitten) if (std::fabs(zij - z) < NAAST_ELKAAR) {      // daar zit iemand: aan de andere kant langs
		zij = std::copysign(LANE_BUITEN, -z);
		break;
	}
	const double (&v)[3][2] = VAK[schouw ? 1 : 0];
	const double xa = 0.5 * (a[0][0] + a[1][0]), xb = 0.5 * (b[0][0] + b[1][0]), richting = xb >= xa ? 1.0 : -1.0;
	const int va = vak(v, xa), vb = vak(v, xb);

	double nu_t = 0.25;      // eerst gaat zijn gewicht naar zijn voeten
	const auto stap = [&](int k, const P3& p, bool over) {
		const double lang = over ? OVER : STAP;
		stappen.push_back({k, p, nu_t, lang, over});
		nu_t += 0.92 * lang;
	};
	const auto plek = [&](double x, int k) {      // hij loopt met zijn gezicht naar de boeg
		double z = zij + (k == 0 ? -SPREID : SPREID);
		if (std::fabs(z) < KAST) z = std::copysign(KAST, zij);
		return P3{x, 0.5 * (a[0][1] + a[1][1]), z};
	};
	const auto loop = [&](double van_x, double tot_x, int eerst) {
		const int n = static_cast<int>(std::ceil(std::fabs(tot_x - van_x) / PAS - 0.25));
		for (int i = 1; i <= n; i++) for (const int k : {eerst, 1 - eerst}) stap(k, plek(van_x + (tot_x - van_x) * i / n, k), false);
	};
	const int eerst = ha[2] > hb[2] ? 0 : 1;      // de voet aan de kant waar hij heen gaat
	double x = xa;
	const auto dwars = [&](double van_z, double tot_z, double y) {      // een stuk opzij gaat in kleine stappen
		const int n = static_cast<int>(std::ceil(std::fabs(tot_z - van_z) / PAS)), links = tot_z < van_z ? 0 : 1;
		for (int i = 1; i < n; i++) for (const int k : {links, 1 - links}) stap(k, {x, y, van_z + (tot_z - van_z) * i / n + (k == 0 ? -SPREID : SPREID)}, false);
	};
	if (va != vb || naar_dek) dwars(0.5 * (a[0][2] + a[1][2]), zij, 0.5 * (a[0][1] + a[1][1]));
	draai_van = keert ? nu_t : 0.0;
	for (int w = va; w != vb; w += richting > 0.0 ? 1 : -1) {
		const int volgend = w + (richting > 0.0 ? 1 : -1);
		const double rand = richting > 0.0 ? v[w][1] : v[w][0], over = richting > 0.0 ? v[volgend][0] : v[volgend][1];
		loop(x, rand, eerst);
		for (const int k : {eerst, 1 - eerst}) stap(k, plek(over, k), true);
		x = over;
	}
	if (va != vb) dwars(zij, 0.5 * (b[0][2] + b[1][2]), 0.5 * (b[0][1] + b[1][1]));
	if (keert) {      // op de plaats omdraaien, naast de mast; de voet aan de buitenkant van de draai gaat eerst
		const int buiten = om_zit > 0.0 ? 1 : 0;
		if (va == vb) {
			for (const double f : {0.45, 0.85}) for (const int k : {buiten, 1 - buiten}) {
				const double hoek = hier + om_zit * f, l = k == 0 ? SPREID : -SPREID;
				const double mx = x + (xb - x) * f, mz = zij;
				stap(k, {mx - std::sin(hoek) * l, a[k][1], mz - std::cos(hoek) * l}, false);
			}
		}
	}
	draai_tot = nu_t;
	if (keert && !naar_dek) dwars(zij, 0.5 * (b[0][2] + b[1][2]), 0.5 * (b[0][1] + b[1][1])), x = xb;
	for (const int k : {eerst, 1 - eerst}) stap(k, b[k], false);
	einde = nu_t + 0.08 * STAP;
	if (!keert) draai_tot = einde;
	duur = einde + 0.45;
}

Verzitten::P3 Verzitten::voet_nu(int k, double& los) const {
	P3 p = begin_voet[k];
	los = 0.0;
	for (const Stap& s : stappen) {
		if (s.voet != k || t <= s.van_t) continue;
		const double f = std::clamp((t - s.van_t) / s.duur, 0.0, 1.0);
		if (f >= 1.0) {
			p = s.naar;
			continue;
		}
		const double g = s.over ? glad(0.22, 0.80, f) : glad(0.0, 1.0, f), op = s.over ? glad(0.0, 0.36, f) * (1.0 - glad(0.68, 1.0, f)) : glad(0.0, 0.42, f) * (1.0 - glad(0.58, 1.0, f));
		const double top = s.over ? BANK_HOOG + SCHOEN : std::max(p[1], s.naar[1]) + 0.06;
		for (size_t as = 0; as < 3; as++) p[as] += (s.naar[as] - p[as]) * g;
		p[1] += (top - p[1]) * op;
		los = op;
	}
	return p;
}

Verzitten::Stand Verzitten::volg(double dt, Lijf& lijf, const Stand& naar, const Omgeving& om) {
	t += dt;
	if (t >= duur) {
		loopt = false;
		return naar;
	}
	const double op = glad(0.0, OP, t) * (1.0 - glad(duur - ZIT, duur, t));      // 1: hij is van zijn bank af
	const double ver = glad(0.0, duur, t), begint = 1.0 - glad(0.0, OP, t), zit = glad(duur - ZIT, duur, t);
	double los[2];
	P3 e[2] = {voet_nu(0, los[0]), voet_nu(1, los[1])};
	const double af = glad(einde - 0.1, duur, t);      // hoe hij straks zit beweegt zelf ook
	for (int k = 0; k < 2; k++) {
		const P3 b = lijf.enkel_in(naar, k);
		for (size_t as = 0; as < 3; as++) e[k][as] += (b[as] - e[k][as]) * af;
	}
	const P3 ha = lijf.heup_in(van), hb = lijf.heup_in(naar);

	// zijn heupen boven de voet die staat, en zo hoog als zijn benen toelaten
	const double g0 = 1.0 - 0.75 * los[0], g1 = 1.0 - 0.75 * los[1];
	P3 heup{(e[0][0] * g0 + e[1][0] * g1) / (g0 + g1), 0.0, (e[0][2] * g0 + e[1][2] * g1) / (g0 + g1)};
	const double hoek = hier + om_zit * glad(draai_van, draai_tot, t);
	heup[0] -= 0.10 * std::cos(hoek);      // hij loopt gebogen: zijn zitvlak steekt naar achteren
	heup[2] += 0.10 * std::sin(hoek);
	if (om.kast && heup[0] > om.giek[0] - VOOR_MAST) heup[0] += (om.giek[0] - VOOR_MAST - heup[0]) * (std::fabs(om_zit) < 1.2 ? 1.0 : (hb[0] > ha[0] ? 1.0 - glad(draai_van - 0.2, draai_van + 0.3, t) : glad(draai_tot - 0.4, draai_tot + 0.2, t)));      // in de vlet staat de mast voor de voorste bank

	// gebogen, en dieper als de giek boven zijn heupen of zijn hoofd hangt
	if (t > dt && dt > 1e-6) giek_snel += (std::clamp((om.giek[2] - giek_was) / dt, -4.0, 4.0) - giek_snel) * (1.0 - std::exp(-dt * 15.0));
	else giek_snel = 0.0;
	giek_was = om.giek[2];
	double onder = 0.0;
	for (const double voor : {0.0, 0.45}) {
		const double x = heup[0] + voor * std::cos(hoek), z = heup[2] - voor * std::sin(hoek), achter = om.giek[0] - x;
		const double a = achter * std::tan(std::clamp(om.giek[2], -1.4, 1.4)) - z, b = achter * std::tan(std::clamp(om.giek[2] + 0.5 * giek_snel, -1.4, 1.4)) - z;      // nu en zo meteen
		if (om.giek[3] > 0.1 && heup[0] < om.giek[0] - 0.05 && achter > 0.05 && achter < om.giek[3] + 0.1) onder = std::max(onder, a * b < 0.0 ? 1.0 : 1.0 - glad(0.25, 0.50, std::min(std::fabs(a), std::fabs(b))));
	}
	const double loopt_zo = std::fabs(om_zit) < 1.2 ? 0.50 : 0.15, wil = loopt_zo + (DIEP - loopt_zo) * onder;
	buk = t <= dt ? wil : buk + std::clamp(wil - buk, -BUIGT * dt, BUIGT * dt);
	const double been = 0.80, diep = std::clamp((buk - 0.5) / (DIEP - 0.5), 0.0, 1.0);
	double hoog = 0.80 - 0.18 * diep;
	for (int k = 0; k < 2; k++) {
		const double naast = std::hypot(heup[0] - e[k][0], heup[2] - e[k][2]);
		hoog = std::min(hoog, e[k][1] + std::sqrt(std::max(0.12, been * been - naast * naast)) + 0.30 * los[k]);
	}
	heup[1] = std::max(hoog, 0.52);
	for (size_t as = 0; as < 3; as++) heup[as] += (ha[as] - heup[as]) * begint + (hb[as] - heup[as]) * zit;

	Verzet v;
	for (size_t as = 0; as < 3; as++) v.schuif[as] = heup[as];
	v.draai = hoek + std::remainder(kijkt(naar) - hier - om_zit, 2.0 * PI) * zit;
	v.buk = buk * op;
	for (int k = 0; k < 2; k++) {
		std::copy(e[k].begin(), e[k].end(), v.enkel[k]);
		const double zijwaarts = k == 0 ? HAND_ZIJ : -HAND_ZIJ, c = std::cos(v.draai), q = std::sin(v.draai);
		v.hand[k].f = v.hand[k].knik = op;
		v.hand[k].plek = {heup[0] + c * HAND_VOOR - q * zijwaarts, heup[1] + HAND_OP * (1.0 - 1.4 * diep), heup[2] - q * HAND_VOOR - c * zijwaarts};
		v.hand[k].was = &elleboog[k];
		v.hand[k].mee = t <= dt ? 1.0 : 1.0 - std::exp(-dt * 8.0);
	}
	const Stand los_van = lijf.tussen(kaal(lijf, van), kaal(lijf, naar), ver);
	Stand uit = lijf.verzet(los_van, v);
	// met zijn hoofd naast de mast: wat hij te dichtbij komt gaat hij weg
	const P3 kop = lijf.hoofd_in(uit);
	const double mx = kop[0] - om.giek[0] - MAST_VOOR, mz = kop[2], ver_weg = std::hypot(mx, mz);
	const double ernaast = glad(-0.25, 0.0, heup[0] - om.giek[0]), ruim = std::max(0.0, BIJ_MAST - ver_weg) / std::max(ver_weg, 0.02);
	const double terug = std::clamp( -BIJ_MAST + 0.45 * glad(0.18, 0.40, std::fabs(mz)) - mx, -0.33, 0.0);      // achter de mast gaat hij naar achteren, ernaast opzij
	const double opzij[2] = {terug * (1.0 - ernaast) + mx * ruim * ernaast, mz * ruim * ernaast};
	if (opzij[0] == 0.0 && opzij[1] == 0.0) return uit;
	v.schuif[1] = std::max(std::min(v.schuif[1], 0.52), v.schuif[1] - 0.4 * std::fabs(opzij[0]));
	v.schuif[0] += opzij[0], v.schuif[2] += opzij[1];
	for (auto& h : v.hand) h.plek[0] += opzij[0], h.plek[2] += opzij[1];
	return lijf.verzet(los_van, v);
}

}  // namespace vletspel
