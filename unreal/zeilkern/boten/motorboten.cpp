// De soorten motorboten: hoe hendel en stuur naar de natuurkunde gaan, en hoe hij vastligt.
#include "motorboten.h"
#include "roeiboot.h"
#include "wachtschip.h"
#include "zeeschouw.h"

namespace boten {

static constexpr double WAAS = 0.25;      // de schroef draait een kwart van echt, anders is het een waas

/// Een gashendel die blijft staan en in neutraal klikt. terug: hoe snel het gas eraf gaat (0 = even snel).
static void zet_hendel(double& hendel, const MotorInvoer& in, double per_s, double terug = 0.0) {
	if (terug > 0.0 && hendel * in.gas < 0.0) per_s = terug;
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

/// De oever duwt in RibPhysics zacht terug, en voorbij het midden van een smal eiland zelfs vooruit: met een vaart schoof je eroverheen,
/// of je vloog als een bal terug. Hier houdt het op. was: de vaart voor deze stap.
static void houd_van_de_wal(RibPhysics& b, const LakeData* plas, const Vector3& was) {
	constexpr double RAND = 0.2, STUK = 0.6;      // m tussen het midden van de boot en het land, en zo ver hooguit terug per stap
	constexpr double DUW = 1.2, WEG = 1.0;        // m, vanaf hier duwt RibPhysics; harder dan dit (m/s) duwt de oever je niet weg
	if (!plas || (b.water_override && b.water_override(b.pos.x, b.pos.z))) return;
	const double sdf = plas->land_sdf(b.pos.x, b.pos.z);
	if (sdf <= -DUW) return;
	const Vector2 g = plas->land_grad(b.pos.x, b.pos.z);
	const double lang = g.length();
	if (lang < 1e-6) return;
	const Vector3 land(g.x / lang, 0.0, g.y / lang);
	const double erin = b.vel.dot(land), eerst = maxf(WEG, -was.dot(land));
	if (erin < -eerst) b.vel -= land * (erin + eerst);
	if (sdf <= -RAND) return;
	b.pos -= land * minf(sdf + RAND, STUK);
	if (erin > 0.0) b.vel -= land * erin;
}

/// Een stoot voor de RIB en de open boten.
static void geef(RibPhysics& b, const Lichaam& l) {
	b.pos += Vector3(l.d_plek.x, 0.0, l.d_plek.y);
	b.basis = Basis(Vector3(0.0, 1.0, 0.0), -l.d_koers) * b.basis;
	b.vel += Vector3(l.d_vaart.x, 0.0, l.d_vaart.y);
	b.omega.y -= l.d_draait;
}

/// De wind tegen romp, motor en stuurman van een lichte boot: zijn berekening kent alleen de lucht van zijn eigen vaart.
static void waai(RibPhysics& b, const Zijvlak& z, EnvState& env, bool bemand) {
	if (!z.er()) return;
	const Vector3 voor = Vector3(b.basis.kolom(0).x, 0.0, b.basis.kolom(0).z).normalized(), zij(-voor.z, 0.0, voor.x);
	const Vector2 w = Zijvlak::waait(env, b.pos, voor, zij);
	const double u = b.vel.dot(voor), v = b.vel.dot(zij), r = -b.omega.y;
	const Zijvlak::Kracht k = z.wind(w.x, w.y, u, v, r, 0.0), eigen = z.wind(0.0, 0.0, u, v, r, 0.0);
	b.vel += (voor * (k.x - eigen.x) + zij * (k.y - eigen.y)) / b.massa() * Motorboot::STAP;
	const double hand = bemand ? clampf((absf(u) - 1.0) / 2.0, 0.0, 1.0) : 0.0;      // met vaart houdt de stuurman hem met een klein tikje op koers; stil of leeg draait de wind hem weg
	b.omega.y -= (k.n - eigen.n) * (1.0 - hand) / b.inertia_body.y * Motorboot::STAP;
}

static double kompas(const Basis& b) { return std::atan2(b.kolom(0).x, -b.kolom(0).z); }

// ---------------------------------------------------------------- de RIB
RibBoot::RibBoot(const Insteek& water, const Variant& maten) : insteek(water) {
	if (maten.has("zijvlak")) zijvlak.lees(maten["zijvlak"]);
	constexpr double ACHTER = -0.56, VOOR = 0.91, INDUK = 0.05;      // m, de romp van het model langs de boot, en zo ver geven de tubes mee
	rand = {{Vector2(ACHTER, 0.0), Vector2(VOOR, 0.0)}, RibPhysics::BEAM * 0.5 - INDUK};
}

double RibBoot::koers() const { return kompas(rib.basis); }
Massa RibBoot::massa() const { return {RibPhysics::MASS, RibPhysics::MASS, rib.inertia_body.y}; }
void RibBoot::geef_stoot(const Lichaam& l) { geef(rib, l); }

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

void kantel_mee(RibPhysics& boot, const Motorboot::Golfvlak& g, const Vector2& begin, bool op) {
	const double kant = op ? 1.0 : -1.0;
	boot.pos.y += kant * (g.hoog + g.helling.dot(Vector2(boot.pos.x, boot.pos.z) - begin));
	const double schuin = g.helling.length();
	if (schuin < 1e-6) return;
	const Basis draai(Vector3(-g.helling.y, 0.0, g.helling.x) / schuin, kant * std::atan(schuin));
	boot.basis = (draai * boot.basis).orthonormalized();
	boot.vel = draai * boot.vel;      // wie tegen een golf op vaart, duikt erin
}

void RibBoot::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) {
	const double g = clampf(in.gas, -1.0, 1.0), s = clampf(in.stuur, -1.0, 1.0);
	hendel = move_toward(hendel, g, STAP * (absf(g) > absf(hendel) ? 1.6 : 2.5));
	stuur = move_toward(stuur, s, STAP * (s != 0.0 ? 3.5 : 4.5));
	rib.throttle = vast ? 0.0 : hendel;
	rib.steer = stuur;
	rib.trim = in.trim_naar >= 0.0 ? in.trim_naar : clampf(rib.trim + in.trim * 0.5 * STAP, 0.0, 1.0);
	rib.turbo = in.turbo;
	const Vector3 was = rib.vel;
	for (const Variant& l : trek) {      // RibPhysics kent geen lijnen: dezelfde kracht als een stoot vooraf
		const Vector3 f = l[1];
		rib.vel += f / rib.massa() * STAP;
		rib.omega += rib._inv_inertia_world() * (rib.basis * Vector3(l[0])).cross(f) * STAP;
	}
	if (!vast) waai(rib, zijvlak, env, bemand);
	rib.step(env, plas, STAP);
	houd_van_de_wal(rib, plas, was);
	if (bemand) toerental();
	else rpm = 0.0;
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
OpenBoot::OpenBoot(const Insteek& water, const Variant& maten) : insteek(water) {
	boot.zet(maten);
	if (maten.has("zijvlak")) zijvlak.lees(maten["zijvlak"]);
	boot.dwars_vrij = 1.0;
	boot.reset_state(0.0, 0.0, GD_PI * 0.5, 0.0);      // boeg naar het oosten: dan is de kaart zijn eigen assenstelsel
	const Variant romp = boot.capsule();
	rand = {{romp["a"], romp["b"]}, getal(romp["r"])};
}

double OpenBoot::koers() const { return kompas(boot.basis); }
Massa OpenBoot::massa() const { return {boot.massa_kg, boot.massa_kg, boot.inertia_body.y}; }
void OpenBoot::geef_stoot(const Lichaam& l) { geef(boot, l); }

void OpenBoot::zet_neer(double x, double z, double koers_) {
	boot.reset_state(x, z, koers_, 0.0);
	boot.running = false;
	boot.water_override = [this](double px, double pz) { return insteek.in(px, pz, 0.4); };
}

void OpenBoot::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) {
	if (bemand) {
		zet_hendel(boot.lever, in, 0.8, 2.5);
		zet_wiel(boot.rudder_cmd, in.stuur, 1.8, 2.4);
		boot.start_engine();      // hij start bij het instappen
	} else {
		boot.lever = boot.rudder_cmd = 0.0;
		boot.stop_engine();
	}
	boot.trek = trek;
	boot.sleept = sleept;
	const Vector3 was = boot.vel;
	if (!vast) waai(boot, zijvlak, env, bemand);
	boot.step(env, plas, STAP);
	houd_van_de_wal(boot, plas, was);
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
Sleepboot::Sleepboot(const Variant& maten) {
	boot.zet(maten);
	zijvlak.lees(maten["zijvlak"]);
	boot.eigen_zij = true;
	std::vector<Vector2> p;
	for (const Variant& v : boot._omtrek) p.push_back(v);
	rand = bolle_rand(p);
}

Massa Sleepboot::massa() const { return {ThorPhysics::MASS * 1.06, ThorPhysics::MASS + boot._dwars_m, ThorPhysics::MASS * std::pow(0.25 * ThorPhysics::LOA, 2.0) + boot._dwars_i}; }

void Sleepboot::geef_stoot(const Lichaam& l) {
	const Vector3 v = snelheid() + Vector3(l.d_vaart.x, 0.0, l.d_vaart.y);
	boot.pos += Vector3(l.d_plek.x, 0.0, l.d_plek.y);
	boot.yaw -= l.d_koers;
	boot.r += l.d_draait;
	neem_vaart(v);
}

Basis Sleepboot::houding() const {
	return Basis(Vector3(0.0, 1.0, 0.0), boot.yaw) * Basis(Vector3(0.0, 0.0, 1.0), boot.pitch) * Basis(Vector3(1.0, 0.0, 0.0), -boot.roll);
}

Vector3 Sleepboot::snelheid() const {
	ThorPhysics& b = const_cast<ThorPhysics&>(boot);
	return b.forward() * boot.u + b.starboard() * boot.v;
}

void Sleepboot::neem_vaart(const Vector3& w) {
	boot.u = w.dot(boot.forward());
	boot.v = w.dot(boot.starboard());
}

void Sleepboot::zet_neer(double x, double z, double koers_) {
	boot.reset_state(x, z, GD_PI * 0.5 - koers_);
	boot.lever = boot.rudder_cmd = boot.rpm = boot.speed = 0.0;
	boot.running = false;
}

void Sleepboot::reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) {
	if (bemand) {
		zet_hendel(boot.lever, in, 0.6);
		zet_wiel(boot.rudder_cmd, in.stuur, 0.75, 1.5);
		if (!boot.running) boot.start_engine();
	} else {
		boot.lever = boot.rudder_cmd = 0.0;
		boot.stop_engine();
	}
	boot.trek = trek;
	const Zijvlak::Kracht k = zijvlak.water(boot.u, boot.v, boot.r, {});
	const Vector2 w = Zijvlak::waait(env, boot.pos, boot.forward(), boot.starboard());
	const Zijvlak::Kracht l = zijvlak.wind(w.x, w.y, boot.u, boot.v, boot.r, 0.0);
	boot.zij_water = Vector3(k.x, k.y, k.n);
	boot.zij_wind = Vector3(l.x, l.y, l.n);
	boot.step(env, plas, STAP);
}

void Sleepboot::op_golf(const Golfvlak& g, const Vector2& begin, bool op) {
	const Vector3 v = boot.forward(), s = boot.starboard();
	const double kant = op ? 1.0 : -1.0;
	boot.heave += kant * (g.hoog + g.helling.dot(Vector2(boot.pos.x, boot.pos.z) - begin));
	boot.pitch += kant * std::atan(g.helling.dot(Vector2(v.x, v.z)));
	boot.roll += kant * std::atan(g.helling.dot(Vector2(s.x, s.z)));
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
	if (soort == "rib") return std::make_unique<RibBoot>(water, motorboten["rib"]);
	if (!motorboten.has(soort.c_str())) return nullptr;
	if (soort == "thor") return std::make_unique<Sleepboot>(motorboten[soort.c_str()]);
	if (soort == "aphrodite") return std::make_unique<Zeeschouw>(motorboten[soort.c_str()]);
	if (soort == "avontuur") {
		auto schip = std::make_unique<Wachtschip>(motorboten[soort.c_str()]);
		schip->stroef = 0.0;      // glad staal
		return schip;
	}
	if (motorboten[soort.c_str()].has("dol")) return std::make_unique<Roeiboot>(water, motorboten[soort.c_str()]);
	return std::make_unique<OpenBoot>(water, motorboten[soort.c_str()]);
}

}  // namespace boten
