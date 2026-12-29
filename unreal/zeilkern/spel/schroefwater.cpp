// Hoe hard een schroef het water wegslaat, en de pakketjes water die hij achterlaat. Tekenen staat in schroefkaart.cpp.
#include "schroefwater.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr double PI = 3.14159265358979, RHO = 1000.0;
constexpr double ELKE = 0.12, DUUR = 15.0, SPRONG = 12.0;      // s tussen twee pakketjes, s dat je ze ziet, en m in een beeld: dan is de boot verplaatst
constexpr double WATT = 18640.0 * 0.55, STUW = 1350.0, ACHTERUIT = 0.35;      // 25 pk met schroefrendement, de trekkracht die daarbij hoort (RibPhysics)
const SchroefSoort SOORTEN[] = {
	{"rib", 0.28, 0.30, 0.70, 1350.0, 1.0, 5.0, 0.08},
	{"baldur", 0.28, 0.38, 0.75, 1350.0, 1.0, 5.0, 0.08},
	{"whaly", 0.23, 0.32, 0.80, 900.0, 1.0, 5.0, 0.08},
	{"animal", 0.28, 0.36, 0.72, 1350.0, 1.0, 5.0, 0.08},
	{"jeugd", 0.20, 0.18, 0.90, 390.0, 1.0, 5.0, 0.06},
	{"thor", 0.507, 0.42, 1.15, 4600.0, 0.85, 5.5, 0.35},      // een grote, trage schroef diep onder water slaat minder lucht in
	{"aphrodite", 0.40, 0.36, 1.05, 2700.0, 0.85, 5.5, 0.30},
	{"avontuur", 0.75, 0.60, 2.00, 6400.0, 0.75, 6.0, 0.70},
};
}  // namespace

const SchroefSoort* schroefsoort(const std::string& boot) {
	for (const SchroefSoort& s : SOORTEN) if (boot == s.boot) return &s;
	return nullptr;
}

double kracht_buitenboord(const SchroefSoort& s, double gas, double vaart) {
	if (gas <= 0.0) return gas * s.vol * ACHTERUIT;
	return gas * std::fmin(s.vol, WATT * s.vol / STUW / std::fmax(std::fabs(vaart), 0.5));
}

double kracht_schip(double hendel, double neutraal, double n, double va, double d, double kt0, double j_t) {
	if (std::fabs(hendel) < neutraal || n < 0.05) return 0.0;
	const double kant = hendel > 0.0 ? 1.0 : -1.0, j = va / (n * d) * kant;
	const double kt = j >= 0.0 ? kt0 * (1.0 - j / j_t) : kt0 * (1.0 - 0.4 * j);
	return kant * std::fmax(kt, 0.0) * RHO * n * n * std::pow(d, 4.0);
}

/// Impulstheorie: hoeveel sneller gaat het water door deze kracht. Daarom spuit een stilliggende boot het water ver weg.
Straal straal(const SchroefSoort& s, double x, double z, double kracht, double rx, double rz, double vaart) {
	Straal q;
	q.x = x;
	q.z = z;
	const double k = std::fabs(kracht), u = kracht >= 0.0 ? std::fmax(vaart, 0.0) : 0.0;
	const double v = std::sqrt(u * u + 2.0 * k / (RHO * PI * 0.25 * s.d * s.d)) - u;
	const double l = std::fmax(std::hypot(rx, rz), 1e-9), weg = kracht > 0.0 ? -v : kracht < 0.0 ? v : 0.0;
	q.vx = rx / l * weg;
	q.vz = rz / l * weg;
	// bij vaart neemt de stuwkracht af maar draait de schroef even hard: het vermogen telt mee
	q.glad = std::sqrt(std::clamp(std::fmax(k / s.vol, k * std::fabs(vaart) / (s.vol * 6.0)), 0.0, 1.0));
	q.wit = std::clamp(q.glad * s.wit, 0.0, 1.0);
	q.terug = kracht < 0.0;
	return q;
}

Schroefwater::Schroefwater() : uit(static_cast<size_t>(N) * N * 4, 0) { wis(); }

void Schroefwater::wis() {
	for (Rij& r : rij) {
		r = Rij();
		r.ring.assign(PAKJES, Pakje{});
	}
}

/// Het nieuwste pakketje is de schroef zelf en beweegt mee; elke ELKE s blijft er een liggen.
void Schroefwater::volg(int boot, const SchroefSoort& s, const Straal& q, double dt) {
	if (boot < 0 || boot >= BOTEN) return;
	Rij& r = rij[boot];
	const bool bezig = q.wit > 0.02 || q.glad > 0.02;
	if (r.leeg && !bezig) return;
	double stap = r.leeg ? 0.0 : std::hypot(q.x - r.vorig_x, q.z - r.vorig_z);
	if (r.leeg || stap > SPRONG) {
		r = Rij();
		r.ring.assign(PAKJES, Pakje{});
		r.leeg = false;
		r.laatst = klok;
		stap = 0.0;
	}
	r.soort = s;
	r.vorig_x = q.x;
	r.vorig_z = q.z;
	r.meters += stap + std::hypot(q.vx, q.vz) * dt * 0.5;
	r.sinds += dt;
	if (r.sinds >= ELKE) {
		r.sinds = std::fmod(r.sinds, ELKE);
		r.kop = (r.kop + PAKJES - 1) % PAKJES;
	}
	if (bezig) r.laatst = klok;
	// gedempt: een golf onder de schroef geeft geen gat of knik in het spoor
	const double f = 1.0 - std::exp(-dt / 0.25);
	r.wit += (q.wit - r.wit) * f;
	r.glad += (q.glad - r.glad) * f;
	r.vx += (q.vx - r.vx) * f;
	r.vz += (q.vz - r.vz) * f;
	r.ring[static_cast<size_t>(r.kop)] = {q.x, q.z, klok, r.vx, r.vz, r.wit, r.glad, r.meters, q.terug, true};
}

void Schroefwater::verder(double dt) {
	klok += dt;
	for (Rij& r : rij) if (!r.leeg && klok - r.laatst > DUUR) r = Rij();
	for (Rij& r : rij) if (r.ring.empty()) r.ring.assign(PAKJES, Pakje{});
}

}  // namespace vletspel
