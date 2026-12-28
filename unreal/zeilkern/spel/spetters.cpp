// Spetters bij de boeg van de vlet en onder de romp van een motorboot, en de strepen die de wind laten zien. Uitleg staat in spetters.h.
#include "spetters.h"

#include <cmath>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double DREMPEL = 1.2;      // m/s waarmee een stuk romp het water in moet slaan
constexpr double RUIMTE = 40.0;      // m rond de camera met strepen
}  // namespace

Spetters::Spetters() : lijst(BOEG + ROMP + LEK) {
	for (int i = 0; i < STREPEN; i++) streep.push_back({los(-RUIMTE, RUIMTE), los(0.5, 7.5), los(-RUIMTE, RUIMTE), los(0.6, 2.2)});
}

/// Een los getal ertussen (xorshift): het hoeft alleen maar rommelig te lijken.
double Spetters::los(double van, double tot) {
	zaad ^= zaad << 13;
	zaad ^= zaad >> 17;
	zaad ^= zaad << 5;
	return van + (tot - van) * (zaad / 4294967296.0);
}

void Spetters::boeg(const Vector3& plek, const Vector2& voor, double vaart, double op, const Water& water, double dt) {
	const double klap = vorig_op - op;
	vorig_op = op;
	if (dt <= 0.0 || vaart <= 1.3 || !(klap > 0.05 || los(0.0, 1.0) < (vaart - 1.3) * 0.25 * dt * 60.0)) return;
	const int aantal = static_cast<int>(std::ceil(1.0 + std::fmin(klap, 2.0) * 30.0 + vaart));
	const double laag = water(plek.x + voor.x * 1.9, plek.z + voor.y * 1.9);
	for (int i = 0; i < aantal; i++) {
		Druppel& d = lijst[static_cast<size_t>(boeg_nr)];
		boeg_nr = (boeg_nr + 1) % BOEG;
		const double kant = los(0.0, 1.0) < 0.5 ? 1.0 : -1.0, naar_voren = los(1.6, 2.2), opzij = kant * los(0.6, 1.0), weg = kant * los(0.8, 2.2);
		d.plek = Vector3(plek.x + voor.x * naar_voren - voor.y * opzij, laag + 0.15, plek.z + voor.y * naar_voren + voor.x * opzij);
		d.snel = Vector3(voor.x * vaart * 0.5 - voor.y * weg, 1.2 + los(0.0, 1.8) * vaart / 2.5, voor.y * vaart * 0.5 + voor.x * weg);
		d.oud = 0.0;
		d.duur = los(0.8, 1.3);
		d.maat = 0.020 * los(0.6, 1.2);
		d.wind = false;
	}
}

void Spetters::romp(const RibPhysics& b, const EnvState& env, const Water& water, double dt) {
	EnvState& e = const_cast<EnvState&>(env);
	const Vector3 z = b.basis.kolom(2), x = b.basis.kolom(0);
	for (int64_t i = 0; i < b._pts.size(); i++) {
		const Vector3 arm = b.basis * b._pts[i], q = b.pos + arm;
		const double h = water(q.x, q.z);
		if (q.y > h + 0.10 || q.y < h - 0.35) continue;
		const Vector3 vel = b.vel + b.omega.cross(arm);
		Vector3 n = b.basis * b._nrm[i];
		if (b._nrm[i].y > 0.0) n = -n;      // naar buiten, het water in (de RIB bewaart ze naar binnen)
		const double klap = (vel - e.wave_orbital_vel(q.x, q.z, 0.0, env.sim_time)).dot(n);
		if (klap <= DREMPEL) continue;
		rest += std::fmin(6.0 * (klap - DREMPEL) * (klap - DREMPEL), 60.0) * dt * 2.0;
		const Vector3 opzij = z * (b._pts[i].z > 0.0 ? 1.0 : b._pts[i].z < 0.0 ? -1.0 : 0.0);
		for (; rest >= 1.0; rest -= 1.0) {
			Druppel& d = lijst[static_cast<size_t>(BOEG + romp_nr)];
			romp_nr = (romp_nr + 1) % ROMP;
			d.plek = Vector3(q.x, h + 0.04, q.z) + opzij * 0.45 + x * los(-0.2, 0.2);
			d.snel = vel * 0.55 + opzij * (klap * los(0.4, 1.1)) + Vector3(los(-0.5, 0.5), 0.6 + klap * los(0.2, 0.7), los(-0.5, 0.5));
			d.oud = 0.0;
			d.duur = los(0.5, 1.2);
			d.maat = los(0.03, 0.10);
			d.wind = true;
		}
	}
}

/// Het spuit uit de naad, onderaan het hardst, en valt in een boogje in het lage water.
void Spetters::lek(int nr, const Vector3& plek, const Vector2& weg, double val, double per_s, const Water& water, double dt) {
	double& r = lek_rest[nr];
	r += per_s * std::fmin(val, 1.5) * dt;
	for (; r >= 1.0; r -= 1.0) {
		Druppel& d = lijst[static_cast<size_t>(BOEG + ROMP + lek_nr)];
		lek_nr = (lek_nr + 1) % LEK;
		const double hoog = val * los(0.05, 0.95), snel = std::sqrt(2.0 * 9.81 * (val - hoog)) * los(0.35, 0.6), dwars = los(-0.25, 0.25);
		d.plek = Vector3(plek.x, std::fmax(plek.y, water(plek.x + weg.x * 0.3, plek.z + weg.y * 0.3)) + hoog, plek.z);
		d.snel = Vector3(weg.x * snel - weg.y * dwars, los(-0.2, 0.3), weg.y * snel + weg.x * dwars);
		d.oud = 0.0;
		d.duur = los(0.6, 1.0);
		d.maat = los(0.02, 0.05);
		d.wind = false;
	}
}

/// De straal zit onder water en komt een paar meter verder boven. Kort bij de schuif springt het water het hoogst op.
void Spetters::borrel(int nr, const Vector3& plek, const Vector2& weg, double hard, const Water& water, double dt) {
	double& r = borrel_rest[nr];
	r += 130.0 * hard * hard * dt;
	for (; r >= 1.0; r -= 1.0) {
		Druppel& d = lijst[static_cast<size_t>(BOEG + ROMP + lek_nr)];
		lek_nr = (lek_nr + 1) % LEK;
		const double ver = 0.2 + 3.2 * los(0.0, 1.0) * los(0.0, 1.0), opzij = los(-0.5, 0.5) * (1.0 + 0.25 * ver), op = hard * (1.0 - 0.18 * ver);
		const double x = plek.x + weg.x * ver - weg.y * opzij, z = plek.z + weg.y * ver + weg.x * opzij;
		d.plek = Vector3(x, water(x, z) + 0.02, z);
		d.snel = Vector3(weg.x * los(0.2, 1.0) - weg.y * los(-0.4, 0.4), op * los(0.7, 2.3), weg.y * los(0.2, 1.0) + weg.x * los(-0.4, 0.4));
		d.oud = 0.0;
		d.duur = los(0.3, 0.6);
		d.maat = los(0.02, 0.055);
		d.wind = false;
	}
}

void Spetters::gooi(const Vector3& plek, const Vector3& snel, double aantal) {
	for (gooi_rest += aantal; gooi_rest >= 1.0; gooi_rest -= 1.0) {
		Druppel& d = lijst[static_cast<size_t>(BOEG + romp_nr)];
		romp_nr = (romp_nr + 1) % ROMP;
		d.plek = plek + Vector3(los(-0.08, 0.08), los(-0.06, 0.06), los(-0.08, 0.08));
		d.snel = snel * los(0.75, 1.15) + Vector3(los(-0.4, 0.4), los(-0.4, 0.4), los(-0.4, 0.4));
		d.oud = 0.0;
		d.duur = los(0.7, 1.1);
		d.maat = los(0.03, 0.08);
		d.wind = false;
	}
}

void Spetters::verder(const Vector2& wind, const Vector3& oog, const Water& water, double dt) {
	for (Druppel& d : lijst) {
		if (d.oud >= 1.0) continue;
		d.oud = std::fmin(1.0, d.oud + dt / d.duur);
		if (d.wind) {
			d.snel.x += (wind.x - d.snel.x) * 0.8 * dt;
			d.snel.z += (wind.y - d.snel.z) * 0.8 * dt;
		}
		d.snel.y -= 9.81 * dt;
		d.plek += d.snel * dt;
		if (d.snel.y < 0.0 && d.plek.y < water(d.plek.x, d.plek.z) - 0.05) d.oud = 1.0;
	}
	// wie aan de ene kant uit het vak waait, komt er aan de andere kant weer in
	const auto terug = [](double w, double om) { return om + std::remainder(w - om, 2.0 * RUIMTE); };
	for (Streep& s : streep) {
		s.x = terug(s.x + wind.x * dt, oog.x);
		s.z = terug(s.z + wind.y * dt, oog.z);
	}
}

}  // namespace vletspel
