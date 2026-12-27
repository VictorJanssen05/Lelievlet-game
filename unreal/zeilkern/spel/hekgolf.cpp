// De golf achter de boot en het gladde spoor van de romp. Uitleg staat in hekgolf.h.
#include "hekgolf.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace vletspel {

namespace {

constexpr double STAP_M = 0.6, SPRONG = 8.0;      // m tussen twee punten van de baan; verder dan SPRONG is de boot verplaatst
constexpr double VEEG = 4.0, OPZIJ = 19.5;

double glad(double a, double b, double x) {
	const double t = std::clamp((x - a) / (b - a), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

double meng(double a, double b, double t) { return a + (b - a) * t; }

float half(uint16_t h) {
	const int e = h >> 10 & 31, m = h & 1023;
	const float w = e == 0 ? std::ldexp(static_cast<float>(m), -24) : e == 31 ? 0.0f : std::ldexp(static_cast<float>(m + 1024), e - 25);
	return h & 0x8000 ? -w : w;
}

}  // namespace

bool Hekgolf::lees(const std::string& bin, int nx, int ny, double x0, double dx, double stap, int laag, int lagen, double v0) {
	nu.patroon.reset();
	if (nx < 2 || ny < 2 || lagen < 2 || laag < 0) return false;
	const size_t per = static_cast<size_t>(nx) * static_cast<size_t>(ny), begin_ = per * static_cast<size_t>(laag), aantal = per * static_cast<size_t>(lagen);
	if (bin.size() < (begin_ + aantal) * 2) return false;
	const auto p = std::make_shared<Patroon>(Patroon{nx, ny, lagen, x0, dx, std::log(stap), v0, std::vector<float>(aantal), {}});
	for (size_t i = 0; i < aantal; i++) {
		uint16_t h;
		std::memcpy(&h, bin.data() + (begin_ + i) * 2, 2);
		p->tabel[i] = half(h);
	}
	for (int i = 0; i <= lagen; i++) p->rek.push_back(v0 * v0 * std::exp(2.0 * p->lr * i) / dx);
	nu.patroon = p;
	uit.assign(static_cast<size_t>(N) * N * 4, 0.0f);
	return true;
}

void Hekgolf::neem_patroon(const Hekgolf& h) {
	if (nu.patroon == h.nu.patroon) return;
	nu.patroon = h.nu.patroon;
	weg = true;
}

void Hekgolf::zet_buren(const std::vector<const Hekgolf*>& boten) { buren.assign(boten.begin(), boten.begin() + static_cast<std::ptrdiff_t>(std::min(boten.size(), BUREN))); }

void Hekgolf::volg(double x, double z, double vx, double vz, double t) {
	const double snel = std::hypot(vx, vz), dt = t - nu.tijd;
	if (weg || dt < 0.0 || std::hypot(x - px, z - pz) > SPRONG) {
		// alsof hij al een tijd zo voer, anders moet de hekgolf eerst nog groeien
		weg = false;
		t_veld = -1.0;
		v = snel;
		if (v > 0.05) { rx = vx / v; rz = vz / v; }
		punten.clear();
		const int n = v > 0.3 ? PUNTEN : 1;
		for (int i = 0; i < n; i++) punten.push_back({x - rx * STAP_M * i, z - rz * STAP_M * i, rx, rz, v, t - STAP_M * i / std::max(v, 0.3)});
	} else {
		v = meng(v, snel, 1.0 - std::exp(-dt / 0.5));
		if (snel > 0.3) {
			const double ex = vx / snel, ez = vz / snel, f = rx * vx + rz * vz > 0.0 ? 1.0 - std::exp(-dt / 0.2) : 1.0;
			rx = meng(rx, ex, f);
			rz = meng(rz, ez, f);
			const double l = std::hypot(rx, rz);
			rx /= l; rz /= l;
		}
		if (std::hypot(punten[0].x - x, punten[0].z - z) >= STAP_M) {
			punten.insert(punten.begin(), {x, z, rx, rz, v, t});
			if (punten.size() > PUNTEN) punten.pop_back();
		}
	}
	px = x; pz = z; nu.tijd = t;
	nu.baan.assign(1, {px, pz, rx, rz, v, nu.tijd});
	nu.baan.insert(nu.baan.end(), punten.begin(), punten.end());
	nu.stuk.resize(nu.baan.size() - 1);
	const double v0 = nu.patroon ? nu.patroon->v0 : 1.0, lr = nu.patroon ? nu.patroon->lr : 1.0;
	const int lagen = nu.patroon ? nu.patroon->lagen : 2;
	for (size_t i = 0; i + 1 < nu.baan.size(); i++) {
		const auto laag = [&](double w) { return w > 0.0 ? std::clamp(std::log(w / v0) / lr, 0.0, lagen - 1.001) : 0.0; };
		const auto sterk = [&](double w) { return glad(0.65 * v0, 1.1 * v0, w); };
		nu.stuk[i] = {std::hypot(nu.baan[i + 1].x - nu.baan[i].x, nu.baan[i + 1].z - nu.baan[i].z) + 1e-4, sterk(nu.baan[i].v), sterk(nu.baan[i + 1].v), laag(nu.baan[i].v), laag(nu.baan[i + 1].v)};
	}
}

double Hekgolf::Patroon::laag_op(int i, double fx, double fy) const {
	if (fx < 0.0 || fx >= nx - 1 || fy >= ny - 1) return 0.0;
	const int ix = static_cast<int>(fx), iy = static_cast<int>(fy);
	const float* a = tabel.data() + (static_cast<size_t>(i) * ny + iy) * nx + ix;
	return meng(meng(a[0], a[1], fx - ix), meng(a[nx], a[nx + 1], fx - ix), fy - iy);
}

/// Hoogte x m voor en y m opzij van de boot. Golflengtes gaan met het kwadraat van de vaart: rek de lagen uit tot precies deze vaart.
double Hekgolf::Patroon::hoogte(double sterk, double laag, double vaart, double x, double y) const {
	if (sterk <= 0.0 || x <= -49.0 || y >= OPZIJ) return 0.0;
	const int i = static_cast<int>(laag);
	const double inv = 1.0 / (vaart * vaart), a = rek[i] * inv, b = rek[i + 1] * inv, begin_ = x0 / dx;
	const double h = meng(laag_op(i, x * a - begin_, y * a), laag_op(i + 1, x * b - begin_, y * b), laag - i);
	return h == 0.0 ? 0.0 : sterk * (x < -38.0 ? glad(-49.0, -38.0, x) : 1.0) * (y > 14.0 ? 1.0 - glad(14.0, OPZIJ, y) : 1.0) * h;
}

static double afstand(double x, double z, double ax, double az, double bx, double bz, double& f) {
	const double ex = bx - ax, ez = bz - az, qx = x - ax, qz = z - az;
	f = std::clamp((qx * ex + qz * ez) / std::max(ex * ex + ez * ez, 1e-6), 0.0, 1.0);
	const double dx = qx - ex * f, dz = qz - ez * f;
	return std::sqrt(dx * dx + dz * dz);
}

int Hekgolf::zoek(const Moment& m, double x, double z, double straal, int* welke) {
	if (m.baan.size() < 2 || !m.patroon) return 0;
	double d[PUNTEN + 1], dicht = 1e12, f;
	const int n = static_cast<int>(m.baan.size()) - 1;
	for (int i = 0; i < n; i++) {
		d[i] = afstand(x, z, m.baan[i].x, m.baan[i].z, m.baan[i + 1].x, m.baan[i + 1].z, f);
		dicht = std::min(dicht, d[i]);
	}
	if (dicht > OPZIJ + straal) return 0;
	int uit_n = 0;
	for (int i = 0; i < n; i++) if (d[i] < dicht + 2.0 * straal + 1.2) welke[uit_n++] = i;
	return uit_n;
}

double Hekgolf::som(const Moment& m, const int* welke, int n, double x, double z) {
	// eerst alle afstanden, zonder keuzes in de lus: dan rekent de processor er meer tegelijk
	double d[PUNTEN + 1], fr[PUNTEN + 1], dicht = 1e12;
	for (int j = 0; j < n; j++) d[j] = afstand(x, z, m.baan[welke[j]].x, m.baan[welke[j]].z, m.baan[welke[j] + 1].x, m.baan[welke[j] + 1].z, fr[j]);
	for (int j = 0; j < n; j++) dicht = std::min(dicht, d[j]);
	if (dicht >= OPZIJ) return 0.0;
	double h = 0.0, w_som = 1e-6;
	for (int j = 0; j < n; j++) {
		if (d[j] > dicht + 1.15) continue;
		const Punt2 &a = m.baan[welke[j]], &b = m.baan[welke[j] + 1];
		const double f = fr[j], ex = b.x - a.x, ez = b.z - a.z;
		const double w = std::exp(-VEEG * (d[j] - dicht)) * m.stuk[welke[j]].lang;
		double qx = meng(a.rx, b.rx, f), qz = meng(a.rz, b.rz, f);
		const double l = std::max(std::sqrt(qx * qx + qz * qz), 1e-9);
		qx /= l; qz /= l;
		const double vaart = meng(a.v, b.v, f), ux = x - a.x - ex * f, uz = z - a.z - ez * f;
		const Stuk& s = m.stuk[welke[j]];
		h += w * m.patroon->hoogte(meng(s.sterk0, s.sterk1, f), meng(s.laag0, s.laag1, f), vaart, ux * qx + uz * qz - vaart * (m.tijd - meng(a.t, b.t, f)), std::fabs(qx * uz - qz * ux));
		w_som += w;
	}
	return h / w_som;
}

/// Door de romp geroerd water dempt de rimpels: scripts/render/schroefwater.gd en shaders/schroefwater_kaart.gdshader ("vlet").
double Hekgolf::spoor(const Moment& m, const int* welke, int n, double x, double z) {
	double beste = 0.0, f = 0.0;
	for (int j = 0; j < n; j++) {
		const Punt2 &a = m.baan[welke[j]], &b = m.baan[welke[j] + 1];
		const double d = afstand(x, z, a.x, a.z, b.x, b.z, f), oud = std::max(0.0, m.tijd - meng(a.t, b.t, f));
		if (oud > 15.0) continue;
		const double half_ = 0.5 + 0.23 * std::sqrt(oud);
		const double g = glad(0.3, 1.2, meng(a.v, b.v, f)) * std::exp(-0.13 * oud) * (1.0 - glad(10.5, 15.0, oud)) * (1.0 - glad(0.3, 1.2, d / half_));
		beste = std::max(beste, g);
	}
	return beste;
}

double Hekgolf::hoogte(double x, double z) const {
	int welke[PUNTEN + 1];
	return som(nu, welke, zoek(nu, x, z, 0.0, welke), x, z);
}

bool Hekgolf::begin() {
	if (t_veld >= 0.0 && nu.tijd >= t_veld && nu.tijd - t_veld < 1.0 / 30.0 - 0.002) return false;
	t_veld = nu.tijd;
	// de boot vooraan, het water erachter in beeld
	const double half_ = 0.5 * N * TEXEL, terug = std::min(14.0, 6.0 * v);
	nu.ox = std::round((px - rx * terug - half_) / TEXEL) * TEXEL;
	nu.oz = std::round((pz - rz * terug - half_) / TEXEL) * TEXEL;
	werk.assign(1, nu);
	for (const Hekgolf* h : buren) if (!h->weg) werk.push_back(h->nu);
	werk_uit.resize(uit.size());
	return true;
}

void Hekgolf::klaar() {
	uit.swap(werk_uit);
	uit_x = werk[0].ox;
	uit_z = werk[0].oz;
}

void Hekgolf::blok(int nr) {
	const int bi = nr % (N / BLOK) * BLOK, bj = nr / (N / BLOK) * BLOK;
	const double ox = werk[0].ox, oz = werk[0].oz, mx = ox + (bi + BLOK * 0.5) * TEXEL, mz = oz + (bj + BLOK * 0.5) * TEXEL, straal = (BLOK * 0.5 + 1.0) * TEXEL * 1.4143;
	constexpr int R = BLOK + 2;
	double h[R * R] = {}, glad_[BLOK * BLOK] = {}, breed[R], hoog[R];
	const auto rand = [](int q) { const double u = static_cast<double>(q) / (N - 1); return glad(0.0, 0.08, u) * (1.0 - glad(0.92, 1.0, u)); };
	for (int i = 0; i < R; i++) breed[i] = rand(bi + i - 1), hoog[i] = rand(bj + i - 1);
	for (const Moment& m : werk) {
		int welke[PUNTEN + 1], jong[PUNTEN + 1];      // jong: de stukken baan waarvan het gladde spoor dit blok raakt
		const int n = zoek(m, mx, mz, straal, welke);
		int n_jong = 0;
		bool golft = false;
		for (int j = 0; j < n; j++) {
			const Punt2 &a = m.baan[welke[j]], &b = m.baan[welke[j] + 1];
			double f;
			golft = golft || m.stuk[welke[j]].sterk0 > 0.0 || m.stuk[welke[j]].sterk1 > 0.0;
			if (m.tijd - a.t <= 15.0 && std::max(a.v, b.v) > 0.3 && afstand(mx, mz, a.x, a.z, b.x, b.z, f) < straal + 1.7) jong[n_jong++] = welke[j];
		}
		for (int j = 0; j < R && golft; j++) {
			for (int i = 0; i < R; i++) {
				const double sterk = breed[i] * hoog[j];
				if (sterk > 0.0) h[j * R + i] += sterk * som(m, welke, n, ox + (bi + i - 1) * TEXEL, oz + (bj + j - 1) * TEXEL);
			}
		}
		for (int j = 0; j < BLOK && n_jong > 0; j++) {
			for (int i = 0; i < BLOK; i++) glad_[j * BLOK + i] = std::max(glad_[j * BLOK + i], spoor(m, jong, n_jong, ox + (bi + i) * TEXEL, oz + (bj + j) * TEXEL));
		}
	}
	for (int j = 0; j < BLOK; j++) {
		float* p = werk_uit.data() + (static_cast<size_t>(bj + j) * N + bi) * 4;
		for (int i = 0; i < BLOK; i++, p += 4) {
			const double* q = h + (j + 1) * R + i + 1;
			p[0] = static_cast<float>(q[0]);
			p[1] = static_cast<float>((q[1] - q[-1]) / (2.0 * TEXEL));
			p[2] = static_cast<float>((q[R] - q[-R]) / (2.0 * TEXEL));
			p[3] = static_cast<float>(glad_[j * BLOK + i]);
		}
	}
}

}  // namespace vletspel
