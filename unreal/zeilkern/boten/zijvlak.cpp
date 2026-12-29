// Uitleg staat in zijvlak.h. De formules zijn die van de vlet (bron/boat_physics.cpp): een plaat in het water met zijn slankheid (Fossati), en dwarsstroom per stuk.
#include "zijvlak.h"
#include "../bron/boat_physics.h"

namespace boten {

static constexpr double WATER = 1000.0, LUCHT = 1.225;
static constexpr double CLMAX = 1.0, CD0 = 0.012, RENDEMENT = 0.6;      // van het zwaard van de vlet
static constexpr double CD_WIND = 1.0;                                 // van de vlet, voor romp en opbouw

static constexpr double SCHUIN = 0.18;                                  // per rad: schuin van voren grijpt de wind verder naar voren aan, schuin van achteren verder naar achteren (Blendermann)

static double op_hoogte(double h) { return std::pow(maxf(0.3, h) / 4.0, 0.14); }      // als bij de vlet

void Zijvlak::lees(const Variant& z) {
	romp.clear(), vinnen.clear(), lucht.clear();
	double opp = 0.0, mx = 0.0, diepst = 0.0, voor = -99.0, achter = 99.0;
	for (const Variant& s : z["onder"]) {
		const Stuk k{getal(s[0]), getal(s[1]), getal(s[2])};
		if (k.diep <= 0.0) continue;
		romp.push_back(k);
		opp += k.lang * k.diep, mx += k.x * k.lang * k.diep, diepst = maxf(diepst, k.diep);
		voor = maxf(voor, k.x + 0.5 * k.lang), achter = minf(achter, k.x - 0.5 * k.lang);
	}
	if (opp > 0.0) {
		const double slank = 2.0 * diepst * diepst / opp;      // het wateroppervlak spiegelt
		romp_opp = opp, romp_mid = mx / opp, romp_lang = voor - achter, romp_stijf = GD_TAU * slank / (slank + 2.0);
	}
	for (const Variant& s : z["vinnen"]) vinnen.push_back({getal(s[0]), 2.0 * getal(s[1]) * getal(s[1]) / getal(s[0]), getal(s[2]), getal(s[3])});
	for (const Variant& s : z["wind"]) lucht.push_back({getal(s[0]), getal(s[1]), getal(s[2]), op_hoogte(getal(s[3]))});
	lucht_lang = lucht.back().x - lucht.front().x;
	voor_op = getal(z["wind_voor"][0]), voor_neer = getal(z["wind_voor"][1]), voor_wind = op_hoogte(getal(z["wind_voor"][2]));
}

Zijvlak::Kracht Zijvlak::water(double u, double v, double r, const Ondiep& ondiep) const {
	Kracht k;
	// De romp als een lange, lage plaat: zolang het water erlangs stroomt grijpt het voorin aan, op een kwart van zijn lengte.
	const double x_romp = romp_mid + clampf(u / 0.2, -1.0, 1.0) * 0.25 * romp_lang;
	const double f_romp = -0.5 * WATER * romp_opp * romp_stijf * absf(u) * (v + r * x_romp) * ondiep.schuin;
	k.y += f_romp, k.n += f_romp * x_romp;
	// Recht opzij: per stuk, zodat ook het draaien remt.
	for (const Stuk& s : romp) {
		const double vl = v + r * s.x, f = -0.5 * WATER * cd_romp * s.lang * s.diep * vl * absf(vl) * ondiep.dwars;
		k.y += f, k.n += f * s.x;
	}
	// Loefbijter en scheg: het zwaard van de vlet, met zijn drukpunt op een kwart; laat het water los, dan schuift het naar het midden.
	for (const Vin& p : vinnen) {
		const double mid = 0.5 * (p.voor + p.achter), v_mid = v + r * mid, snel = std::hypot(u, v_mid);
		if (snel < 1e-4) continue;
		const double a = std::atan2(v_mid, absf(u)), los = BoatPhysics::_overtrek_fractie(a, p.slank, CLMAX);
		const Vector2 c = BoatPhysics::_vleugel_coefficienten(a, p.slank, CLMAX, CD0, RENDEMENT);
		const double q = 0.5 * WATER * p.opp * snel * snel, kant = u >= 0.0 ? 1.0 : -1.0;
		const double x = mid + kant * (1.0 - los) * 0.25 * (p.voor - p.achter);
		const double fy = -q * (c.x * std::cos(a) + c.y * std::sin(a));
		k.x += kant * q * (c.x * std::sin(a) - c.y * std::cos(a));
		k.y += fy, k.n += fy * x;
	}
	return k;
}

Zijvlak::Kracht Zijvlak::wind(double wx, double wy, double u, double v, double r, double hut) const {
	Kracht k;
	for (const Boven& b : lucht) {
		const double ax = wx * b.wind - u, ay = wy * b.wind - v - r * b.x;
		const double f = 0.5 * LUCHT * CD_WIND * lerpf(b.op, b.neer, hut) * std::hypot(ax, ay) * ay;
		k.y += f, k.n += f * b.x;
	}
	const double ax = wx * voor_wind - u, ay = wy * voor_wind - v;
	if (absf(ax) + absf(ay) > 1e-6) k.n -= k.y * SCHUIN * lucht_lang * (absf(std::atan2(ay, -ax)) - GD_PI * 0.5);
	k.x = 0.5 * LUCHT * CD_WIND * lerpf(voor_op, voor_neer, hut) * std::hypot(ax, ay) * ax;
	return k;
}

Vector2 Zijvlak::waait(EnvState& env, const Vector3& plek, const Vector3& voor, const Vector3& zij) {
	const Vector2 w = env.wind_vec_at(plek.x, plek.z, env.sim_time) * (env.wind_speed * env.gust_at(plek.x, plek.z, env.sim_time));
	return Vector2(w.x * voor.x + w.y * voor.z, w.x * zij.x + w.y * zij.z);
}

double Zijvlak::lateraalpunt(double u, double v) const {
	const Kracht k = water(u, v, 0.0, {});
	return k.n / (absf(k.y) > 1e-6 ? k.y : 1e-6);
}

double Zijvlak::windpunt(double hut) const {
	const Kracht k = wind(0.0, 10.0, 0.0, 0.0, 0.0, hut);
	return k.n / k.y;
}

}  // namespace boten
