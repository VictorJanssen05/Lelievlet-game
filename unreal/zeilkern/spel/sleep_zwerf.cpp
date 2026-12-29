// Lichte boten aan de sleeplijn: de vletten van de computer, en de boten van de steiger die iemand meenam (slepen.h). Ze sturen achter de sleper aan,
// duwen zich van andere boten en steigers af, en blijven na het losgooien liggen waar ze uitdrijven.
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"
#include "vrij.h"
#include "../bron/boat_physics.h"

namespace vletspel {

namespace {
constexpr double LIGT_STIL = 0.25;                              // m/s: dan ligt hij stil
constexpr double VEER = 9000.0, DEMP = 2500.0, HOOGST = 9000.0;      // N per m, N per m/s, en N waarmee een stootwil terugduwt
constexpr double RUIM = 12.0;                              // m, zo ver kijkt hij naar wat er om hem heen ligt
}

void VletSpel::Binnen::Slepen::volg(int id, boten::LichteBoot& boot, double& roer, double dt) {
	double wil = 0.0;
	if (const int motor = achter_wie(id); motor >= 0) {
		const Vector3 p = haakpunt(motor, static_cast<size_t>(lijnen(motor).plek(id)), 1.0);
		const double naar = std::atan2(p.x - boot.plek().x, -(p.z - boot.plek().y));
		wil = clampf(wrapf(naar - boot.psi, -GD_PI, GD_PI) * 1.5 - boot.r * 1.2, -1.0, 1.0);
		if (id >= LIGGER || boot.snelheid().length() < 0.3) wil = 0.0;      // niemand aan boord, of nog geen water langs het roer
	}
	roer = move_toward(roer, wil, dt * 1.5);
	duw_opzij(id, boot);
}

void VletSpel::Binnen::Slepen::duw_opzij(int id, boten::LichteBoot& boot) const {
	const Tuig& t = id >= LIGGER ? b.ligplaatsen->tuig_van(id - LIGGER) : b.tuigen[0];
	const Vector2 p = boot.plek(), v = boot.snelheid(), langs = Vector2(std::cos(boot.yaw()), -std::sin(boot.yaw())), half = langs * (t.half_lang - t.half_breed);
	Variant om = b.vormen_rond(p, RUIM);
	b.vrij->hinder(p, om);
	b.ligplaatsen->hinder(p, om);
	const auto erbij = [&](const Vector2& a, const Vector2& c, double r, const Vector2& vaart) { om.append(Variant::boek({{"a", a}, {"b", c}, {"r", r}, {"v", vaart}})); };
	for (const Motorplek& m : b.motorboten) {
		if (m.weg || m.tot(p.x, p.y) > RUIM) continue;
		const Vorm q = m.vorm();
		erbij(q.a, q.b, q.r, Vector2(m.boot->snelheid().x, m.boot->snelheid().z));
	}
	if (p.distance_to(Vector2(b.vlet.pos.x, b.vlet.pos.z)) < RUIM) {
		const Vector3 f = b.vlet.get_boat_basis() * Vector3(b.half_lang - b.half_breed, 0.0, 0.0), w = b.vlet.get_world_velocity();
		const Vector2 q(b.vlet.pos.x, b.vlet.pos.z), h(f.x, f.z);
		erbij(q - h, q + h, b.half_breed, Vector2(w.x, w.z));
	}
	for (const Variant& o : om) {
		const Vector2 a = o["a"], c = o["b"];
		if (((a + c) * 0.5).distance_to(p) < 0.05) continue;      // dat is hij zelf
		const Variant bij = BoatPhysics::closest_points_segments(p - half, p + half, a, c);
		const Vector2 hier = bij[0], weg = hier - Vector2(bij[1]);
		const double ver = weg.length(), diep = getal(o["r"]) + t.half_breed - ver;
		if (diep <= 0.0 || ver < 1e-5) continue;
		const Vector2 n = weg / ver, ander = o.get("v", Vector2::ZERO);
		const double erin = -(v - ander).dot(n);
		boot.duw(n * clampf(VEER * diep + DEMP * erin, 0.0, HOOGST), (hier - p).dot(langs));
	}
}

void VletSpel::Binnen::Slepen::stap_zwervers() {
	for (auto it = zwervers.begin(); it != zwervers.end();) {
		const int nr = it->first;
		Zwerver& z = it->second;
		const int id = LIGGER + nr;
		if (!b.ligplaatsen->te_zien(nr)) {      // jij stapte erin, of hij is er even niet
			laat_los(id);
			b.ligplaatsen->lig_stil(nr);
			it = zwervers.erase(it);
			continue;
		}
		if (!b.samen->reken_ik(id)) {      // een ander nam hem over
			it = zwervers.erase(it);
			continue;
		}
		volg(id, z.boot, z.roer, STAP);
		boten::Bediening in;
		in.roer = z.roer;
		in.zwaard = 0.0;
		z.boot.stap(in, b.env, &b.plas, {}, STAP);
		z.vorig = z.nieuw;
		z.nieuw = {z.boot.plek(), z.boot.yaw(), z.boot.hoogte, z.boot.duik, z.boot.phi, 0.0, 0.0, z.roer, 0.0};
		b.ligplaatsen->drijf(nr, z.nieuw);
		if (achter_wie(id) < 0 && z.boot.snelheid().length() < LIGT_STIL) {
			b.ligplaatsen->lig_stil(nr);
			it = zwervers.erase(it);
		} else ++it;
	}
}

void VletSpel::Binnen::Slepen::toon(double t) {
	for (const auto& [nr, z] : zwervers) b.ligplaatsen->toon(nr, meng(z.vorig, z.nieuw, t), t);
}

void VletSpel::Binnen::Slepen::stap() {
	stap_zwervers();
	stap_hulp();
}

// ------------------------------------------------------------------ in Ligplaatsen
const Tuig& VletSpel::Binnen::Ligplaatsen::tuig_van(int nr) const { return tuig(nr); }

BootStand VletSpel::Binnen::Ligplaatsen::stand_nu(int nr) const {
	const Ligt& l = ligt[static_cast<size_t>(nr)];
	return {l.p, l.yaw, b.plas.water_y(b.env, l.p.x, l.p.y, b.env.sim_time) + l.diep};
}

/// Hij is los van de steiger en vaart mee, of drijft.
void VletSpel::Binnen::Ligplaatsen::drijf(int nr, const BootStand& s) {
	const size_t k = static_cast<size_t>(nr);
	los[k] = elders[k] = true;
	vaart[k] = (s.plek - ligt[k].p) / STAP;
	ligt[k] = {s.plek, s.yaw, ligt[k].diep, {}};
}

void VletSpel::Binnen::Ligplaatsen::toon(int nr, const BootStand& s, double t) {
	const size_t k = static_cast<size_t>(nr);
	const Stand3 st{draai_y(s.yaw) * draai_z(s.duik) * Basis(Vector3(1.0, 0.0, 0.0), s.helling), Vector3(s.plek.x, s.hoogte, s.plek.y)};
	beeld[k].sleeplijn.clear();
	beeld[k].boot = houding(st);
	b.slepen->teken_zelf(Slepen::LIGGER + nr, st, t, beeld[k].sleeplijn);
}

void VletSpel::Binnen::Ligplaatsen::lig_stil(int nr) {
	los[static_cast<size_t>(nr)] = false;
	vaart[static_cast<size_t>(nr)] = Vector2();
	oud = true;
}

}  // namespace vletspel
