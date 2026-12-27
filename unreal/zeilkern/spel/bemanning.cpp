// Hoe de mensen in een boot bewegen: rondkijken, ademen, tegen de helling in hangen en met een golf meeveren.
#include "bemanning.h"

#include <algorithm>
#include <cmath>

#include "../eigen/zeiler.h"

namespace vletspel {

namespace {
constexpr double ZIJWAARTS = 0.95, OMHOOG = 0.40, OMLAAG = -0.35;      // rad: verder draait hij zijn hoofd niet
constexpr double PI = 3.14159265358979;
}

double Blik::kans() {
	zaad = zaad * 1664525u + 1013904223u;
	return (zaad >> 8) / 16777216.0;
}

Leven Blik::volg(double dt, const Gevoel& g, const std::array<double, 3>& voor, double loef, bool stuurt, uint32_t eigen) {
	if (zaad == 0) {
		zaad = eigen * 2654435761u + 12345u;
		for (int i = 0; i < 4; i++) kans();
		tijd = kans() * 10.0;
	}
	tijd += dt;
	wacht -= dt;
	if (wacht <= 0.0) {
		wacht = 1.5 + 4.5 * kans();
		const double k = kans(), lij = loef == 0.0 ? (kans() < 0.5 ? -1.0 : 1.0) : -loef, ruis = (kans() - 0.5) * 0.3;
		if (k < (stuurt ? 0.55 : 0.30)) doel_x = 1.0, doel_y = 0.0, doel_z = ruis;                               // vooruit
		else if (k < (stuurt ? 0.78 : 0.45)) doel_x = 1.0, doel_y = 0.55, doel_z = lij * 0.35 + ruis;            // naar het zeil
		else if (k < 0.72) doel_x = 0.45, doel_y = -0.05, doel_z = lij + ruis;                                    // over het water aan lij
		else if (k < 0.86) doel_x = 0.5, doel_y = 0.0, doel_z = -lij;                                             // over zijn schouder naar loef
		else doel_x = stuurt ? 1.0 : -1.0, doel_y = -0.12, doel_z = lij * 0.5 + ruis;                             // naar een van de anderen
	}
	// zo ver moet zijn hoofd draaien, vanaf waar het in zijn houding heen wijst
	const double hier = std::atan2(voor[2], voor[0]), daar = std::atan2(doel_z, doel_x);
	const double wil = std::clamp(-std::remainder(daar - hier, 2.0 * PI), -ZIJWAARTS, ZIJWAARTS);
	const double vlak = std::hypot(voor[0], voor[2]);
	const double wil_op = std::clamp(std::atan2(doel_y, std::hypot(doel_x, doel_z)) - std::atan2(voor[1], vlak), OMLAAG, OMHOOG);
	// een hoofd komt soepel op gang en stopt zonder doorschieten
	const auto veer = [&](double& x, double& v, double doel, double stijf) {
		for (double t = std::min(dt, 0.25); t > 1e-9; t -= 1.0 / 60.0) {
			const double h = std::min(t, 1.0 / 60.0);
			v += (stijf * stijf * (doel - x) - 2.0 * stijf * v) * h;
			x += v * h;
		}
	};
	veer(nu.kijk, snel_kijk, wil, 5.0);
	veer(nu.op, snel_op, wil_op, 4.0);
	const double mee = 1.0 - std::exp(-std::min(dt, 0.25) * 3.0);
	const double wiebel = 0.015 * std::sin(tijd * 0.43 + 2.0 * std::sin(tijd * 0.17));
	nu.leun += (std::clamp(-g.helling * 0.45 - g.draait * 0.10, -0.22, 0.22) + wiebel - nu.leun) * mee;
	nu.buig += (std::clamp(g.stamp * 0.5, -0.12, 0.12) + 0.012 * std::sin(tijd * 0.31) - nu.buig) * mee;
	nu.adem = 0.013 * std::sin(tijd * 1.7);
	return nu;
}

void Bemanning::zorg(const Lijf& mal, int nummer) {
	for (Opvarende& o : wie) if (!o.lijf) o.lijf = std::make_shared<Lijf>(mal);
	if (gekleed == nummer) return;
	gekleed = nummer;
	for (int i = 0; i < PLEKKEN; i++) wie[static_cast<size_t>(i)].kleren = eigen::iemand(nummer * PLEKKEN + i);
}

void Bemanning::kleed(const eigen::Zeiler& z) {
	wie[0].kleren = z;
	const int ik = z.gekozen ? z.wie : 0, vrij = eigen::iemand(gekleed * PLEKKEN).wie;      // vrij: wie er anders aan het roer zat
	for (int i = 1; i < PLEKKEN; i++) {
		const int hij = eigen::iemand(gekleed * PLEKKEN + i).wie;
		wie[static_cast<size_t>(i)].kleren.wie = hij == ik ? vrij : hij;
	}
}

Gevoel Bemanning::voel(double dt, double x_x, double x_y, double x_z, double z_y) {
	const double nu = std::atan2(-x_z, x_x);
	if (voer && dt > 1e-6) draait += (std::clamp(std::remainder(nu - koers, 2.0 * PI) / dt, -1.5, 1.5) - draait) * (1.0 - std::exp(-dt * 4.0));
	koers = nu;
	voer = true;
	return {std::asin(std::clamp(-z_y, -1.0, 1.0)), std::asin(std::clamp(x_y, -1.0, 1.0)), draait};
}

void Bemanning::volg(double dt, const AanBoord& houding, const Lijf& mal, bool schouw, double roer, int kant, int aantal, const Gevoel& g, int nummer) {
	zorg(mal, nummer);
	const AanBoord::Boot& b = houding.boot[schouw ? 1 : 0];
	stuurman.volg(dt, mal, b, roer, kant);
	for (int i = 0; i < PLEKKEN; i++) {
		Opvarende& o = wie[static_cast<size_t>(i)];
		o.zichtbaar = i < aantal;
		if (!o.zichtbaar) continue;
		const std::vector<float>& stand = i == 0 ? stuurman.stand() : b.maat[i - 1][kant];
		const float* h = &stand[18 * 12];
		o.lijf->zit(stand, blik[i].volg(dt, g, {h[6], h[7], h[8]}, i == 3 ? 0.0 : kant == 1 ? 1.0 : -1.0, i == 0, static_cast<uint32_t>(nummer * PLEKKEN + i + 1)));
	}
}

void Bemanning::stuur_motor(double dt, const AanBoord::Stand& stand, const Lijf& mal, const Gevoel& g, int nummer) {
	zorg(mal, nummer);
	const float* h = &stand[18 * 12];
	for (Opvarende& o : wie) o.zichtbaar = &o == &wie[0];
	wie[0].lijf->zit(stand, blik[0].volg(dt, g, {h[6], h[7], h[8]}, 0.0, true, static_cast<uint32_t>(nummer + 777)));
}

}  // namespace vletspel
