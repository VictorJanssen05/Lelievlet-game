// Lichte boten aan de sleeplijn: de vletten van de computer, en de boten van de steiger die iemand meenam (slepen.h). Ze sturen achter de sleper aan,
// botsen met alles om zich heen (botser.h), en blijven na het losgooien liggen waar ze uitdrijven.
#include "botser.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"
#include "vrij.h"
#include "../bron/boat_physics.h"

namespace vletspel {

namespace {
constexpr double LIGT_STIL = 0.25;                              // m/s: dan ligt hij stil
}

void VletSpel::Binnen::Slepen::volg(int id, boten::LichteBoot& boot, double& roer, double dt) {
	double wil = 0.0;
	if (const int voor = achter_wie(id); voor >= 0) {
		const Vector3 p = haakpunt(voor, 1.0);
		const double naar = std::atan2(p.x - boot.plek().x, -(p.z - boot.plek().y));
		wil = clampf(wrapf(naar - boot.psi, -GD_PI, GD_PI) * 1.5 - boot.r * 1.2, -1.0, 1.0);
		if (id >= LIGGER || boot.snelheid().length() < 0.3) wil = 0.0;      // niemand aan boord, of nog geen water langs het roer
	}
	roer = move_toward(roer, wil, dt * 1.5);
}

void VletSpel::Binnen::Slepen::hinder(Botser& bij) {
	for (auto& [nr, z] : zwervers) {
		bij.lichte_boot(z.boot, z.vorig, z.nieuw, b.ligplaatsen->schouw(nr), [this, i = nr](const BootStand& s) { b.ligplaatsen->schuif(i, s); });
		bij.telt(z.geduwd);
	}
}

void VletSpel::Binnen::Slepen::stoot_ligger(int nr, const boten::Lichaam& q) {
	maak_los(LIGGER + nr);
	Zwerver& z = zwervers.at(nr);
	z.boot.stoot(q);
	z.nieuw.plek = z.boot.plek();
	z.nieuw.yaw = z.boot.yaw();
	b.ligplaatsen->schuif(nr, z.nieuw);
}

void VletSpel::Binnen::Slepen::stap_zwervers() {
	for (auto it = zwervers.begin(); it != zwervers.end();) {
		const int nr = it->first;
		Zwerver& z = it->second;
		const int id = LIGGER + nr;
		if (!b.ligplaatsen->te_zien(nr)) {      // hij is er niet meer; bij samen zeilen zegt de server waar zijn lijnen heen gaan
			if (!b.samen->aan()) laat_los(id), los_lijn(id);
			b.ligplaatsen->lig_stil(nr);
			it = zwervers.erase(it);
			continue;
		}
		if (!b.samen->reken_ik(id)) {      // een ander nam hem over
			it = zwervers.erase(it);
			continue;
		}
		z.geduwd += STAP;
		volg(id, z.boot, z.roer, STAP);
		boten::Bediening in;
		in.roer = z.roer;
		in.zwaard = 0.0;
		z.boot.stap(in, b.env, &b.plas, {}, STAP);
		z.vorig = z.nieuw;
		z.nieuw = {z.boot.plek(), z.boot.yaw(), z.boot.hoogte, z.boot.duik, z.boot.phi, 0.0, 0.0, z.roer, 0.0};
		b.ligplaatsen->drijf(nr, z.nieuw);
		if (achter_wie(id) < 0 && !b.langszij->vast(id) && z.boot.snelheid().length() < LIGT_STIL && z.geduwd > DUW_NA) {
			b.ligplaatsen->lig_stil(nr);
			it = zwervers.erase(it);
		} else ++it;
	}
}

void VletSpel::Binnen::Slepen::toon(double t) {
	for (const auto& [nr, z] : zwervers) b.ligplaatsen->toon(nr, meng(z.vorig, z.nieuw, t), t);
}

void VletSpel::Binnen::Slepen::stap() {
	geef_straks();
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
	ligt[k] = {s.plek, s.yaw, ligt[k].diep, {}, 0};
}

/// Hij is ergens tegenaan gekomen.
void VletSpel::Binnen::Ligplaatsen::schuif(int nr, const BootStand& s) {
	ligt[static_cast<size_t>(nr)].p = s.plek;
	ligt[static_cast<size_t>(nr)].yaw = s.yaw;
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
