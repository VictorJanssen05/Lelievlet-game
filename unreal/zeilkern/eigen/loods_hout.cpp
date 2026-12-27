// De vorm van de giek en de riem in de botenloods: dezelfde driehoeken als het model dat gereedschap/export/klussen.gd maakt.
#include "loods_hout.h"
#include "plaats.h"

#include <array>

namespace eigen {

const HoutInfo HOUT_INFO[HOUTSTUKKEN] = {{"giek", 0x853D14, 10.0, -20.25, 0.905, 1.55, {0.0, 0.8}}, {"riem", 0x99662E, 5.1, -19.94, 0.945, 1.4, {-1.0, 0.3}}};

namespace {
constexpr int HOEKEN = 20;
constexpr double STUKJE = 0.125, TAU = 6.283185307179586;      // m, zo vaak is de vorm in de lengte gedeeld
constexpr double PLEK_R = 0.15;                                // m, halve zijde van een oude plek

struct Rand { Plaats p, n; };

void vlak(Vel& uit, const Plaats (&q)[4], const Plaats (&n)[4]) {
	for (const auto& d : {std::array<int, 3>{0, 1, 2}, std::array<int, 3>{0, 2, 3}}) {
		const bool om = punt(kruis(q[d[1]] - q[d[0]], q[d[2]] - q[d[0]]), n[d[0]]) < 0.0;      // tegen de klok in is de voorkant, net als in vlet_romp.glb
		for (const int j : om ? std::array<int, 3>{d[0], d[2], d[1]} : d) {
			uit.p.push_back(q[j]);
			uit.n.push_back(n[j]);
		}
	}
}

/// Een doorsnede langs x trekken, met aan het ene eind maat r0 en aan het andere r1, en de einden dicht.
void staaf(Vel& uit, const std::vector<Rand>& rand, double x0, double x1, double r0, double r1) {
	const int delen = static_cast<int>(std::ceil((x1 - x0) / STUKJE - 1e-9));
	for (size_t h = 0; h < rand.size(); h++) {
		const Rand &a = rand[h], &b = rand[(h + 1) % rand.size()];
		const auto op = [&](const Rand& w, double f) { return Plaats{x0 + (x1 - x0) * f, 0.0, 0.0} + w.p * (r0 + (r1 - r0) * f); };
		for (int i = 0; i < delen; i++) {
			const double f0 = static_cast<double>(i) / delen, f1 = static_cast<double>(i + 1) / delen;
			vlak(uit, {op(a, f0), op(b, f0), op(b, f1), op(a, f1)}, {a.n, b.n, b.n, a.n});
		}
		for (const double f : {0.0, 1.0}) {
			const Plaats c{x0 + (x1 - x0) * f, 0.0, 0.0}, n{f * 2.0 - 1.0, 0.0, 0.0};
			vlak(uit, {c, op(a, f), op(b, f), c}, {n, n, n, n});
		}
	}
}

std::vector<Rand> rond() {
	std::vector<Rand> uit;
	for (int h = 0; h < HOEKEN; h++) {
		const Plaats n{0.0, std::cos(TAU * h / HOEKEN), std::sin(TAU * h / HOEKEN)};
		uit.push_back({n, n});
	}
	return uit;
}

/// Het blad van de riem: een platte plank met ronde zijkanten.
std::vector<Rand> blad(double dik, double breed) {
	std::vector<Rand> uit;
	for (int h = 0; h < HOEKEN; h++) {
		const double c = std::cos(TAU * h / HOEKEN), s = std::sin(TAU * h / HOEKEN);
		const double z = std::fabs(s) > 0.01 ? std::copysign(breed - dik, s) : 0.0;
		uit.push_back({{0.0, dik * c, z + dik * s}, {0.0, c, s}});
	}
	return uit;
}
}

Vel hout_vorm(HoutStuk stuk) {
	Vel uit;
	if (stuk == HOUT_GIEK) staaf(uit, rond(), -1.55, 1.55, 0.045, 0.058);
	else {
		staaf(uit, rond(), -0.62, 1.4, 0.024, 0.024);
		staaf(uit, blad(0.015, 0.06), -1.4, -0.6, 1.0, 1.0);
	}
	return uit;
}

Schade oud_hout(HoutStuk stuk, int zaad) {
	Schade s;
	const Vel vel = hout_vorm(stuk);
	const Plaats wil = een_lang({0.0, 0.6, 0.4});
	for (int i = 0; i < 2; i++) {
		SchadePlek p;
		const double x = HOUT_INFO[stuk].oud[i] + 0.04 * std::sin(zaad * 1.7 + i * 2.3);
		double best = -1e9;
		for (size_t j = 0; j < vel.p.size(); j++) {      // bovenop, schuin naar jou toe
			const double goed = punt(vel.n[j], wil) - 4.0 * std::fabs(vel.p[j].x - x);
			if (goed <= best) continue;
			best = goed;
			p.p = vel.p[j];
			p.n = vel.n[j];
		}
		p.p.x = x;
		p.id = ++s.teller;
		p.zone = LAK;
		p.r = PLEK_R;
		p.zaad = std::abs(zaad * 7919 + i * 104729) % 100000;
		s.plekken.push_back(p);
	}
	return s;
}

}  // namespace eigen
