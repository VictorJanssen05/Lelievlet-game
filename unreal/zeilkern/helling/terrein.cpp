// Muren, vloer en deuropening rond de helling en de botenloods, met dezelfde maten als MaasgroepSite.
#include "terrein.h"

#include "balkon.h"

#include <algorithm>

namespace helling {

namespace {
constexpr double A0 = -34.0, A1 = 44.0, D0 = -52.0;       // rand van het terrein
constexpr double DREMPEL = 0.30;                          // m voor de deur
constexpr double LIJF = 0.28;                             // m om iemand heen, zoals in de loopkaart
constexpr double PI = 3.14159265358979323846;
const Lijn DEUR = {LOODS_A1, DEUR_D0, LOODS_A1, DEUR_D1, 0.1};
}

const Stand LOODS_PLEK[PLEKKEN] = {{4.0, -16.1, 0.0}, {9.6, -12.4, -PI * 0.5}, {11.0, -16.6, 0.0}};

double tot_lijn(const Plek& p, const Lijn& l) {
	const double a = l.a2 - l.a1, d = l.d2 - l.d1;
	const double t = std::clamp(((p.a - l.a1) * a + (p.d - l.d1) * d) / std::fmax(a * a + d * d, 1e-6), 0.0, 1.0);
	return std::hypot(p.a - l.a1 - a * t, p.d - l.d1 - d * t);
}

double slip_h(double d) { return KADE - SLIP_STEIL * std::clamp(d - GEUL_D0, 0.0, SLIP_EIND - GEUL_D0); }

void Terrein::naar_kaart(const Plek& p, double& x, double& z) const {
	x = nul[0] + langs[0] * p.a + uit[0] * p.d;
	z = nul[1] + langs[1] * p.a + uit[1] * p.d;
}

Plek Terrein::naar_terrein(double x, double z) const {
	x -= nul[0];
	z -= nul[1];
	return {x * langs[0] + z * langs[1], x * uit[0] + z * uit[1]};
}

double Terrein::koers(double da, double dd) const { return std::atan2(langs[0] * da + uit[0] * dd, -(langs[1] * da + uit[1] * dd)); }

bool Terrein::geblokt(const Plek& p, double ruim) const {
	if (p.a < A0 - 2.0 || p.a > A1 + 2.0 || p.d < D0 - 2.0 || p.d > 1.0) return false;
	for (const Vak& v : VAKKEN) if (p.a > v.a0 - ruim && p.a < v.a1 + ruim && p.d > v.d0 - ruim && p.d < v.d1 + ruim) return true;
	for (const Lijn& l : MUREN) if (tot_lijn(p, l) < ruim + l.r) return true;
	for (const Lijn& l : los) if (tot_lijn(p, l) < ruim + l.r) return true;
	return !deur_open && tot_lijn(p, DEUR) < ruim + DEUR.r;
}

static bool op_terrein(const Plek& p) { return p.a >= A0 && p.a <= A1 && p.d >= D0 && p.d <= 0.0; }

bool Terrein::kade(const Plek& p) const { return op_terrein(p) && !(p.a >= GEUL_A0 && p.a <= GEUL_A1 && p.d >= GEUL_D0); }

bool Terrein::vloer(const Plek& p) const {
	if (op_terrein(p)) return kade(p);
	double x = 0.0, z = 0.0;
	naar_kaart(p, x, z);
	return kaart != nullptr && !kaart->op(x, z).water;
}

bool Terrein::geul(double x, double z) const {
	const Plek p = naar_terrein(x, z);
	return p.a > GEUL_A0 && p.a < GEUL_A1 && p.d > GEUL_D0 && p.d < 4.0;
}

double Terrein::hoogte(const Plek& p) const {
	const double buiten = std::max({LOODS_A0 - p.a, p.a - LOODS_A1, LOODS_D0 - p.d, p.d - LOODS_D1, 0.0});      // over de drempel is een stapje, geen sprong
	return KADE + LOODS_VLOER * std::max(0.0, 1.0 - buiten / DREMPEL);
}

int Terrein::muur(double x, double z) const {
	const Plek p = naar_terrein(x, z);
	if (p.a < 0.0 || p.a > 30.0 || p.d < -30.0 || p.d > 1.0) return -1;
	for (const Lijn& l : los) if (tot_lijn(p, l) < LIJF + l.r) return 1;
	if (Balkon::open(p) || (boven && Balkon::open_boven(p))) return 0;
	// de kaart heeft vakjes van 25 cm: ook wie net naast de open deur in zo'n vakje valt, mag erdoor
	return deur_open && tot_lijn(p, DEUR) < LIJF + DEUR.r + 0.2 ? (geblokt(p, LIJF) ? 1 : 0) : -1;
}

}  // namespace helling
