// Gemaakt uit scripts/core/env_state.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "env_state.h"

namespace zeil {

const Variant EnvState::WAVE_SHAPE = Variant::lijst({Variant::lijst({0.0, 3.6, 1.0, 0.0}), Variant::lijst({0.62, 2.7, 0.62, 1.7}), Variant::lijst({-0.71, 2.3, 0.58, 4.1}), Variant::lijst({0.27, 1.55, 0.42, 2.6}), Variant::lijst({-0.38, 1.25, 0.33, 5.3}), Variant::lijst({1.05, 1.9, 0.3, 0.9}), Variant::lijst({-1.12, 3.1, 0.36, 3.4}), Variant::lijst({0.14, 5.2, 0.45, 6.0})});

EnvState::EnvState() {
	rebuild_waves();
}

void EnvState::reset_rng(int64_t seed_val) {
	_rng_seed = seed_val;
}

double EnvState::rnd() {
	_rng_seed = (_rng_seed * 16807) % 2147483647;
	return getal(_rng_seed) / 2147483647.0;
}

double EnvState::smooth_step(double a, double b, double x) {
	double t = clampf((x - a) / (b - a), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

// Direction the air moves TOWARDS in world XZ (unit vector).
Vector2 EnvState::wind_vec() {
	return Vector2(-std::sin(wind_from), std::cos(wind_from));
}

double EnvState::hash2(double x, double y) {
	double h = std::sin(x * 127.1 + y * 311.7) * 43758.5453;
	return h - std::floor(h);
}

double EnvState::vnoise(double x, double y) {
	double ix = std::floor(x);
	double iy = std::floor(y);
	double fx = x - ix;
	double fy = y - iy;
	double ux = fx * fx * (3.0 - 2.0 * fx);
	double uy = fy * fy * (3.0 - 2.0 * fy);
	double a = hash2(ix, iy);
	double b = hash2(ix + 1.0, iy);
	double c = hash2(ix, iy + 1.0);
	double d = hash2(ix + 1.0, iy + 1.0);
	return a + (b - a) * ux + (c - a) * uy + (a - b - c + d) * ux * uy;
}

double EnvState::fbm2(double x, double z) {
	return 0.6 * vnoise(x, z) + 0.3 * vnoise(x * 2.1 + 7.0, z * 2.1 + 3.0) + 0.1 * vnoise(x * 4.3, z * 4.3);
}

double EnvState::gust_raw(double x, double z, double t) {
	Vector2 w = wind_vec();
	double adv = wind_speed * 0.85 * t;
	double qx = (x - w.x * adv) / GUST_L + t * 0.004;
	double qz = (z - w.y * adv) / GUST_L - t * 0.003;
	double wx = vnoise(qx * 0.6 + 3.1, qz * 0.6 + 1.7) - 0.5;
	double wz = vnoise(qx * 0.6 + 7.7, qz * 0.6 + 4.2) - 0.5;
	qx += wx * 1.4;
	qz += wz * 1.4;
	double v = 0.55 * vnoise(qx, qz) + 0.3 * vnoise(qx * 2.07 + 5.3, qz * 2.07 + 2.9) + 0.15 * vnoise(qx * 4.3 + 9.1, qz * 4.3 + 6.4);
	return 1.0 + (v - 0.5) * 1.25 * minf(1.0, wind_speed / 3.0);
}

double EnvState::gust_at(double x, double z, double t) {
	if (!gust_enabled) {
		return 1.0;
	}
	double g = gust_raw(x, z, t);
	if (static_cast<bool>(shelter_cb)) {
		g *= shelter_cb(x, z);
	}
	return clampf(g, 0.3, 1.8);
}

double EnvState::wind_dir_offset(double x, double z, double t) {
	if (!gust_enabled) {
		return 0.0;
	}
	Vector2 w = wind_vec();
	double adv = wind_speed * 0.6 * t;
	return (vnoise((x - w.x * adv) / 420.0 + 11.3, (z - w.y * adv) / 420.0 + 5.1) - 0.5) * 0.42;
}

Vector2 EnvState::wind_vec_at(double x, double z, double t) {
	double a = wind_from + wind_dir_offset(x, z, t);
	return Vector2(-std::sin(a), std::cos(a));
}

double EnvState::fetch_at(double x, double z) {
	if (static_cast<bool>(fetch_cb)) {
		return fetch_cb(x, z);
	}
	return 240.0;
}

void EnvState::rebuild_waves() {
	spec_on = false;
	if (static_cast<bool>(golf_map_cb)) {
		_bouw_spectrum(golf_map_cb(wind_speed, wind_base_from));
		return;
	}
	Vector2 wv = wind_vec();
	double base = std::atan2(wv.y, wv.x);
	double a0 = minf(0.09, 0.0029 * std::pow(maxf(wind_speed, 0.0), 1.5));
	waves.clear();
	_w_count = WAVE_SHAPE.size();
	_w_dx.resize(_w_count);
	_w_dz.resize(_w_count);
	_w_k.resize(_w_count);
	_w_a.resize(_w_count);
	_w_w.resize(_w_count);
	_w_ph.resize(_w_count);
	_w_qa.resize(_w_count);
	for (int64_t wi = 0; wi < _w_count; wi++) {
		Variant entry = WAVE_SHAPE[wi];
		double off = entry[0];
		double L = entry[1];
		double ra = entry[2];
		double ph = entry[3];
		double k = GD_TAU / L;
		double a = a0 * ra;
		double dx_v = std::cos(base + off);
		double dz_v = std::sin(base + off);
		double w_v = std::sqrt(G * k);
		double q_v = 0.5 / (k * maxf(a, 1e-4) * getal(_w_count));
		_w_dx[wi] = dx_v;
		_w_dz[wi] = dz_v;
		_w_k[wi] = k;
		_w_a[wi] = a;
		_w_w[wi] = w_v;
		_w_ph[wi] = ph;
		_w_qa[wi] = minf(q_v, 1.0) * a;
		waves.append(Variant::boek({{"dx", dx_v}, {"dz", dz_v}, {"k", k}, {"a", a}, {"w", w_v}, {"ph", ph}, {"q", q_v}}));
	}
}

// Het golfveld van de plas (GolfVeld): vaste componenten voor de Tp's op de plas; de amplitudes volgen per
// punt uit de lokale Hs en Tp.
void EnvState::_bouw_spectrum(const Vector2& tp_bereik) {
	Variant sp = GolfVeld::componenten(tp_bereik.x, tp_bereik.y, wind_base_from);
	_neem_over(spec_f, sp["f"]);
	_neem_over(spec_df, sp["df"]);
	Variant comp = sp["comp"];
	int64_t n = comp.size();
	_s_dx.resize(n);
	_s_dz.resize(n);
	_s_k.resize(n);
	_s_w.resize(n);
	_s_ph.resize(n);
	_s_kx.resize(n);
	_s_kz.resize(n);
	_s_ux.resize(n);
	_s_uz.resize(n);
	for (int64_t c = 0; c < n; c++) {
		Variant d = comp[c];
		_s_dx[c] = getal(d["dx"]);
		_s_dz[c] = getal(d["dz"]);
		_s_k[c] = getal(d["k"]);
		_s_w[c] = getal(d["w"]);
		_s_ph[c] = getal(d["ph"]);
		_s_kx[c] = _s_k[c] * _s_dx[c];
		_s_kz[c] = _s_k[c] * _s_dz[c];
		double plat = 1.0 / std::tanh(_s_k[c] * GolfVeld::DIEPTE_PLAS);
		_s_ux[c] = _s_dx[c] * plat;
		_s_uz[c] = _s_dz[c] * plat;
	}
	spec_tp = Vector2(tp_bereik.x, maxf(tp_bereik.y, tp_bereik.x + 0.01));
	spec_tab = GolfVeld::tabel(spec_tp.x, spec_tp.y, spec_f, spec_df, _s_k);
	waves.clear();
	_w_count = 0;
	spec_on = true;
}

// De golven op (x, z): amplitude per frequentie, dan de scherpte van de toppen en de opzet (zo blijft het water gemiddeld op 0).
// Leeg als het daar vlak is. Elke vraag krijgt zijn eigen lijst: op de server rekenen meer kernen tegelijk met dezelfde
// EnvState, en een gedeelde lijst geeft een boot dan de golven van een ander.
PackedFloat32Array EnvState::_spec_amps(double x, double z) {
	PackedFloat32Array uit;
	Vector2 g = golf_at_cb(x, z);
	double hs = g.x;
	if (hs <= 1e-3) {
		return uit;
	}
	uit.resize(GolfVeld::NF + 2);
	double r = clampf((g.y - spec_tp.x) / (spec_tp.y - spec_tp.x), 0.0, 0.99999) * (GolfVeld::TP_N - 1);
	int64_t o = geheel(r) * GolfVeld::RIJ;
	r -= geheel(r);
	for (int64_t i = 0; i < GolfVeld::NF; i++) {
		uit[i] = hs * lerpf(spec_tab[o + i], spec_tab[o + i + GolfVeld::RIJ], r);
	}
	o += GolfVeld::NF;
	double lam = minf(1.0, GolfVeld::SCHERP / (hs * lerpf(spec_tab[o], spec_tab[o + GolfVeld::RIJ], r)));
	uit[GolfVeld::NF] = lam;
	uit[GolfVeld::NF + 1] = lam * hs * hs * lerpf(spec_tab[o + 1], spec_tab[o + 1 + GolfVeld::RIJ], r);
	return uit;
}

// Rustplek van het waterdeeltje dat nu op (x, z) ligt, tot op ongeveer 1 cm. De rest vangt _spec_hoogte op.
Vector2 EnvState::_spec_rust(const PackedFloat32Array& amp, double x, double z, double t) {
	double dx = 0.0;
	double dz = 0.0;
	int64_t c = 0;
	double klein = 0.0;
	for (int64_t i = 0; i < GolfVeld::NF; i++) {
		klein = maxf(klein, amp[i]);
	}
	klein *= 0.12;
	for (int64_t i = 0; i < GolfVeld::NF; i++) {
		double a = amp[i];
		if (a < klein) {  // de kleinste golfjes doen er voor de plek niet toe
			c += GolfVeld::ND;
			continue;
		}
		for (int64_t _j = 0; _j < GolfVeld::ND; _j++) {
			double s = a * std::sin(_s_kx[c] * x + _s_kz[c] * z - _s_w[c] * t + _s_ph[c]);
			dx += s * _s_ux[c];
			dz += s * _s_uz[c];
			c += 1;
		}
	}
	return Vector2(x + amp[GolfVeld::NF] * dx, z + amp[GolfVeld::NF] * dz);
}

// Waterhoogte op (x, z). diep: zoveel m onder water, waar de druk van een golf met exp(-k d) is afgenomen.
double EnvState::_spec_hoogte(double x, double z, double t, double diep) {
	PackedFloat32Array amp = _spec_amps(x, z);
	if (amp.is_empty()) {
		return 0.0;
	}
	Vector2 p = _spec_rust(amp, x, z, t);
	double lam = amp[GolfVeld::NF];
	double eta = 0.0;
	double dx = 0.0;
	double dz = 0.0;
	double hx = 0.0;
	double hz = 0.0;
	int64_t c = 0;
	for (int64_t i = 0; i < GolfVeld::NF; i++) {
		double a = amp[i];
		if (a < 1e-5) {
			c += GolfVeld::ND;
			continue;
		}
		double demp = diep > 0.0 ? std::exp(-_s_k[c] * diep) : 1.0;
		for (int64_t _j = 0; _j < GolfVeld::ND; _j++) {
			double ph = _s_kx[c] * p.x + _s_kz[c] * p.y - _s_w[c] * t + _s_ph[c];
			double s = a * std::sin(ph);
			eta += demp * a * std::cos(ph);
			dx += s * _s_ux[c];
			dz += s * _s_uz[c];
			hx -= demp * s * _s_kx[c];
			hz -= demp * s * _s_kz[c];
			c += 1;
		}
	}
	// het deeltje van p ligt nu op p - lam d; het laatste stukje naar (x, z) gaat over de helling
	return amp[GolfVeld::NF + 1] + eta + hx * (x - p.x + lam * dx) + hz * (z - p.y + lam * dz);
}

Vector3 EnvState::gerstner(double x, double z, double t) {
	if (spec_on) {
		return _spec_deeltje(x, z, t);
	}
	double dx = 0.0;
	double dy = 0.0;
	double dz = 0.0;
	double sc = 1.0;
	if (static_cast<bool>(amp_scale_cb)) {
		sc = amp_scale_cb(x, z);
	}
	for (int64_t i = 0; i < _w_count; i++) {
		double ph = _w_k[i] * (_w_dx[i] * x + _w_dz[i] * z) - _w_w[i] * t + _w_ph[i];
		double a = _w_a[i] * sc;
		double qa = _w_qa[i] * sc;
		double c = std::cos(ph);
		dx += qa * _w_dx[i] * c;
		dz += qa * _w_dz[i] * c;
		dy += a * std::sin(ph);
	}
	return Vector3(dx, dy, dz);
}

// Verplaatsing van het waterdeeltje dat in rust op (x, z) ligt, precies zoals de shader het tekent.
Vector3 EnvState::_spec_deeltje(double x, double z, double t) {
	PackedFloat32Array amp = _spec_amps(x, z);
	if (amp.is_empty()) {
		return Vector3::ZERO;
	}
	Vector3 d = Vector3(0.0, amp[GolfVeld::NF + 1], 0.0);
	double lam = amp[GolfVeld::NF];
	for (int64_t c = 0; c < _s_k.size(); c++) {
		double a = amp[c / GolfVeld::ND];
		double ph = _s_kx[c] * x + _s_kz[c] * z - _s_w[c] * t + _s_ph[c];
		d += Vector3(-lam * a * _s_ux[c] * std::sin(ph), a * std::cos(ph), -lam * a * _s_uz[c] * std::sin(ph));
	}
	return d;
}

double EnvState::water_height(double x, double z, double t) {
	if (spec_on) {
		return _spec_hoogte(x, z, t, 0.0);
	}
	double sc = 1.0;
	if (static_cast<bool>(amp_scale_cb)) {
		sc = amp_scale_cb(x, z);
	}
	if (sc <= 1e-4 || _w_count == 0) {
		return 0.0;
	}
	// Fast 2-pass flat-array Gerstner inversion (<0.1 mm accuracy, 5x faster than Dictionary lookups!)
	double px = x;
	double pz = z;
	for (int64_t _it = 0; _it < 2; _it++) {
		double dx = 0.0;
		double dz = 0.0;
		for (int64_t i = 0; i < _w_count; i++) {
			double ph = _w_k[i] * (_w_dx[i] * px + _w_dz[i] * pz) - _w_w[i] * t + _w_ph[i];
			double qac = _w_qa[i] * sc * std::cos(ph);
			dx += qac * _w_dx[i];
			dz += qac * _w_dz[i];
		}
		px = x - dx;
		pz = z - dz;
	}
	double dy = 0.0;
	for (int64_t i = 0; i < _w_count; i++) {
		double ph = _w_k[i] * (_w_dx[i] * px + _w_dz[i] * pz) - _w_w[i] * t + _w_ph[i];
		dy += _w_a[i] * sc * std::sin(ph);
	}
	return dy;
}

// Golfhoogte zoals een romp hem op diepte d (m) voelt: de druk van een golf neemt af met exp(-k d) (Smith).
double EnvState::golfdruk(double x, double z, double d, double t) {
	if (spec_on) {
		return _spec_hoogte(x, z, t, d);
	}
	return water_height(x, z, t);
}

// Exact 3D Gerstner/Airy water-particle orbital velocity (m/s) with exponential depth decay exp(k * y).
// On wave crests (sin(ph) = +1), water particles move forward with the wave (authentic surf-riding!).
Vector3 EnvState::wave_orbital_vel(double x, double z, double y, double t) {
	if (spec_on) {
		PackedFloat32Array amp = _spec_amps(x, z);
		if (amp.is_empty()) {
			return Vector3::ZERO;
		}
		double ys = clampf(y, -4.0, 0.0);
		Vector2 p = _spec_rust(amp, x, z, t);
		double ox = 0.0;
		double oy = 0.0;
		double oz = 0.0;
		int64_t c = 0;
		for (int64_t i = 0; i < GolfVeld::NF; i++) {
			double a = amp[i];
			if (a < 1e-5) {
				c += GolfVeld::ND;
				continue;
			}
			double av = a * _s_w[c] * std::exp(_s_k[c] * ys);
			for (int64_t _j = 0; _j < GolfVeld::ND; _j++) {
				double ph = _s_kx[c] * p.x + _s_kz[c] * p.y - _s_w[c] * t + _s_ph[c];
				double h = av * std::cos(ph);
				ox += h * _s_ux[c];
				oz += h * _s_uz[c];
				oy += av * std::sin(ph);
				c += 1;
			}
		}
		return Vector3(ox, oy, oz);
	}
	double sc = 1.0;
	if (static_cast<bool>(amp_scale_cb)) {
		sc = amp_scale_cb(x, z);
	}
	if (sc <= 1e-4 || _w_count == 0) {
		return Vector3::ZERO;
	}
	double y_sub = clampf(y, -4.0, 0.0);
	double vx = 0.0;
	double vy = 0.0;
	double vz = 0.0;
	for (int64_t i = 0; i < _w_count; i++) {
		double k = _w_k[i];
		double ph = k * (_w_dx[i] * x + _w_dz[i] * z) - _w_w[i] * t + _w_ph[i];
		double amp_v = _w_w[i] * _w_a[i] * sc * std::exp(k * y_sub);
		double vh = amp_v * std::sin(ph);
		vx += vh * _w_dx[i];
		vz += vh * _w_dz[i];
		vy -= amp_v * std::cos(ph);
	}
	return Vector3(vx, vy, vz);
}

void EnvState::_neem_over(PackedFloat32Array& doel, Variant bron) {
	doel.clear();
	for (Variant g : bron) {
		doel.append(getal(g));
	}
}

}  // namespace zeil
