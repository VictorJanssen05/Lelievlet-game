// Zeeschouw Aphrodite op en neer: rollen, stampen en deinen. Per vak links en rechts: hoeveel hoger het water daar staat dan de romp gewend is,
// maal het waterlijnvlak, is de opwaartse kracht. Dezelfde berekening als ThorPhysics::_deinen.
#include "zeeschouw.h"

namespace boten {

namespace {
constexpr double RHO = 1000.0, G = 9.81, DT = Motorboot::STAP;
constexpr double DEMPING = 0.22, ROL_DEMPING = 0.08;               // deel van de kritische demping; dat laatste met een kiel en een platte bodem
constexpr double DIEPTE = 2.5;                                     // m water op de plas
constexpr double TRIM[][2] = {{0.0, 0.0}, {0.25, 0.1}, {0.35, 0.6}, {0.45, 2.4}, {0.55, 3.6}};      // graden boeg omhoog naar het getal van Froude
double trim(double fn) {
	for (int i = 1; i < 5; i++) if (fn <= TRIM[i][0]) return lerpf(TRIM[i - 1][1], TRIM[i][1], (fn - TRIM[i - 1][0]) / (TRIM[i][0] - TRIM[i - 1][0]));
	return TRIM[4][1];
}
}

/// De spanten samen in een paar stukken; links en rechts op 0,29 x de breedte, dan klopt ook het traagheidsmoment van het waterlijnvlak.
void Zeeschouw::maak_vakken(double dx) {
	const size_t n = spanten.size();
	double lcf = 0.0;
	for (size_t i = 0; i < VAKKEN; i++) {
		double z2 = 0.0, kb = 0.0;
		Vak q{};
		for (size_t j = n * i / VAKKEN; j < n * (i + 1) / VAKKEN; j++) {
			const Span& s = spanten[j];
			q.vlak += s.breed * dx, q.x += s.breed * dx * s.x, q.inhoud += s.opp * dx, kb += s.opp * dx * s.druk, z2 += std::pow(s.breed, 3.0) * dx / 12.0;
		}
		awp += q.vlak;
		lcf += q.x;
		q.x /= maxf(q.vlak, 1e-6);
		q.naast = maxf(std::sqrt(z2 / maxf(q.vlak, 1e-6)), 0.05);
		q.druk = -kb / maxf(q.inhoud, 1e-4);
		vakken[i] = q;
	}
	lcf /= awp;
	double k_vlak = 0.0;
	for (const Vak& q : vakken) k_stamp += RHO * G * q.vlak * std::pow(q.x - lcf, 2.0), k_vlak += RHO * G * q.vlak * q.naast * q.naast;
	k_rol = kg * G * gm - k_vlak;      // wat er bij komt naast wat de vakken al doen: het drukpunt ligt onder het zwaartepunt
}

void Zeeschouw::deinen(EnvState& env, const Variant& trek, double y_romp, double y_achter, double y_wind) {
	const Vector3 f3 = voor(), s3 = zij();
	const double sp = std::sin(stamp), sr = std::sin(rol), t = env.sim_time;
	const bool volgend = nat_t >= 0.0 && absf(t - nat_t - DT) < 0.002;      // vorige stap bekend? (na een sprong niet)
	nat_t = t;
	const double m_h = kg * 1.8, i_y = kg * std::pow(0.25 * lang, 2.0) * 1.8, i_x = kg * std::pow(0.40 * bwl, 2.0) * 1.2;
	const double c_h = 2.0 * DEMPING * std::sqrt(RHO * G * awp * m_h) / awp;
	double fz = zeil_k.y, m_st = zeil_m.z, m_ro = -zeil_m.x + tuig.zwaard_kracht.z * (kg_y - tuig.zwaard_y()), hoog[VAKKEN];
	golven = {};
	for (size_t i = 0; i < VAKKEN; i++) {
		const Vak& k = vakken[i];
		double h[2];
		for (int kant = 0; kant < 2; kant++) {
			const double zz = kant == 1 ? k.naast : -k.naast;
			const Vector3 p = pos + f3 * k.x + s3 * zz;
			h[kant] = env.golfdruk(p.x, p.z, k.druk, t);
			double& was = nat_was[i * 2 + static_cast<size_t>(kant)];
			const double nu = h[kant] - (diep + k.x * sp + zz * sr), dn = volgend ? clampf((nu - was) / DT, -1.5, 1.5) : 0.0;
			was = nu;
			const double f = k.vlak * 0.5 * (RHO * G * nu + c_h * dn);
			fz += f, m_st += f * k.x, m_ro += f * zz;
		}
		hoog[i] = 0.5 * (h[0] + h[1]);
		const double opzij = -RHO * G * k.inhoud * (h[1] - h[0]) / (2.0 * k.naast);      // een dwarse golfhelling duwt haar opzij
		golven.y += opzij, golven.n += opzij * k.x;
	}
	for (size_t i = 0; i < VAKKEN; i++) {
		const size_t a = i > 0 ? i - 1 : 0, b = i + 1 < VAKKEN ? i + 1 : i;
		golven.x -= RHO * G * vakken[i].inhoud * (hoog[b] - hoog[a]) / (vakken[b].x - vakken[a].x);
	}
	const Vector3 pr = pos + f3 * schroef_x;
	const double onder = clampf((env.water_height(pr.x, pr.z, t) - (diep + schroef_x * sp + schroef_y * std::cos(rol))) / (PROP_D * 0.5), -1.0, 1.0);
	in_water = 1.0 - (std::acos(onder) - onder * std::sqrt(1.0 - onder * onder)) / GD_PI;

	// inzakken in ondiep water (Tuck)
	const double fd = minf(absf(u) / std::sqrt(G * DIEPTE), 0.85);
	fz -= RHO * G * awp * 1.46 * kg / RHO / (lwl * lwl) * fd * fd / std::sqrt(1.0 - fd * fd);
	for (const Variant& l : trek) {      // sleeplijnen, en wie er meevaart
		const Vector3 p = l[0], q = l[1];
		fz += q.y;
		m_ro += -q.dot(s3) * (p.y - kg_y) + q.y * p.z;
		m_st += -q.dot(f3) * (p.y - kg_y) + q.y * p.x;
	}
	diep_v += fz / m_h * DT;
	diep += diep_v * DT;

	// zijkrachten onder het zwaartepunt laten haar in de bocht naar buiten hellen; het koppel van de schroef helt mee
	const double kant = hendel < -NEUTRAL ? -1.0 : hendel > NEUTRAL ? 1.0 : 0.0;
	const double m_rol = m_ro - k_rol * sr + y_romp * (kg_y + 0.30) + y_achter * (kg_y - roer_y) - y_wind * (wind_y - kg_y) + HAND * schroef_q * kant;
	rol_v += (m_rol - 2.0 * ROL_DEMPING * std::sqrt(kg * G * maxf(gm, 0.1) * i_x) * rol_v) / i_x * DT;
	rol = clampf(rol + rol_v * DT, -0.6, 0.6);

	const double trim_vaart = deg_to_rad(trim(absf(u) / std::sqrt(G * lwl))) * (u > 0.0 ? 1.0 : 0.3);
	const double m_gas = ((1.0 - ZOG) * stuw - weerstand(u) * signf(u)) * (kg_y - schroef_y);      // gas geven duwt onder het zwaartepunt en trekt de boeg omhoog
	stamp_v += (m_st + k_stamp * trim_vaart + m_gas) / i_y * DT;
	stamp += stamp_v * DT;
	if (std::isnan(stamp) || std::isnan(rol) || std::isnan(diep)) stamp = rol = diep = stamp_v = rol_v = diep_v = 0.0;
}

}  // namespace boten
