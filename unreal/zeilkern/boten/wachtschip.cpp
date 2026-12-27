// Uitleg staat in wachtschip.h.
#include "wachtschip.h"

namespace boten {

static constexpr double HENDEL = 0.55, WIEL = 0.9;      // per s
static constexpr double HUT_TIJD = 8.0;                 // s om de stuurhut te strijken of op te zetten

Wachtschip::Wachtschip(const Variant& maten) : lijn_maten(maten["lijnen"]) { boot.zet(maten); }

Vector3 Wachtschip::snelheid() const {
	WachtschipPhysics& b = const_cast<WachtschipPhysics&>(boot);
	return b.forward() * boot.u + b.starboard() * boot.v;
}

bool Wachtschip::op_zijn_plek(double ruim) const { return std::hypot(boot.pos.x - thuis.x, boot.pos.z - thuis.z) < ruim; }

void Wachtschip::zet_neer(double x, double z, double koers_) {
	boot.reset_state(x, z, GD_PI * 0.5 - koers_);
	boot.lever = boot.rudder_cmd = boot.rpm = boot.speed = 0.0;
	boot.lijn_kracht = Vector3();
	boot.running = false;
	if (trossen.lijnen.empty()) {
		thuis = Vector3(x, 0.0, z);
		thuis_yaw = boot.yaw;
		trossen.lees(lijn_maten, thuis, thuis_yaw);
	}
	trossen.zet_alle(op_zijn_plek(0.5));
}

void Wachtschip::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& obstakels, const Variant&) {
	const double gas_nu = boot.lever;
	if (bemand) {
		boot.lever = clampf(gas_nu + clampf(in.gas, -1.0, 1.0) * HENDEL * STAP, -1.0, 1.0);
		if (in.neutraal || (gas_nu != 0.0 && signf(gas_nu) != signf(boot.lever))) boot.lever = 0.0;      // hij klikt in het midden
		boot.rudder_cmd = clampf(boot.rudder_cmd + clampf(in.stuur, -1.0, 1.0) * WIEL * STAP, -1.0, 1.0);      // het stuurwiel blijft staan
		if (!boot.running) boot.start_engine();
	} else {
		boot.lever = boot.rudder_cmd = 0.0;
		boot.stop_engine();
	}
	hut = move_toward(hut, hut_doel, STAP / HUT_TIJD);
	boot.hut_f = hut;
	boot.obstacles = obstakels;
	boot.lijn_kracht = vast || trossen.aantal_vast() == 0 ? Vector3() : trossen.kracht(boot, trossen.alles_vast() && op_zijn_plek(3.0), STAP);
	// vast aan de kant mag de motor draaien, maar niet in de versnelling
	const double hendel = boot.lever;
	if (vast && absf(hendel) > WachtschipPhysics::NEUTRAL) boot.lever = 0.0;
	boot.step(env, plas, STAP);
	boot.lever = hendel;
	meters();
	// alle lijnen vast en ingehaald: hij ligt weer stil op zijn plek
	if (!vast && trossen.alles_vast() && op_zijn_plek(0.25) && absf(wrapf(boot.yaw - thuis_yaw, -GD_PI, GD_PI)) < 0.03 && boot.speed < 0.1) maak_vast(thuis, GD_PI * 0.5 - thuis_yaw);
}

void Wachtschip::houd_vast(const Vector3& p, double k) {
	boot.pos = Vector3(p.x, 0.0, p.z);
	boot.yaw = GD_PI * 0.5 - k;
	boot.u = boot.v = boot.r = boot.speed = 0.0;
}

/// Olie, koelwater en dynamo, zoals de meters in de stuurhut ze laten zien.
void Wachtschip::meters() {
	const double rpm = boot.rpm;
	if (!boot.running) {
		olie = move_toward(olie, 0.0, STAP * 2.0);
		temperatuur += (14.0 - temperatuur) * STAP / 900.0;
		ampere = lerpf(ampere, 0.0, STAP * 3.0);
		laadtijd = 0.0;
		return;
	}
	laadtijd += STAP;
	olie = clampf(1.7 + 2.6 * clampf((rpm - 450.0) / 1700.0, 0.0, 1.0) - 0.5 * clampf((temperatuur - 40.0) / 40.0, 0.0, 1.0), 0.0, 5.0);
	const double last = clampf(boot.engine_q / maxf(WachtschipPhysics::net_torque_nm(rpm), 1.0), 0.0, 1.0), doel = 78.0 + 8.0 * last * clampf((rpm - 1800.0) / 800.0, 0.0, 1.0);
	temperatuur += (doel - temperatuur) * STAP / (temperatuur < doel ? 60.0 : 120.0);
	ampere = lerpf(ampere, 3.0 + 22.0 * std::exp(-laadtijd / 40.0), STAP * 2.0);
}

void Wachtschip::waarden(Stand& s) const {
	s.w[W_ROER] = boot.rudder;
	s.w[W_HUT] = hut;
	s.w[W_SCHROEF] = boot.rpm / 60.0 / WachtschipPhysics::GEAR * static_cast<double>(boot.gear) * GD_TAU * WachtschipPhysics::PROP_HAND;
	s.w[W_HENDEL] = boot.lever;
	s.w[W_TOEREN] = boot.rpm;
	s.w[W_KOERS] = -boot.yaw;
}

std::string Wachtschip::wissel_alles(bool bij_kant) {
	if (vast || trossen.aantal_vast() > 0) {
		vast = false;
		trossen.zet_alle(false);
		return "Alle landvasten los, je vaart vrij";
	}
	if (boot.speed > 0.4) return "Eerst stilliggen, dan vastmaken";
	if (op_zijn_plek(6.0)) {
		int n = 0;
		for (int i = 0; i < static_cast<int>(trossen.lijnen.size()); i++) n += trossen.zet(i, true, boot) ? 1 : 0;
		if (n > 0) return trossen.alles_vast() ? "Alle landvasten vast. De bemanning haalt ze in" : std::to_string(n) + " landvasten vast";
	}
	if (!bij_kant) return "Te ver van de kant om vast te maken";
	maak_vast(plek(), koers());
	return "De Avontuur ligt vast";
}

std::string Wachtschip::wissel_lijn(int i) {
	if (i < 0 || i >= static_cast<int>(trossen.lijnen.size())) return "";
	Trossen::Lijn& l = trossen.lijnen[static_cast<size_t>(i)];
	std::string naam = l.naam;
	naam[0] = static_cast<char>(naam[0] - 'a' + 'A');
	if (l.vast) {
		trossen.zet(i, false, boot);
		vast = false;
		return naam + (trossen.aantal_vast() > 0 ? " los" : " los, je vaart vrij");
	}
	if (vast) return "Hij ligt hier al vast";      // aan een andere kant
	return trossen.zet(i, true, boot) ? naam + " vast" : naam + ": te ver weg, of nog te veel vaart";
}

std::string Wachtschip::wissel_hut() {
	hut_doel = hut_doel > 0.5 ? 0.0 : 1.0;
	return hut_doel > 0.5 ? "De stuurhut gaat omlaag" : "De stuurhut gaat omhoog";
}

}  // namespace boten
