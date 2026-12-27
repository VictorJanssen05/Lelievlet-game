// Kracht op één zeil, zwaard, roer of stuk romp, voor de lichte berekening (scripts/physics4/p4_foil.gd en p4_math.gd).
// Assen: x naar de boeg, y naar stuurboord, z omlaag. phi > 0 = stuurboord omlaag.
#pragma once
#include "../bron/gd.h"

namespace boten {

using namespace zeil;

enum Soort { GROOTZEIL, FOK, ZWAARD, ROER, ROMP };

/// Lineair in een tabel [x, y], aan de randen vast.
template <int N> double uit_tabel(const double (&t)[N][2], double x) {
	if (x <= t[0][0]) return t[0][1];
	if (x >= t[N - 1][0]) return t[N - 1][1];
	int i = 0;
	while (i < N - 2 && x > t[i + 1][0]) i++;
	return t[i][1] + (t[i + 1][1] - t[i][1]) * (x - t[i][0]) / (t[i + 1][0] - t[i][0]);
}
inline double hoek(double a) { return std::atan2(std::sin(a), std::cos(a)); }
/// Vloeiend van 0 naar 1; van > naar geeft een dalende lijn.
inline double glijdend(double van, double naar, double x) {
	const double t = clampf((x - van) / (naar - van), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}
inline Vector2 naar_boot(double x, double y, double psi) { return Vector2(x * std::cos(psi) + y * std::sin(psi), -x * std::sin(psi) + y * std::cos(psi)); }
inline Vector2 naar_wereld(double x, double y, double psi) { return Vector2(x * std::cos(psi) - y * std::sin(psi), x * std::sin(psi) + y * std::cos(psi)); }
inline Vector3 rechtop(const Vector3& b, double phi) { return Vector3(b.x, b.y * std::cos(phi) - b.z * std::sin(phi), b.y * std::sin(phi) + b.z * std::cos(phi)); }
inline Vector3 mee_hellen(const Vector3& v, double phi) { return Vector3(v.x, v.y * std::cos(phi) + v.z * std::sin(phi), -v.y * std::sin(phi) + v.z * std::cos(phi)); }

struct Vaart { double u = 0.0, v = 0.0, p = 0.0, r = 0.0, phi = 0.0; };

struct Profiel {
	Soort soort;
	Vector3 draaipunt;
	double stand = 0.0;                        // rad, 0 = recht naar achteren
	double drukpunt = 0.0, koorde = 0.0;       // m
	double vlak = 0.0, dichtheid = 1000.0;
	double slank = 1.0;                        // zwaard en roer: hoogte gedeeld door breedte
	double draai = 0.0, sterker = 1.0;         // wat het andere zeil met de wind doet
};

struct Kracht {
	Vector3 f, plek, stroom;                   // in de rechte assen; stroom in de hellende
	double k = 0.0, n = 0.0, aanval = 0.0, cl = 0.0, druk = 0.0, moment = 0.0;
};

/// stroom = snelheid van de lucht of het water; eigen = snelheid van dit punt, als die anders is dan de boot geeft.
Kracht kracht_op(const Profiel& p, const Vaart& st, const Vector3& stroom, const Vector3* eigen = nullptr);

}  // namespace boten
