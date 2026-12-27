// Een motorboot die je zelf vaart (scripts/gameplay/tender_mode.gd).
#include "motorboot.h"

namespace boten {

static constexpr double OM_NA = 2.0;      // s omgeslagen, dan ligt hij vanzelf weer rechtop

bool Haventje::in(double x, double z, double rand) const {
	const Vector2 d = Vector2(x, z) - nul;
	const double a = d.dot(langs), b = d.dot(uit);
	return a >= van.x - rand && a <= tot.x + rand && b >= van.y - rand && b <= tot.y + rand;
}

void Motorboot::leg(double x, double z, double koers) {
	rib.reset_state(x, z, koers, 0.0);
	rib.trim = 0.4;
	gas = stuur = toeren = om_t = klap_ms = 0.0;
	nieuw.plek = rib.pos;
	nieuw.basis = rib.basis;
	vorig = nieuw;
	rib.water_override = [this](double px, double pz) { return haventje.in(px, pz, 0.4); };
}

/// Tweetakt: de toeren schieten op, zeker als de schroef uit het water komt.
void Motorboot::toerental() {
	const double g = absf(gas);
	double doel = 900.0 + 4800.0 * g * (rib.thrust > 0.0 || gas == 0.0 ? 1.0 : 1.15);
	if (rib.airborne || (rib.thrust == 0.0 && g > 0.1)) doel = 900.0 + 5600.0 * g;
	doel = minf(doel + 1700.0 * rib.vent * g, 6600.0);
	toeren = lerpf(toeren, doel, minf(1.0, STAP * (doel > toeren ? 9.0 : 4.0)));
}

void Motorboot::stap(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& obstakels) {
	const double g = bemand ? clampf(in.gas, -1.0, 1.0) : 0.0, s = bemand ? clampf(in.stuur, -1.0, 1.0) : 0.0;
	gas = move_toward(gas, g, STAP * (absf(g) > absf(gas) ? 1.6 : 2.5));
	stuur = move_toward(stuur, s, STAP * (s != 0.0 ? 3.5 : 4.5));
	rib.throttle = gas;
	rib.steer = stuur;
	if (bemand) rib.trim = clampf(rib.trim + in.trim * 0.5 * STAP, 0.0, 1.0);
	rib.obstacles = obstakels;
	const int64_t botsingen = rib.impact_count;
	const double vaart = rib.speed;
	rib.step(env, plas, STAP);
	if (rib.impact_count > botsingen) klap_ms = maxf(klap_ms, vaart);
	if (bemand) toerental();
	else toeren = 0.0;
	vorig = nieuw;
	om_t = rib.is_capsized() || rib.pos.y < -2.0 ? om_t + STAP : 0.0;
	if (om_t > OM_NA) {
		const double trim = rib.trim;
		leg(rib.pos.x, rib.pos.z, rib.get_compass_heading());
		rib.trim = trim;
		rechtgezet = true;
	}
	nieuw.plek = rib.pos;
	nieuw.basis = rib.basis;
	nieuw.draai = fposmod(vorig.draai + toeren / 60.0 * GD_TAU * STAP * 0.25, GD_TAU);      // een kwart van echt, anders is het een waas
	if (nieuw.draai < vorig.draai) vorig.draai -= GD_TAU;
}

Motorboot::Stand Motorboot::stand(double t) const {
	Stand s;
	s.plek = vorig.plek.lerp(nieuw.plek, t);
	const Vector3 x = vorig.basis.kolom(0).lerp(nieuw.basis.kolom(0), t), y = vorig.basis.kolom(1).lerp(nieuw.basis.kolom(1), t);
	s.basis = Basis(x, y, x.cross(y)).orthonormalized();
	s.draai = lerpf(vorig.draai, nieuw.draai, t);
	return s;
}

}  // namespace boten
