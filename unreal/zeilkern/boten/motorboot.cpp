// Een motorboot die je zelf vaart (scripts/gameplay/tender_mode.gd, baldur_mode.gd en thor_mode.gd): wat voor elke soort gelijk is.
#include "motorboot.h"

namespace boten {

static constexpr double OM_NA = 2.0;                 // s omgeslagen, dan ligt hij vanzelf weer rechtop
static constexpr double LOS_BIJ = 0.16;              // zoveel gas gooit de lijnen los
static constexpr double DUW_S = 1.6, DUW_X = 1.5;    // s dat je afzet, en m voor het midden

bool Insteek::in(double x, double z, double rand) const {
	const Vector2 d = Vector2(x, z) - nul;
	const double a = d.dot(langs), b = d.dot(uit);
	for (const Vak& v : vakken) if (a >= v.van.x - rand && a <= v.tot.x + rand && b >= v.van.y - rand && b <= v.tot.y + rand) return true;
	return false;
}

void Motorboot::leg(double x, double z, double koers_, double water) {
	zet_neer(x, z, koers_);
	til(water);
	maak_vast(plek(), koers_);
	om_t = klap_ms = duw_t = draai = 0.0;
	drijft = false;
	nieuw = Stand();
	nieuw.plek = plek();
	nieuw.basis = houding();
	waarden(nieuw);
	vorig = nieuw;
}

void Motorboot::stap(const MotorInvoer& in, bool bemand, double wal, EnvState& env, LakeData* plas, const Variant& obstakels) {
	const MotorInvoer niets;
	if (!bemand && !vast && !iemand && !drijft) maak_vast(plek(), koers());      // je stapte uit: de lijnen gaan vast
	if (bemand && vast && gas_gooit_los() && absf(gas()) > LOS_BIJ) {
		vast = false;
		duw_t = wal != 0.0 ? DUW_S : 0.0;
		duw_kant = -wal;
	}
	Variant trek = sleeplijn.duplicate();
	for (const Variant& v : lading) trek.append(v);
	if (duw_t > 0.0 && afzetten() > 0.0) trek.append(Variant::lijst({Vector3(DUW_X, 0.0, 0.0), houding().kolom(2) * (duw_kant * afzetten())}));
	duw_t = maxf(0.0, duw_t - STAP);
	const int64_t toen = botsingen();
	const double v = vaart();
	const Vector3 begin = plek();
	const bool hoog = plas && plas->op_route(begin.x);
	if (hoog && !vast) {      // in een sluis die werkt
		const Vector2 s = plas->stroom(Vector2(begin.x, begin.z), env.sim_time);
		if (s.length() > 0.0) trek.append(Variant::lijst({Vector3(0.3, 0.0, 0.0), Vector3(s.x, 0.0, s.y)}));
	}
	if (hoog) til(-plas->peil(begin.x, begin.z, env.sim_time));
	const bool deint = golf.hoog != 0.0 || golf.helling.length() > 0.0;
	const Vector2 van(begin.x, begin.z);
	if (deint) op_golf(golf, van, false);
	reken(bemand ? in : niets, bemand, env, vast ? nullptr : plas, vast ? Variant::lijst({}) : obstakels, trek);
	if (deint) op_golf(golf, van, true);
	if (botsingen() > toen) klap_ms = maxf(klap_ms, klap(v));
	if (vast) houd_vast(vast_plek, vast_koers);
	om_t = slaat_om() || plek().y < -2.0 ? om_t + STAP : 0.0;
	if (om_t > OM_NA) {
		const Vector3 p = plek();
		const bool lag = vast;
		leg(p.x, p.z, koers());
		vast = lag;
		rechtgezet = true;
	}
	if (hoog) til(plas->peil(plek().x, plek().z, env.sim_time + STAP));
	vorig = nieuw;
	nieuw.plek = plek();
	nieuw.basis = houding();
	waarden(nieuw);
	draai = fposmod(draai + nieuw.w[W_SCHROEF] * STAP, GD_TAU);      // waarden() geeft de snelheid van de schroef in rad per s
	nieuw.w[W_SCHROEF] = draai;
	if (absf(vorig.w[W_SCHROEF] - draai) > GD_PI) vorig.w[W_SCHROEF] += vorig.w[W_SCHROEF] > draai ? -GD_TAU : GD_TAU;
	nieuw.w[W_KOERS] = vorig.w[W_KOERS] + wrapf(nieuw.w[W_KOERS] - vorig.w[W_KOERS], -GD_PI, GD_PI);
}

Motorboot::Stand Motorboot::stand(double t) const {
	Stand s;
	s.plek = vorig.plek.lerp(nieuw.plek, t);
	const Vector3 x = vorig.basis.kolom(0).lerp(nieuw.basis.kolom(0), t), y = vorig.basis.kolom(1).lerp(nieuw.basis.kolom(1), t);
	s.basis = Basis(x, y, x.cross(y)).orthonormalized();
	for (int i = 0; i < WAARDEN; i++) s.w[i] = lerpf(vorig.w[i], nieuw.w[i], t);
	return s;
}

}  // namespace boten
