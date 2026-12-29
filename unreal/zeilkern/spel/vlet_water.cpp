// Wind en water voor het beeld: de getallen voor het watermateriaal de golf achter de boten staat in golfburen.cpp.
#include "vlet_binnen.h"

#include <algorithm>

namespace vletspel {

namespace {

constexpr double VLAAG_S = 0.3;      // s tussen twee velden met vlagen; ertussen schuift een vlaag hooguit een paar meter op

/// EnvState::vnoise met een geheugen: de toevalsgetallen op de hoekpunten veranderen nooit, en vlagen gebruiken steeds dezelfde paar honderd.
class Ruis {
public:
	double op(double x, double y) {
		const double ix = std::floor(x), iy = std::floor(y), fx = x - ix, fy = y - iy;
		const double ux = fx * fx * (3.0 - 2.0 * fx), uy = fy * fy * (3.0 - 2.0 * fy);
		const double a = punt(ix, iy), b = punt(ix + 1.0, iy), c = punt(ix, iy + 1.0), d = punt(ix + 1.0, iy + 1.0);
		return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy;
	}

private:
	static constexpr int M = 128;                 // hoekpunten per richting; het fijnste patroon heeft er ruim 90 nodig
	struct Vak { double x = 0.5, y = 0.5, w = 0.0; };      // 0,5 is geen hoekpunt: dit vak is nog leeg
	std::vector<Vak> vakken = std::vector<Vak>(static_cast<size_t>(M * M));

	double punt(double x, double y) {
		Vak& v = vakken[static_cast<size_t>((static_cast<int64_t>(y) & (M - 1)) * M + (static_cast<int64_t>(x) & (M - 1)))];
		if (v.x != x || v.y != y) v = {x, y, EnvState::hash2(x, y)};
		return v.w;
	}
};

}  // namespace

void vlagenrij(EnvState& env, double x0, double stap, double z, double t, int n, float* uit) {
	static thread_local Ruis breed, vlek, half_, fijn;      // per patroon een eigen geheugen, anders duwen ze elkaar eruit
	constexpr double L = EnvState::GUST_L;
	const Vector2 w = env.wind_vec();
	const double adv = env.wind_speed * 0.85 * t, sterk = 1.25 * minf(1.0, env.wind_speed / 3.0);
	for (int i = 0; i < n; i++) {
		double qx = (x0 + i * stap - w.x * adv) / L + t * 0.004, qz = (z - w.y * adv) / L - t * 0.003;
		const double wx = breed.op(qx * 0.6 + 3.1, qz * 0.6 + 1.7) - 0.5, wz = breed.op(qx * 0.6 + 7.7, qz * 0.6 + 4.2) - 0.5;
		qx += wx * 1.4;
		qz += wz * 1.4;
		const double v = 0.55 * vlek.op(qx, qz) + 0.3 * half_.op(qx * 2.07 + 5.3, qz * 2.07 + 2.9) + 0.15 * fijn.op(qx * 4.3 + 9.1, qz * 4.3 + 6.4);
		uit[i] = static_cast<float>(1.0 + (v - 0.5) * sterk);
	}
}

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

/// Elk vak telt zijn buren mee (1, 2, 1 in beide richtingen). De vlagen en de luwte hebben hier en daar een rand van een paar meter, en die ziet
/// er op het water uit als een fout in het beeld in plaats van als wind.
void VletSpel::Binnen::verzacht_vlagen(float* uit, int per) const {
	constexpr int N = Golfplaatjes::VELD;
	const auto w = [&](int j, int i) { return vlaag_ruw[static_cast<size_t>(j * N + i)]; };
	for (int j = 0; j < N; j++) {
		const int op = j > 0 ? j - 1 : j, neer = j < N - 1 ? j + 1 : j;
		for (int i = 0; i < N; i++) {
			const int li = i > 0 ? i - 1 : i, re = i < N - 1 ? i + 1 : i;
			uit[static_cast<size_t>((j * N + i) * per)] = (w(op, li) + w(op, re) + w(neer, li) + w(neer, re) + 2.0f * (w(op, i) + w(neer, i) + w(j, li) + w(j, re)) + 4.0f * w(j, i)) / 16.0f;
		}
	}
}

/// De luwte per vak, voor het beeld. Een vak op het land krijgt die van het water ernaast: anders mengt het beeld de windstilte achter de
/// bomen met het open water, en ligt er langs de oever een hoekige gladde rand die de boot niet voelt.
void VletSpel::Binnen::vul_luwte() {
	constexpr int N = Golfplaatjes::VELD;
	std::vector<char> nat(static_cast<size_t>(N * N));
	vlaag_ruw.resize(nat.size());
	for (int j = 0; j < N; j++) {
		for (int i = 0; i < N; i++) {
			const double x = water.veld_x + i * Golfplaatjes::VAK, z = water.veld_z + j * Golfplaatjes::VAK;
			const size_t k = static_cast<size_t>(j * N + i);
			nat[k] = plas.land_sdf(x, z) < 0.0;
			water.veld[k * 4 + 3] = static_cast<float>(plas.amp_at(x, z, 1));
		}
	}
	for (int ronde = 0; ronde < 3; ronde++) {
		const std::vector<char> was = nat;
		for (int j = 1; j < N - 1; j++) {
			for (int i = 1; i < N - 1; i++) {
				const size_t k = static_cast<size_t>(j * N + i);
				if (was[k]) continue;
				float som = 0.0f;
				int buren = 0;
				for (int b = -1; b <= 1; b++) {
					for (int a = -1; a <= 1; a++) {
						const size_t q = static_cast<size_t>((j + b) * N + i + a);
						if (!was[q]) continue;
						som += water.veld[q * 4 + 3];
						buren++;
					}
				}
				if (buren == 0) continue;
				water.veld[k * 4 + 3] = som / static_cast<float>(buren);
				nat[k] = 1;
			}
		}
	}
	for (size_t k = 0; k < vlaag_ruw.size(); k++) vlaag_ruw[k] = water.veld[k * 4 + 3];
	verzacht_vlagen(water.veld.data() + 3, 4);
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
	vul_luwte();
	vlaag_oud.resize(vlaag_ruw.size());
	vlaag_nieuw.resize(vlaag_ruw.size());
	vlaag_rij = 0;
	reken_vlagen(N, beeld.tijd);
	verzacht_vlagen(vlaag_oud.data(), 1);
	vlaag_rij = 0;
	reken_vlagen(N, beeld.tijd + VLAAG_S);
	verzacht_vlagen(vlaag_nieuw.data(), 1);
	vlaag_rij = 0;
	vlaag_t0 = beeld.tijd;
	vlaag_t1 = vlaag_t0 + VLAAG_S;
	volg_vlagen();
}

/// De volgende rijen van het vlagenveld op tijd t: dezelfde vlaag die de boot voelt; de luwte staat ernaast (vul_luwte).
void VletSpel::Binnen::reken_vlagen(int rijen, double t) {
	constexpr int N = Golfplaatjes::VELD;
	for (int j = 0; j < rijen && vlaag_rij < N; j++, vlaag_rij++) {
		float* rij = vlaag_ruw.data() + static_cast<size_t>(vlaag_rij * N);
		if (env.gust_enabled) vlagenrij(env, water.veld_x, Golfplaatjes::VAK, water.veld_z + vlaag_rij * Golfplaatjes::VAK, t, N, rij);
		else std::fill(rij, rij + N, 1.0f);
	}
}

/// Het hele veld uitrekenen kost te veel voor elk beeld. Daarom ligt er een klaar voor straks, en loopt het beeld daar elk beeld een stukje
/// verder heen: anders verspringen alle vlagen op de plas een paar keer per seconde. Het veld daarna wordt intussen rij voor rij gemaakt.
void VletSpel::Binnen::volg_vlagen() {
	constexpr int N = Golfplaatjes::VELD;
	const double t = beeld.tijd;
	if (t < vlaag_t0 - 0.05 || t > vlaag_t1 + VLAAG_S) return vul_veld();      // de klok is verzet
	const double deel = (t - vlaag_t0) / (vlaag_t1 - vlaag_t0);
	reken_vlagen(static_cast<int>(std::ceil(minf(1.0, deel * 1.25) * N)) - vlaag_rij, vlaag_t1 + VLAAG_S);
	if (deel >= 1.0) {
		vlaag_oud.swap(vlaag_nieuw);
		verzacht_vlagen(vlaag_nieuw.data(), 1);
		vlaag_rij = 0;
		vlaag_t0 = vlaag_t1;
		vlaag_t1 += VLAAG_S;
	}
	const float f = static_cast<float>(clampf((t - vlaag_t0) / (vlaag_t1 - vlaag_t0), 0.0, 1.0));
	for (size_t k = 0; k < vlaag_oud.size(); k++) water.veld[k * 4 + 2] = vlaag_oud[k] + (vlaag_nieuw[k] - vlaag_oud[k]) * f;
	water.versie++;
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

const Golfplaatjes& VletSpel::golven(double x, double z) {
	Golfplaatjes& w = b->water;
	const EnvState& e = b->env;
	const double t = b->beeld.tijd;
	const auto fase = [](double f) { return static_cast<float>(std::remainder(f, GD_TAU)); };
	b->leg_veld(x, z);
	b->volg_vlagen();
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
