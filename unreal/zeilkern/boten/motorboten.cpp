// De soorten motorboten: hoe hendel en stuur naar de natuurkunde gaan, en hoe hij vastligt.
#include "motorboten.h"
#include "wachtschip.h"

namespace boten {

static constexpr double WAAS = 0.25;      // de schroef draait een kwart van echt, anders is het een waas

/// Een gashendel die blijft staan en in neutraal klikt.
static void zet_hendel(double& hendel, const MotorInvoer& in, double per_s) {
	const double oud = hendel;
	hendel = clampf(hendel + clampf(in.gas, -1.0, 1.0) * per_s * Motorboot::STAP, -1.0, 1.0);
	if (in.neutraal || (oud != 0.0 && signf(oud) != signf(hendel))) hendel = 0.0;
}

/// Een stuurwiel dat vanzelf terugloopt naar het midden.
static void zet_wiel(double& wiel, double wens, double heen, double terug) {
	wens = clampf(wens, -1.0, 1.0);
	wiel = move_toward(wiel, wens, (absf(wens) < absf(wiel) || wens * wiel < 0.0 ? terug : heen) * Motorboot::STAP);
}

/// Rib en open boten: op hun plek houden, op en neer deinen mag.
static void aan_de_lijn(RibPhysics& b, const Vector3& p, double nu, double koers) {
	b.pos = Vector3(p.x, b.pos.y, p.z);
	b.basis = Basis(Vector3(0.0, 1.0, 0.0), wrapf(nu - koers, -GD_PI, GD_PI)) * b.basis;
	b.vel = Vector3(0.0, b.vel.y, 0.0);
	b.omega.y = 0.0;
	b.speed = 0.0;
}

static double kompas(const Basis& b) { return std::atan2(b.kolom(0).x, -b.kolom(0).z); }

// ---------------------------------------------------------------- de RIB
double RibBoot::koers() const { return kompas(rib.basis); }

void RibBoot::zet_neer(double x, double z, double koers_) {
	const double trim = rib.trim > 0.0 ? rib.trim : 0.4;
	rib.reset_state(x, z, koers_, 0.0);
	rib.trim = trim;
	hendel = stuur = rpm = 0.0;
	rib.water_override = [this](double px, double pz) { return insteek.in(px, pz, 0.4); };
}

/// Tweetakt: de toeren schieten op, zeker als de schroef uit het water komt.
void RibBoot::toerental() {
	const double g = absf(hendel);
	double doel = 900.0 + 4800.0 * g * (rib.thrust > 0.0 || hendel == 0.0 ? 1.0 : 1.15);
	if (rib.airborne || (rib.thrust == 0.0 && g > 0.1)) doel = 900.0 + 5600.0 * g;
	doel = minf(doel + 1700.0 * rib.vent * g, 6600.0);
	rpm = lerpf(rpm, doel, minf(1.0, STAP * (doel > rpm ? 9.0 : 4.0)));
}

void RibBoot::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& obstakels, const Variant&) {
	const double g = clampf(in.gas, -1.0, 1.0), s = clampf(in.stuur, -1.0, 1.0);
	hendel = move_toward(hendel, g, STAP * (absf(g) > absf(hendel) ? 1.6 : 2.5));
	stuur = move_toward(stuur, s, STAP * (s != 0.0 ? 3.5 : 4.5));
	rib.throttle = vast ? 0.0 : hendel;
	rib.steer = stuur;
	rib.trim = in.trim_naar >= 0.0 ? in.trim_naar : clampf(rib.trim + in.trim * 0.5 * STAP, 0.0, 1.0);
	rib.turbo = in.turbo;
	rib.obstacles = obstakels;
	rib.step(env, plas, STAP);
	stuit(obstakels);
	if (bemand) toerental();
	else rpm = 0.0;
}

/// De tubes veren in RibPhysics zo zacht dat hij op volle vaart over een smalle steiger heen schoot. Dieper dan INDRUK gaan ze niet:
/// dan staat hij in die richting meteen stil, en duwen ze hem gewoon weer terug.
void RibBoot::stuit(const Variant& obstakels) {
	constexpr double INDRUK = 0.3, HALF = 0.75;      // m; HALF: zo ver loopt de hartlijn van de romp in RibPhysics naar voren en naar achteren
	for (const Variant& ob : obstakels) {
		const Vector2 midden(rib.pos.x, rib.pos.z), langs(rib.basis.kolom(0).x * HALF, rib.basis.kolom(0).z * HALF);
		const Variant p = BoatPhysics::closest_points_segments(midden - langs, midden + langs, ob["a"], ob["b"]);
		const Vector2 raak(p[0]), af = raak - Vector2(p[1]);
		const double ver = af.length(), te_diep = getal(ob["r"]) + RibPhysics::BEAM * 0.5 - INDRUK - ver;
		if (te_diep <= -INDRUK || ver < 1e-5) continue;
		const Vector2 n = af / ver, ander(ob.get("v", Vector2::ZERO));
		const double erin = (rib.vel.x - ander.x) * n.x + (rib.vel.z - ander.y) * n.y;
		if (te_diep <= 0.0 && ver + erin * STAP > 0.1) continue;      // met de turbo kan hij in een stap over het midden heen zijn
		rib.pos += Vector3(n.x, 0.0, n.y) * maxf(0.0, te_diep);
		if (erin < 0.0) rib.vel -= Vector3(n.x, 0.0, n.y) * erin;
	}
}

void RibBoot::houd_vast(const Vector3& p, double k) { aan_de_lijn(rib, p, koers(), k); }

void RibBoot::waarden(Stand& s) const {
	s.w[W_ROER] = const_cast<RibPhysics&>(rib).uitslag();
	s.w[W_TRIM] = rib.trim;
	s.w[W_SCHROEF] = rpm / 60.0 * GD_TAU * WAAS;
	s.w[W_HENDEL] = hendel;
	s.w[W_TOEREN] = rpm;
	s.w[W_KOERS] = koers() - GD_PI * 0.5;
	s.w[W_HANG] = rib.hang;
}

// ---------------------------------------------------------------- Baldur, Whaly en Animal
double OpenBoot::koers() const { return kompas(boot.basis); }

void OpenBoot::zet_neer(double x, double z, double koers_) {
	boot.reset_state(x, z, koers_, 0.0);
	boot.running = false;
	boot.water_override = [this](double px, double pz) { return insteek.in(px, pz, 0.4); };
}

void OpenBoot::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& obstakels, const Variant& trek) {
	if (bemand) {
		zet_hendel(boot.lever, in, 0.8);
		zet_wiel(boot.rudder_cmd, in.stuur, 1.8, 2.4);
		boot.start_engine();      // hij start bij het instappen
	} else {
		boot.lever = boot.rudder_cmd = 0.0;
		boot.stop_engine();
	}
	boot.trek = trek;
	boot.sleept = sleept;
	boot.obstacles = obstakels;
	boot.step(env, plas, STAP);
}

void OpenBoot::houd_vast(const Vector3& p, double k) {
	aan_de_lijn(boot, p, koers(), k);
	boot.u = 0.0;
}

void OpenBoot::waarden(Stand& s) const {
	s.w[W_ROER] = boot.rudder;
	s.w[W_SCHROEF] = toeren() / 60.0 * GD_TAU * WAAS;
	s.w[W_HENDEL] = boot.lever;
	s.w[W_TOEREN] = toeren();
	s.w[W_KOERS] = koers() - GD_PI * 0.5;
	s.w[W_HANG] = boot.hang;
}

// ---------------------------------------------------------------- Thor
Basis Sleepboot::houding() const {
	return Basis(Vector3(0.0, 1.0, 0.0), boot.yaw) * Basis(Vector3(0.0, 0.0, 1.0), boot.pitch) * Basis(Vector3(1.0, 0.0, 0.0), -boot.roll);
}

Vector3 Sleepboot::snelheid() const {
	ThorPhysics& b = const_cast<ThorPhysics&>(boot);
	return b.forward() * boot.u + b.starboard() * boot.v;
}

void Sleepboot::zet_neer(double x, double z, double koers_) {
	boot.reset_state(x, z, GD_PI * 0.5 - koers_);
	boot.lever = boot.rudder_cmd = boot.rpm = boot.speed = 0.0;
	boot.running = false;
}

void Sleepboot::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& obstakels, const Variant& trek) {
	if (bemand) {
		zet_hendel(boot.lever, in, 0.6);
		zet_wiel(boot.rudder_cmd, in.stuur, 0.75, 1.5);
		if (!boot.running) boot.start_engine();
	} else {
		boot.lever = boot.rudder_cmd = 0.0;
		boot.stop_engine();
	}
	boot.trek = trek;
	boot.obstacles = obstakels;
	boot.step(env, plas, STAP);
}

void Sleepboot::houd_vast(const Vector3& p, double k) {
	boot.pos = Vector3(p.x, 0.0, p.z);
	boot.yaw = GD_PI * 0.5 - k;
	boot.u = boot.v = boot.r = boot.speed = 0.0;
}

void Sleepboot::waarden(Stand& s) const {
	s.w[W_ROER] = boot.rudder;
	s.w[W_SCHROEF] = boot.prop_n * GD_TAU * ThorPhysics::PROP_HAND;
	s.w[W_HENDEL] = boot.lever;
	s.w[W_TOEREN] = boot.rpm;
	s.w[W_KOERS] = -boot.yaw;
}

std::unique_ptr<Motorboot> maak_motorboot(const std::string& soort, const Insteek& water, const Variant& motorboten) {
	if (soort == "rib") return std::make_unique<RibBoot>(water);
	if (!motorboten.has(soort.c_str())) return nullptr;
	if (soort == "thor") return std::make_unique<Sleepboot>(motorboten[soort.c_str()]);
	if (soort == "avontuur") return std::make_unique<Wachtschip>(motorboten[soort.c_str()]);
	return std::make_unique<OpenBoot>(water, motorboten[soort.c_str()]);
}

}  // namespace boten
