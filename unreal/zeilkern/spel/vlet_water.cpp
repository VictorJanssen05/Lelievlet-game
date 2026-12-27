// Wind en water voor het beeld: de getallen voor het watermateriaal en de golf achter de boot.
#include "vlet_binnen.h"

namespace vletspel {

/// Legt het veld om deze plek: op de plas ligt het vast, op de vaarroute gaat het mee.
void VletSpel::Binnen::leg_veld(double x, double z) {
	const double half = Golfplaatjes::RAND, over = half - 300.0;
	const bool ver = plas.op_route(x) && x < route::RAND_X + 300.0;
	const double mx = water.veld_x + half, mz = water.veld_z + half, nx = ver ? x : 0.0, nz = ver ? z : 0.0;
	if (!water.veld.empty() && (ver ? absf(x - mx) < over * 0.6 && absf(z - mz) < over * 0.6 : mx == 0.0 && mz == 0.0)) return;
	water.veld_x = nx - half;
	water.veld_z = nz - half;
	vul_veld();
}

/// Hoogte en tijd van de golven per vak, en alle vlagen in een keer.
void VletSpel::Binnen::vul_veld() {
	constexpr int N = Golfplaatjes::VELD;
	water.veld.assign(static_cast<size_t>(N * N * 4), 0.0f);
	for (int j = 0; j < N; j++) {
		for (int i = 0; i < N; i++) {
			const Vector2 g = plas.golf_at(water.veld_x + i * Golfplaatjes::VAK, water.veld_z + j * Golfplaatjes::VAK);
			float* v = &water.veld[static_cast<size_t>((j * N + i) * 4)];
			v[0] = static_cast<float>(g.x);
			v[1] = static_cast<float>(g.y);
		}
	}
	vlaag_rij = 0;
	reken_vlagen(N);
}

/// De volgende rijen van het vlagenveld: dezelfde vlaag die de boot voelt, met de luwte van de wal. Bij de laatste rij is het plaatje nieuw.
void VletSpel::Binnen::reken_vlagen(int rijen) {
	constexpr int N = Golfplaatjes::VELD;
	for (int j = 0; j < rijen; j++) {
		for (int i = 0; i < N; i++) {
			const double x = water.veld_x + i * Golfplaatjes::VAK, z = water.veld_z + vlaag_rij * Golfplaatjes::VAK;
			water.veld[static_cast<size_t>((vlaag_rij * N + i) * 4 + 2)] = static_cast<float>(env.gust_at(x, z, beeld.tijd));
		}
		if (++vlaag_rij == N) {
			vlaag_rij = 0;
			water.versie++;
		}
	}
}

void VletSpel::Binnen::zet_wind(double ms) {
	env.wind_speed = ms;
	plas.koppel(env);
	water.tp_laag = env.spec_tp.x;
	water.tp_hoog = env.spec_tp.y;
	water.kop = GolfVeld::schuimgrens(env.wind_speed);
	water.rimpel = clampf(env.wind_speed / 7.0, 0.05, 1.0);
	water.tabel.assign(static_cast<size_t>(Golfplaatjes::TAB_B * Golfplaatjes::TAB_H * 4), 0.0f);
	for (size_t i = 0; i < water.tabel.size() && i < static_cast<size_t>(env.spec_tab.size()); i++) water.tabel[i] = env.spec_tab[static_cast<int64_t>(i)].v;
	vul_veld();
	// richting x, z, golfgetal en fase van de kleine rimpels (GolfVeld.rimpels)
	RandomNumberGenerator rng;
	rng.zet_seed(3);
	const double midden = std::atan2(std::cos(env.wind_base_from), -std::sin(env.wind_base_from));
	rimpel.clear();
	for (int i = 0; i < 24; i++) {
		double th = rng.randf();
		th += rng.randf();
		th += rng.randf();
		th = midden + (th - 1.5) * 1.1;
		rimpel.append(std::cos(th));
		rimpel.append(std::sin(th));
		rimpel.append(GD_TAU / (0.2 * std::pow(15.0, rng.randf())));
		rimpel.append(rng.randf() * GD_TAU);
	}
}

Hekgolf& VletSpel::hekgolf() {
	if (b->aan_stuur >= 0) {
		const Punt& p = b->motor_beeld[b->aan_stuur].boot.plek;
		Binnen::Motorplek& m = b->motorboten[b->aan_stuur];
		const Vector3 v = m.boot->snelheid();
		m.hek.volg(p.x, p.z, v.x, v.z, b->beeld.tijd);
		return m.hek;
	}
	const Vector3 v = b->vlet.get_world_velocity();
	b->hek.volg(b->beeld.boot.plek.x, b->beeld.boot.plek.z, v.x, v.z, b->beeld.tijd);
	return b->hek;
}

const Golfplaatjes& VletSpel::golven(double x, double z) {
	Golfplaatjes& w = b->water;
	const EnvState& e = b->env;
	const double t = b->beeld.tijd;
	const auto fase = [](double f) { return static_cast<float>(std::remainder(f, GD_TAU)); };
	b->leg_veld(x, z);
	b->reken_vlagen(8);      // na 16 beelden is het hele veld weer bij
	w.golven.assign(static_cast<size_t>(Golfplaatjes::GOLF_B * Golfplaatjes::GOLF_H * 4), 0.0f);
	float* g = w.golven.data();
	for (int64_t c = 0; c < mini(e._s_k.size(), Golfplaatjes::GOLF_B); c++) {
		float *r0 = g + c * 4, *r1 = r0 + Golfplaatjes::GOLF_B * 4;
		r0[0] = e._s_kx[c].v;
		r0[1] = e._s_kz[c].v;
		r0[2] = fase(e._s_kx[c] * x + e._s_kz[c] * z - e._s_w[c] * t + e._s_ph[c]);
		r0[3] = e._s_k[c].v;
		r1[0] = e._s_ux[c].v;
		r1[1] = e._s_uz[c].v;
	}
	// vlekken met meer en minder rimpels drijven met de wind mee; staat in de vrije plek naast de eerste golf
	Vector2 drijf = b->env.wind_vec() * (b->env.wind_speed * 0.6 * t);
	g[Golfplaatjes::GOLF_B * 4 + 2] = static_cast<float>(drijf.x);
	g[Golfplaatjes::GOLF_B * 4 + 3] = static_cast<float>(drijf.y);
	for (int64_t i = 0; i < 24; i++) {
		const double k = b->rimpel[i * 4 + 2];
		float* r = g + Golfplaatjes::GOLF_B * 8 + i * 4;
		r[0] = b->rimpel[i * 4].v;
		r[1] = b->rimpel[i * 4 + 1].v;
		r[2] = b->rimpel[i * 4 + 2].v;
		r[3] = fase(k * (b->rimpel[i * 4] * x + b->rimpel[i * 4 + 1] * z) - std::sqrt(9.81 * k) * t + b->rimpel[i * 4 + 3]);
	}
	return w;
}

}  // namespace vletspel
