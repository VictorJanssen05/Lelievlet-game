// Lopen op het balkon en de wenteltrap. Hoeken op de trap: 0 is naar het water, en hij draait via het zuidwesten langs de muur omhoog.
#include "balkon.h"

#include <algorithm>
#include <cmath>

namespace helling {

namespace {
constexpr double PI = 3.14159265358979323846;
constexpr double TOP = 225.0;                       // graden: hier begint het bordes
constexpr int TREDEN = 13;
constexpr double RAND_D = -8.65, RAND_A0 = 4.12, RAND_A1 = 11.48;      // de reling aan het water, en die aan de korte kanten
constexpr double GEVEL = -11.0, KOP = -9.5, NIS_A0 = 4.6, NIS_A1 = 11.0;      // de pui, en de betonnen muren ernaast
constexpr double LIJF = 0.22, SMAL = 0.16;          // m om je heen; op de trap en het bordes draai je je een beetje
constexpr double BINNEN = 0.28, BUITEN = 0.74, MIDDEN = 0.58;      // m van de spil waar je kunt staan, en waar je loopt
constexpr double TAFEL_A = 0.60, TAFEL_D = 0.38;    // halve maten, met de handvatten van de manden
constexpr double RUIM = 1.6;                        // m om het balkon heen
constexpr double OPSTAP = 0.62;                     // m
constexpr double RUSTIG = 0.40, SNEL = 0.75;        // deel van gewoon lopen

struct Pool { double r, h; };                       // m van de spil, en graden 0 tot 360
Pool pool(const Plek& p) {
	const double x = p.d - Balkon::SPIL_D, z = p.a - Balkon::SPIL_A;
	const double h = std::atan2(z, x) * 180.0 / PI;
	return {std::hypot(x, z), h < 0.0 ? h + 360.0 : h};
}
double trede(double hoek) { return Balkon::DEK / (TREDEN + 1) * (std::floor(hoek / (TOP / TREDEN)) + 1.0); }
/// De driehoek tussen de spil, de muur en het balkon.
bool bordes(const Plek& p) { return p.a > RAND_A1 && p.a < Balkon::SPIL_A && p.d > KOP && p.d < Balkon::SPIL_D && pool(p).h > TOP; }
bool dek(const Plek& p) { return p.a > RAND_A0 && p.a <= RAND_A1 && p.d < RAND_D + 0.05 && p.d > (p.a > NIS_A0 && p.a < NIS_A1 ? GEVEL : KOP); }
}

bool Balkon::open(const Plek& p) { return p.a > 11.55 && p.a < 13.6 && p.d > -9.25 && p.d < (p.a < 12.1 ? -7.0 : -7.4); }

bool Balkon::open_boven(const Plek& p) { return p.a > RAND_A0 - 0.3 && p.a < SPIL_A + 0.3 && p.d > GEVEL - 0.3 && p.d < RAND_D + 0.6; }

bool Balkon::gevel(double x, double z) const {
	const Plek p = t ? t->naar_terrein(x, z) : Plek{0.0, 9.0};
	return p.d < (p.a > NIS_A0 && p.a < NIS_A1 ? GEVEL : KOP);
}

bool Balkon::bij(double x, double z) const {
	if (!t) return false;
	const Plek p = t->naar_terrein(x, z);
	return p.a > RAND_A0 - RUIM && p.a < SPIL_A + STRAAL + RUIM && p.d > GEVEL && p.d < SPIL_D + STRAAL + RUIM;
}

double Balkon::vloer(double x, double z, double y, bool zwemt) const {
	if (!t || zwemt) return NAN;
	const Plek p = t->naar_terrein(x, z);
	const double hier = y - KADE;
	if (dek(p) || bordes(p)) return hier > DEK - OPSTAP ? KADE + DEK : NAN;
	const Pool q = pool(p);
	if (q.r > STRAAL || q.h >= TOP) return NAN;
	const double h = trede(q.h);
	return hier > h - OPSTAP ? KADE + h : NAN;
}

/// Kun je hier staan met je voeten op y (m boven de tegels)?
bool Balkon::mag(const Plek& p, double y, double speling) const {
	const double lijf = LIJF - speling, smal = SMAL - speling, binnen = BINNEN - speling, buiten = BUITEN + speling;
	const Pool q = pool(p);
	if (y > DEK - OPSTAP) {
		if (p.a > RAND_A1 - lijf && p.a < SPIL_A && q.h > TOP - 1.0 && q.h < 300.0) return p.d > KOP + smal && p.d < SPIL_D - smal && q.r > binnen;      // van het bordes naar het balkon
		if (dek(p)) {
			const bool nis = p.a > NIS_A0 + lijf && p.a < NIS_A1 - lijf;
			if (p.a < RAND_A0 + lijf || p.d > RAND_D - lijf || p.d < (nis ? GEVEL : KOP) + lijf) return false;
			return std::fabs(p.a - PAN_A) > TAFEL_A + lijf || std::fabs(p.d - PAN_D) > TAFEL_D + lijf;
		}
	}
	if (q.r > STRAAL + lijf) return y < DEK - OPSTAP;
	if (q.h < TOP) return q.r > binnen && q.r < buiten ? std::fabs(trede(q.h) - y) < OPSTAP : q.h < 12.0 && q.r >= buiten && y < OPSTAP;      // opstappen kan ook van voren
	return q.h > 285.0 && q.r > binnen && y < 1.0;      // op de grond, voor de eerste trede
}

bool Balkon::loop(double px, double y, double pz, double& x, double& z, bool zwemt) const {
	if (!t || zwemt || !bij(x, z)) return true;
	const Plek van = t->naar_terrein(px, pz), naar = t->naar_terrein(x, z);
	const double h = y - KADE;
	if (mag(naar, h) || !mag(van, h, 0.03)) return true;      // sta je er al in, dan kun je er altijd uit
	Plek beste = van;
	double ver = 0.0;
	const double da = naar.a - van.a, dd = naar.d - van.d, stap = std::hypot(da, dd);
	for (int i = -8; i <= 8; i++) {      // langs de reling schuiven: de richting die het verst komt
		const double hoek = i * PI / 18.0, c = std::cos(hoek), s = std::sin(hoek);
		const Plek p{van.a + (da * c - dd * s) * c, van.d + (da * s + dd * c) * c};
		if (c * stap > ver && mag(p, h)) {
			ver = c * stap;
			beste = p;
		}
	}
	t->naar_kaart(beste, x, z);
	return false;
}

bool Balkon::erop(double x, double y, double z) const { return !std::isnan(vloer(x, z, y, false)) && y > KADE + 0.1; }

double Balkon::tot_pan(double x, double y, double z) const {
	if (!t || y < KADE + DEK - OPSTAP) return 1e9;
	const Plek p = t->naar_terrein(x, z);
	return dek(p) ? std::hypot(std::fmax(0.0, std::fabs(p.a - PAN_A) - 0.3), p.d - PAN_D) : 1e9;
}

vletspel::LoopInvoer Balkon::langs(const vletspel::LoopInvoer& in, double x, double y, double z) {
	const double kracht = std::hypot(in.vooruit, in.opzij);
	const Plek p = t ? t->naar_terrein(x, z) : Plek();
	const Pool q = pool(p);
	const bool trap = t && bij(x, z) && !std::isnan(vloer(x, z, y, false)) && (bordes(p) || (q.r <= STRAAL && q.h < TOP));
	const bool eraf = t && kant > 0 && dek(p) && p.a > NIS_A1 - 0.1 && erop(x, y, z);      // nog door het smalle stuk
	const double fx = -std::cos(in.kijk), fz = std::sin(in.kijk);      // zoals in wal/loper.cpp
	const double wx = fx * in.vooruit - fz * in.opzij, wz = fz * in.vooruit + fx * in.opzij, wijst = std::atan2(in.opzij, in.vooruit);
	const double wa = t ? wx * t->langs[0] + wz * t->langs[1] : 0.0, wd = t ? wx * t->uit[0] + wz * t->uit[1] : 0.0;
	const bool ingang = t && y < KADE + 0.1 && q.r < STRAAL + 0.35 && q.h > 285.0;      // op de grond, voor de eerste trede: wie naar de trap loopt, gaat hem op
	if (ingang && kant == 0 && wa * (SPIL_A - p.a) + wd * (SPIL_D - p.d) > 0.6 * kracht * q.r) {
		kant = 1;
		stick = wijst;
	}
	if (kracht < 0.1 || (!trap && !eraf && !(ingang && kant > 0))) {
		kant = 0;
		return in;
	}
	if (kant == 0 || std::fabs(std::remainder(wijst - stick, 2.0 * PI)) > 1.7) {
		const double h = q.h * PI / 180.0;
		const double op = (bordes(p) ? -wa : wa * std::cos(h) - wd * std::sin(h)) / kracht;
		kant = std::fabs(op) > 0.25 ? (op > 0.0 ? 1 : -1) : in.vooruit >= 0.0 ? 1 : -1;
		stick = wijst;
	}
	Plek doel{10.7, -9.05};      // het balkon op
	if (kant < 0 || ingang || q.h + 24.0 < TOP) {
		const double nu = ingang ? q.h - 360.0 : q.h > TOP ? TOP : q.h, h = (nu + kant * 24.0) * PI / 180.0, r = kant < 0 && nu < 24.0 ? 1.1 : MIDDEN;
		doel = {SPIL_A + std::sin(h) * r, SPIL_D + std::cos(h) * r};
	} else if (!dek(p) && p.a > RAND_A1 + 0.1) doel = {RAND_A1, -9.05};
	double dx = 0.0, dz = 0.0;
	t->naar_kaart(doel, dx, dz);
	dx -= x;
	dz -= z;
	vletspel::LoopInvoer uit = in;
	uit.kijk = std::atan2(dz, -dx);
	uit.vooruit = std::fmin(1.0, kracht) * (in.rennen ? SNEL : RUSTIG);
	uit.opzij = 0.0;
	uit.rennen = uit.springen = uit.bukken = false;
	return uit;
}

}  // namespace helling
