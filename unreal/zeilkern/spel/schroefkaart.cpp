// Tekent het schroefwater van bovenaf op een kaart: per boot een vloeiend lint door zijn pakketjes water (shaders/schroefwater_kaart.gdshader).
#include <algorithm>
#include <cmath>

#include "schroefwater.h"

namespace vletspel {

namespace {
constexpr double DUUR = 15.0;
constexpr int DEEL = 3;      // stukjes lint tussen twee pakketjes

double glad_(double a, double b, double x) {
	const double t = std::clamp((x - a) / (b - a), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}
double meng_(double a, double b, double t) { return a + (b - a) * t; }

/// Een straal in stilstaand water remt af door het water dat hij meesleurt: v = v0 x0 / x, dus x groeit met de wortel van t.
double gereisd(double v0, double d, double t) {
	const double x0 = 6.2 * d;
	return std::sqrt(2.0 * x0 * v0 * t + x0 * x0) - x0;
}

float deel(float x) { return x - std::floor(x); }
float hsh(float x, float y) {
	float a = deel(x * 0.1031f), b = deel(y * 0.1031f), c = a;
	const float s = a * (b + 33.33f) + b * (c + 33.33f) + c * (a + 33.33f);
	a += s;
	b += s;
	c += s;
	return deel((a + b) * c);
}
float ruis(float x, float y) {
	const float ix = std::floor(x), iy = std::floor(y), fx = x - ix, fy = y - iy;
	const float ux = fx * fx * (3.0f - 2.0f * fx), uy = fy * fy * (3.0f - 2.0f * fy);
	const float a = hsh(ix, iy), b = hsh(ix + 1.0f, iy), c = hsh(ix, iy + 1.0f), d = hsh(ix + 1.0f, iy + 1.0f);
	return (a + (b - a) * ux) * (1.0f - uy) + (c + (d - c) * ux) * uy;
}
}  // namespace

bool Schroefwater::begin(double x, double z) {
	bool nu = false;
	for (const Rij& r : rij) nu |= !r.leeg;
	if (!nu && !iets) return false;
	if (nu && iets && klok - getekend < 1.0 / 30.0 - 0.002 && klok >= getekend) return false;      // 30 keer per seconde is genoeg
	iets = nu;      // is het net weg, dan nog een keer een lege kaart
	getekend = klok;
	const double half = 0.5 * N * TEXEL;
	ox = std::round((x - half) / TEXEL) * TEXEL;
	oz = std::round((z - half) / TEXEL) * TEXEL;
	driehoeken.clear();
	for (int b = 0; b < BOTEN; b++) if (!rij[b].leeg) soorten[b] = rij[b].soort, leg_lint(b);
	return true;
}

/// Waar de pakketjes nu zijn en hoe breed: dwarsrijen van drie punten, met driehoeken ertussen.
void Schroefwater::leg_lint(int boot) {
	const Rij& r = rij[boot];
	const SchroefSoort& s = r.soort;
	int aantal = 0;
	while (aantal < PAKJES && r.ring[static_cast<size_t>((r.kop + aantal) % PAKJES)].vol) aantal++;
	if (aantal < 2) return;
	const auto pakje = [&](int i) -> const Pakje& { return r.ring[static_cast<size_t>((r.kop + std::clamp(i, 0, aantal - 1)) % PAKJES)]; };
	const auto plek = [&](int i, double& x, double& z) {
		const Pakje& p = pakje(i);
		const double v0 = std::hypot(p.vx, p.vz), weg = v0 < 0.01 ? 0.0 : gereisd(v0, s.d, std::clamp(klok - p.t, 0.0, DUUR)) / v0;
		x = p.x + p.vx * weg;
		z = p.z + p.vz * weg;
	};
	Hoek vorige[3];
	for (int k = 0; k <= (aantal - 1) * DEEL; k++) {
		const int i = std::min(k / DEEL, aantal - 2);
		const double f = static_cast<double>(k - i * DEEL) / DEEL;
		double x[4], z[4];
		for (int q = 0; q < 4; q++) plek(i - 1 + q, x[q], z[q]);
		// vloeiende kromme door de pakketjes (Catmull-Rom): ook in een krappe bocht geen knikken
		const auto krom = [f](const double* p) { return 0.5 * (2.0 * p[1] + (p[2] - p[0]) * f + (2.0 * p[0] - 5.0 * p[1] + 4.0 * p[2] - p[3]) * f * f + (3.0 * p[1] - p[0] - 3.0 * p[2] + p[3]) * f * f * f); };
		const auto helling = [f](const double* p) { return 0.5 * ((p[2] - p[0]) + 2.0 * (2.0 * p[0] - 5.0 * p[1] + 4.0 * p[2] - p[3]) * f + 3.0 * (3.0 * p[1] - p[0] - 3.0 * p[2] + p[3]) * f * f); };
		const Pakje &a = pakje(i), &b = pakje(i + 1);
		const double vx = meng_(a.vx, b.vx, f), vz = meng_(a.vz, b.vz, f), v0 = std::hypot(vx, vz), oud = std::clamp(klok - meng_(a.t, b.t, f), 0.0, DUUR);
		if (oud > 6.0 * s.bubbel) break;      // hier is niets meer van te zien
		// achteruit komt het schuim langs beide kanten van de boot naar voren
		const double terug = meng_(a.terug ? 1.0 : 0.0, b.terug ? 1.0 : 0.0, f);
		const double half = s.half + 0.12 * gereisd(v0, s.d, oud) + 0.23 * std::sqrt(oud) + terug * s.romp * glad_(0.0, 0.5, oud);
		double rx = helling(x), rz = helling(z);
		if (std::hypot(rx, rz) < 1e-4) {
			rx = v0 > 0.01 ? vx : 1.0;
			rz = v0 > 0.01 ? vz : 0.0;
		}
		const double l = std::hypot(rx, rz);
		Hoek nu[3];
		for (int q = 0; q < 3; q++) {
			const double dwars = q - 1.0, ver = dwars * half * 1.25;
			nu[q] = {(krom(x) - rz / l * ver - ox) / TEXEL, (krom(z) + rx / l * ver - oz) / TEXEL, dwars, meng_(a.meters, b.meters, f), oud, half, meng_(a.wit, b.wit, f), meng_(a.glad, b.glad, f)};
		}
		if (k > 0 && std::fmax(std::fmax(nu[0].wit, nu[0].glad), std::fmax(vorige[0].wit, vorige[0].glad)) > 0.01) {
			for (int q = 0; q < 2; q++) {
				for (const Drie& d : {Drie{{vorige[q], vorige[q + 1], nu[q]}, boot, 0.0, 0.0}, Drie{{vorige[q + 1], nu[q + 1], nu[q]}, boot, 0.0, 0.0}}) {
					driehoeken.push_back(d);
					driehoeken.back().onder = std::min({d.h[0].y, d.h[1].y, d.h[2].y});
					driehoeken.back().boven = std::max({d.h[0].y, d.h[1].y, d.h[2].y});
				}
			}
		}
		std::copy(nu, nu + 3, vorige);
	}
}

void Schroefwater::baan(int nr) {
	const int y0 = nr * (N / BANEN), y1 = y0 + N / BANEN;
	std::fill(uit.begin() + static_cast<std::ptrdiff_t>(y0) * N * 4, uit.begin() + static_cast<std::ptrdiff_t>(y1) * N * 4, static_cast<uint8_t>(0));
	for (const Drie& d : driehoeken) if (d.boven >= y0 && d.onder <= y1) vul(d, y0, y1);
}

/// Een driehoek van het lint, alleen de rijen y0 tot y1. Een punt op een gedeelde rand hoort bij een van de twee, anders zie je naden.
void Schroefwater::vul(const Drie& d, int y0, int y1) {
	const Hoek *a = &d.h[0], *b = &d.h[1], *c = &d.h[2];
	double vlak = (b->x - a->x) * (c->y - a->y) - (b->y - a->y) * (c->x - a->x);
	if (std::fabs(vlak) < 1e-9) return;
	if (vlak < 0.0) {
		std::swap(b, c);
		vlak = -vlak;
	}
	const auto rand = [](const Hoek& p, const Hoek& q, double x, double y) { return (q.x - p.x) * (y - p.y) - (q.y - p.y) * (x - p.x); };
	const auto hoort = [](const Hoek& p, const Hoek& q) { return q.y < p.y || (q.y == p.y && q.x > p.x); };
	const bool h0 = hoort(*b, *c), h1 = hoort(*c, *a), h2 = hoort(*a, *b);
	const SchroefSoort& s = soorten[d.boot];
	const int x0 = std::max(0, static_cast<int>(std::floor(std::min({a->x, b->x, c->x}) - 0.5))), x1 = std::min(N - 1, static_cast<int>(std::ceil(std::max({a->x, b->x, c->x}))));
	const int j0 = std::max(y0, static_cast<int>(std::floor(d.onder - 0.5))), j1 = std::min(y1 - 1, static_cast<int>(std::ceil(d.boven)));
	const float schuif = static_cast<float>(d.boot) * 37.0f;
	for (int j = j0; j <= j1; j++) {
		for (int i = x0; i <= x1; i++) {
			const double px = i + 0.5, py = j + 0.5, w0 = rand(*b, *c, px, py), w1 = rand(*c, *a, px, py), w2 = rand(*a, *b, px, py);
			if (w0 < 0.0 || w1 < 0.0 || w2 < 0.0 || (w0 == 0.0 && !h0) || (w1 == 0.0 && !h1) || (w2 == 0.0 && !h2)) continue;
			const auto tussen = [&](double Hoek::*wat) { return static_cast<float>((a->*wat * w0 + b->*wat * w1 + c->*wat * w2) / vlak); };
			const float oud = tussen(&Hoek::oud), dwars = tussen(&Hoek::dwars), wit_ = tussen(&Hoek::wit), sterk = tussen(&Hoek::glad);
			// meters langs en dwars op het lint: het patroon hoort bij het water en stroomt dus mee
			const float qx = tussen(&Hoek::meters) + schuif, qy = dwars * tussen(&Hoek::half) + schuif;
			const float wx = ruis(qx * 1.1f, qy * 1.1f + oud * 0.35f) - 0.5f, wy = ruis(qx * 1.1f + 19.0f, qy * 1.1f - oud * 0.35f) - 0.5f;
			const float wolk = 0.62f * ruis(qx * 1.5f + wx * 1.8f, qy * 1.5f + wy * 1.8f) + 0.38f * ruis(qx * 3.4f - wx * 2.6f + oud * 0.5f, qy * 3.4f - wy * 2.6f + oud * 0.5f);
			const double af = std::fabs(dwars) * 1.25, rafel = af + (wx * 0.75 + (wolk - 0.5) * 0.5) * glad_(0.0, 1.2, oud);
			const double vorm = 1.0 - glad_(0.35, 1.0, rafel);
			// in oud schroefwater drijft het schuim naar de randen en blijft het midden glad
			const double zij = glad_(0.25, 0.65, rafel) * (1.0 - glad_(0.7, 1.05, rafel));
			const double verdeling = meng_(vorm, 0.35 * vorm + 0.8 * zij, glad_(1.0, 0.8 * s.bubbel, oud) * 0.75);
			const double boven = glad_(0.0, std::fmax(s.boven, 0.02), oud), einde = 1.0 - glad_(0.7 * DUUR, DUUR, oud);
			const double kleur[3] = {wit_ * boven * std::exp(-oud / s.bubbel) * verdeling * (0.34 + 0.95 * wolk),
					sterk * std::exp(-oud * 0.13) * (1.0 - glad_(0.3, 1.2, af)), sterk * boven * std::exp(-oud * 0.55) * vorm * wolk * 1.6};
			uint8_t* p = uit.data() + (static_cast<size_t>(j) * N + i) * 4;
			for (int k = 0; k < 3; k++) p[k] = std::max(p[k], static_cast<uint8_t>(std::lround(255.0 * std::clamp(kleur[k] * einde, 0.0, 1.0))));      // waar het lint over zichzelf ligt wordt het niet dubbel zo wit
		}
	}
}

}  // namespace vletspel
