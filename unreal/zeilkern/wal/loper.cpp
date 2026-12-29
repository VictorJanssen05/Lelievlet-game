// Waar je na een beeld lopen, springen of zwemmen bent. Zelfde getallen als scripts/player/walker.gd.
#include "loper.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr double LOOP = 2.4, REN = 6.4, ZWEM = 1.8;      // m/s
constexpr double BUK = 0.5, BUK_ZAK = 0.82;              // gebukt loop je half zo snel; m dat je ogen zakken
constexpr double DRAAI = 6.0, DRAAI_OP = 40.0;           // rad/s en rad/s2
constexpr double TREDE = 0.55, AFSTAP = 0.35;            // m: hoger moet je springen, verder omlaag val je
constexpr double SPRONG = 4.0, LIJF = 0.25;              // m/s omhoog; m om je heen in het water
constexpr double AF_VAART = 1.5, AF_OMHOOG = 1.2;         // m/s opzij en omhoog als je van een varende boot springt
constexpr double DIEP = 0.3;                             // m die je voeten bij het zwemmen onder het water zitten (het model ligt goed)

double naar_toe(double van, double doel, double stap) { return van < doel ? std::fmin(doel, van + stap) : std::fmax(doel, van - stap); }
double zacht(double a, double b, double w) {
	const double t = std::clamp((w - a) / (b - a), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}
}

void Loper::zet(const Loopkaart& kaart, double px, double pz, double naar, double water) {
	x = px;
	z = pz;
	koers = naar;
	vaart = val = draai = land_t = buk = 0.0;
	lucht = false;
	const Grond g = kaart.op(x, z);
	zwemt = g.water;
	y = zwemt ? water - DIEP : g.hoogte;
}

void Loper::spring_af(double px, double py, double pz, double naar) {
	x = px;
	y = py;
	z = pz;
	koers = naar;
	draai = land_t = buk = 0.0;
	vaart = AF_VAART;
	val = AF_OMHOOG;
	lucht = true;
	zwemt = op_dek = false;
}

void Loper::uit_rompen(double& px, double& pz, const std::vector<Romp>& rompen) const {
	for (int n = 0; n < 4; n++) {
		bool vrij = true;
		for (const Romp& c : rompen) {
			const double dx = c.bx - c.ax, dz = c.bz - c.az, l2 = dx * dx + dz * dz;
			const double t = l2 > 0.0 ? std::clamp(((px - c.ax) * dx + (pz - c.az) * dz) / l2, 0.0, 1.0) : 0.0;
			const double ox = c.ax + dx * t, oz = c.az + dz * t, wx = px - ox, wz = pz - oz, l = std::hypot(wx, wz), r = c.r + LIJF;
			if (l >= r - 1e-6) continue;
			vrij = false;
			const double lang = std::sqrt(l2);
			const double nx = l > 0.01 ? wx / l : lang > 0.0 ? dz / lang : 1.0, nz = l > 0.01 ? wz / l : lang > 0.0 ? -dx / lang : 0.0;
			px = ox + nx * r;
			pz = oz + nz * r;
		}
		if (vrij) return;
	}
}

void Loper::stap(double dt, const LoopInvoer& in, const Loopkaart& kaart, const std::function<double(double, double)>& water, const std::vector<Romp>& rompen, const Dek* dek) {
	const auto grond = [&](double gx, double gz) {      // het dek van een schip gaat voor
		const double h = dek ? dek->vloer(gx, gz, y, zwemt) : NAN;
		return std::isnan(h) ? kaart.op(gx, gz) : Grond{h, false};
	};
	if (in.springen && !lucht && !zwemt) {
		val = SPRONG;
		lucht = true;
	}
	const bool bukt = in.bukken && !zwemt && !lucht;
	buk = naar_toe(buk, bukt ? 1.0 : 0.0, dt * 5.0);
	const double fx = -std::cos(in.kijk), fz = std::sin(in.kijk);
	const double dx = fx * in.vooruit - fz * in.opzij, dz = fz * in.vooruit + fx * in.opzij;
	const double kracht = std::fmin(1.0, std::hypot(dx, dz));
	double wil = kracht * (zwemt ? ZWEM : (in.rennen && !bukt ? REN : LOOP) * (1.0 + (BUK - 1.0) * buk));
	double af = 0.0;      // hoever je nog moet draaien
	if (kracht > 0.05) {
		af = std::remainder(std::atan2(dx, -dz) - koers, 2.0 * 3.14159265358979323846);
		wil *= 1.0 - 0.88 * zacht(0.3, 1.5, std::fabs(af));      // een scherpe bocht maak je bijna op de plaats
	}
	draai = naar_toe(draai, std::clamp(af * 8.0, -DRAAI, DRAAI), dt * DRAAI_OP);
	koers += draai * dt;
	vaart += (wil - vaart) * std::fmin(1.0, dt * (wil > vaart ? 6.0 : 9.0));
	const double grens = Loopkaart::buiten(x, z) ? 1e9 : Loopkaart::RAND;      // buiten de kaart houdt de rand van de vakjes je tegen
	double nx = std::clamp(x + std::sin(koers) * vaart * dt, -grens, grens);
	double nz = std::clamp(z - std::cos(koers) * vaart * dt, -grens, grens);
	if (kaart.houdt_tegen(nx, nz) && !kaart.houdt_tegen(x, z)) {      // langs de muur schuiven
		if (!kaart.houdt_tegen(nx, z)) nz = z;
		else if (!kaart.houdt_tegen(x, nz)) nx = x;
		else {
			nx = x;
			nz = z;
		}
		vaart *= 0.85;
	}
	if (dek && !dek->loop(x, y, z, nx, nz, zwemt)) vaart *= 0.85;
	if (zwemt || lucht || grond(nx, nz).water) {      // om de boten heen, ook als je van de steiger stapt
		double ox = nx, oz = nz;
		uit_rompen(ox, oz, rompen);
		if (!kaart.houdt_tegen(ox, oz)) {
			nx = ox;
			nz = oz;
		}
	}
	if (grond(nx, nz).hoogte - y > TREDE && !zwemt && !lucht) vaart *= 0.3;
	else {
		x = nx;
		z = nz;
	}
	const Grond hier = grond(x, z);
	op_dek = dek && !std::isnan(dek->vloer(x, z, y, zwemt));
	const double wh = water(x, z);
	const bool sprong = lucht;
	if (lucht) {
		val -= 9.81 * dt;
		y += val * dt;
		if (hier.water ? y <= wh - DIEP : y <= hier.hoogte) {
			if (!hier.water) y = hier.hoogte;
			lucht = false;
			val = 0.0;
		}
	} else if (hier.water) {
		if (!zwemt && y > wh + 0.2) lucht = true;      // van de rand gestapt
		else {
			zwemt = true;
			y += (wh - DIEP - y) * std::fmin(1.0, dt * 6.0);
		}
	} else if (y - hier.hoogte > AFSTAP && !zwemt) lucht = true;
	else {
		zwemt = false;
		y += (hier.hoogte - y) * std::fmin(1.0, dt * 14.0);
	}
	if (sprong && !lucht && !hier.water) land_t = 0.22;
	else land_t = std::fmax(0.0, land_t - dt);
}

LijfStand Loper::stand() const {
	return {land_t > 0.0 ? LijfStand::LANDEN : lucht ? LijfStand::SPRONG : zwemt ? LijfStand::ZWEM : LijfStand::GANG, vaart, zacht(0.0, 1.0, buk)};
}

double Loper::zak() const { return BUK_ZAK * zacht(0.0, 1.0, buk); }

}  // namespace vletspel
