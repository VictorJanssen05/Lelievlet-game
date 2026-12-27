// Uitleg staat in avontuurdek.h. De maten van de romp komen uit scripts/render/avontuur_builder.gd, die van de stuurhut uit avontuur_stuurhut.gd.
#include "avontuurdek.h"

#include <cmath>
#include <limits>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double NIETS = std::numeric_limits<double>::quiet_NaN();
constexpr double MUUR = 9.0;                                             // hoogte die "muur" betekent
// Alle maten hieronder zijn die uit Godot. Het schip zelf is op zijn echte maat (gereedschap/avontuur_maat.py): deel de plek eerst door MAAT_X en MAAT_Z.
constexpr double MAAT_X = Avontuurdek::MAAT_X, MAAT_Z = Avontuurdek::MAAT_Z;
constexpr double LANG = 25.0, BREED = 4.6;                               // m, over de reling
constexpr double HUT_ACHTER = -7.75, HUT_VOOR = -5.35, HUT_B = 1.28, HUT_VLOER = 1.14, RAAM_Y = 2.02;
constexpr double DEUR_X[2] = {-6.72, -5.95}, DEUR_R = 1.0, DEUR_S = 1.1;      // m, m van het midden van de deur, en hoe snel hij opengaat (per s)
constexpr double PLANK_X[2] = {-6.62, -6.05}, PLANK_L = 0.95 / MAAT_Z;            // m: hij ligt aan stuurboord en steekt zo ver buiten de romp
constexpr double LIJF = 0.2, RAND = 0.03;                                // m: zo dicht kom je bij een wand, en er schuin langs lopend
constexpr double WIEL_R = 0.65, BOLDER_R = 0.9;                          // m

/// s: 0 = achter, 1 = boeg.
double s_van(double x) { return clampf((x + LANG * 0.5) / LANG, 0.0, 1.0); }

/// Halve breedte aan de reling.
double breed(double s) {
	constexpr double KOP = 0.112, KONT = 0.105;
	double f = 1.0 - 0.05 * smoothstep(0.66, 1.0 - KOP, s) - 0.05 * smoothstep(0.34, KONT, s);
	const double t = maxf((s - 1.0 + KOP) / KOP, (KONT - s) / KONT);
	if (t > 0.0) f *= std::pow(maxf(1.0 - std::pow(t, 2.15), 0.0), 0.47);
	return maxf(BREED * 0.5 * f, 0.05);
}
double reling(double s) { return 0.98 + 1.36 * std::pow(maxf(s - 0.38, 0.0) / 0.62, 2.1) + 0.50 * std::pow(maxf(0.35 - s, 0.0) / 0.35, 2.0); }
double dek(double s) { return reling(s) - 0.20 - 0.28 * smoothstep(0.76, 0.95, s); }
bool in_de_hut(double x, double z) { return x > HUT_ACHTER && x < HUT_VOOR && absf(z) < HUT_B; }
bool binnen_reling(double x, double z) { return absf(x) < LANG * 0.5 && absf(z) < breed(s_van(x)) - 0.11; }
}  // namespace

Avontuurdek::Avontuurdek(double steiger_) : steiger(steiger_) { stuurplek = Vector3(-6.62 * MAAT_X, HUT_VLOER, 0.0); }

void Avontuurdek::verder(double dt) {
	for (int k = 0; k < 2; k++) {
		const bool open = aan_boord && std::hypot(lok.x / MAAT_X - (DEUR_X[0] + DEUR_X[1]) * 0.5, lok.z / MAAT_Z - (k == 0 ? -HUT_B : HUT_B)) < DEUR_R;
		deur[k] = move_toward(deur[k], open ? 1.0 : 0.0, dt * DEUR_S);
	}
}

double Avontuurdek::top(double x, double z) const { return hoogte(x / MAAT_X, z / MAAT_Z); }

double Avontuurdek::hoogte(double x, double z) const {
	if (absf(x) > LANG * 0.5) return NIETS;
	const double s = s_van(x), rand = breed(s), az = absf(z);
	if (plank && x > PLANK_X[0] && x < PLANK_X[1] && z > rand - 0.05 && z < rand + PLANK_L)
		return lerpf(reling(s) + 0.03, steiger + 0.03 - nul.y, clampf((z - rand) / PLANK_L, 0.0, 1.0));
	if (az > rand) return NIETS;
	if (az > rand - 0.11) return reling(s) + 0.03;          // de reling: je stapt eroverheen
	if (in_de_hut(x, z)) return in_hut(x, z);
	// lange roef en roef achter: te hoog om op te stappen
	if (x > -4.6 && x < 7.0 && az < 1.78) return 1.98 + 0.09 * (1.0 - std::pow(z / 1.78, 2.0));
	if (x > -11.45 && x < HUT_ACHTER) {
		const double f = clampf((HUT_ACHTER - x) / 3.7, 0.0, 1.0);
		if (az < 1.66 * std::pow(maxf(1.0 - std::pow(f, 5.5), 0.0), 0.42) + 0.04) return 2.23;
	}
	// rode beugel voor de hut, uitlaat, mast, luik en ankerlier
	if (absf(x - (HUT_VOOR + 0.42)) < 0.06 && z > -1.48 && z < 1.21) return 2.0;
	if (absf(x - (HUT_VOOR + 0.34)) < 0.14 && z > 1.22 && z < 1.72) return MUUR;
	if (std::hypot(x - 7.13, z) < 0.16) return MUUR;
	if (x > 8.18 && x < 9.30 && az < 0.58) return dek(s_van(8.74)) + 0.11;
	if (x > 10.85 && x < 11.72 && az > 0.65 && az < 1.45) return dek(s) + 0.09;
	if (x > 11.20 && x < 12.15 && az < 0.52) return dek(s) + 0.65;
	return dek(s);
}

/// Vloer, wanden met de deuren, stuurstand, lessenaar en het kastje met de marifoons.
double Avontuurdek::in_hut(double x, double z) const {
	const double muur = hut < 0.99 ? MUUR : RAAM_Y, az = absf(z);
	if (az > HUT_B - 0.06) return x > DEUR_X[0] + 0.04 && x < DEUR_X[1] - 0.04 && deur[z < 0.0 ? 0 : 1] > 0.85 ? HUT_VLOER + 0.04 : muur;
	if (x < HUT_ACHTER + 0.06 || x > HUT_VOOR - 0.06) return muur;
	if (x > -5.97 && z > -0.64 && z < 0.32) return MUUR;                 // stuurstand
	if (x > -5.95 && z > 0.46) return MUUR;                              // lessenaar met de meters
	if (x > -6.22 && x < -5.97 && az < 0.52) return MUUR;                // het stuurwiel
	if (x > -7.68 && x < -6.80 && z < -HUT_B + 0.50) return MUUR;        // marifoons
	return HUT_VLOER;
}

double Avontuurdek::sta(double x, double z, double voet, double stap) const {
	const double h = top(x, z);
	return std::isnan(h) || h > voet + stap ? NIETS : h;
}

/// Niet door de romp, de reling op van onder water, wanden, roefen of de stuurstand. Overboord alleen met een sprong of over de loopplank.
bool Avontuurdek::mag(const Vector3& van_, const Vector3& naar_, bool zwemt) const {
	const Vector3 van(van_.x / MAAT_X, van_.y, van_.z / MAAT_Z), naar(naar_.x / MAAT_X, naar_.y, naar_.z / MAAT_Z);
	const double stap = zwemt ? TREDE_ZWEM : TREDE, dx = naar.x - van.x, dz = naar.z - van.z, ver = std::hypot(dx, dz);
	const double vx = ver > 1e-5 ? dx / ver * LIJF : 0.0, vz = ver > 1e-5 ? dz / ver * LIJF : 0.0;
	const bool op_dek = binnen_reling(van.x, van.z);
	// schuin langs een wand kijkt de tweede plek er bijna langs: blijf er ook dwars een klein stukje vanaf
	const double plekken[3][2] = {{naar.x, naar.z}, {naar.x + vx, naar.z + vz}, {naar.x + (absf(dx) > 1e-4 ? signf(dx) : 0.0) * RAND, naar.z + (absf(dz) > 1e-4 ? signf(dz) : 0.0) * RAND}};
	for (const auto& q : plekken) {
		const double h = hoogte(q[0], q[1]);
		if (h > van.y + stap) return false;
		const bool bij_plank = plank && q[0] > PLANK_X[0] + 0.05 && q[0] < PLANK_X[1] - 0.05 && q[1] > 0.0;
		if (op_dek && !binnen_reling(q[0], q[1]) && !bij_plank && van.y < h + 0.3) return false;
	}
	return true;
}

/// De loopplank zelf hoort bij de steiger.
bool Avontuurdek::hoort_erbij(const Vector3& l) const { return absf(l.z) <= breed(s_van(l.x / MAAT_X)) * MAAT_Z; }
bool Avontuurdek::binnen() const { return aan_boord && in_de_hut(lok.x / MAAT_X, lok.z / MAAT_Z) && lok.y > HUT_VLOER - 0.2; }
bool Avontuurdek::bij_wiel() const { return binnen() && std::hypot(lok.x - stuurplek.x, lok.z - stuurplek.z) < WIEL_R; }

int Avontuurdek::bij_bolder(const Vector3* bolder, int aantal) const {
	for (int i = 0; i < aantal; i++) if (aan_boord && std::hypot(lok.x - bolder[i].x, lok.z - bolder[i].z) < BOLDER_R) return i;
	return -1;
}

}  // namespace vletspel
