// Uitleg staat in avontuurdek.h. De maten zijn die van het model naar Victors 3D-scan (gereedschap/avontuur): verander je daar iets, dan hier ook.
#include "avontuurdek.h"

#include <cmath>
#include <iterator>
#include <limits>

#include "avontuurvorm.h"

namespace vletspel {

using namespace zeil;

namespace {
constexpr double NIETS = std::numeric_limits<double>::quiet_NaN();
constexpr double MUUR = 9.0;                                             // hoogte die "muur" betekent
constexpr int RIJEN = static_cast<int>(std::size(AVONTUURVORM));
constexpr double ACHTER = VORM_VAN, VOOR = VORM_VAN + VORM_STAP * (RIJEN - 1);      // m, van en tot waar je kunt staan
constexpr double HUT_ACHTER = -7.75, HUT_VOOR = -5.73, HUT_B = 1.06, HUT_VLOER = 1.14, RAAM_Y = 2.19;
constexpr double RAND_B = 1.385, RAND_Y = 1.27, RAND_X[2] = {-7.13, -4.92};           // de zwarte rand langs de stuurhut: tot zo ver van het midden, en hoe hoog
constexpr double DEUR_X[2] = {-7.03, -6.48}, DEUR_R = 0.85, DEUR_S = 1.1;            // m, m van het midden van de deur, en hoe snel hij opengaat (per s)
constexpr double PLANK_X[2] = {-6.18, -5.62}, PLANK_Z = 2.80;                        // m: hij ligt aan stuurboord en komt tot zo ver van het midden
constexpr double LIJF = 0.2, RAND = 0.03;                                // m: zo dicht kom je bij een wand, en er schuin langs lopend
constexpr double WIEL_R = 0.65, BOLDER_R = 0.9;                          // m

enum Kolom { BOORD, RELING, DEK_BOORD, DEK_MIDDEN };
double vorm(double x, Kolom k) {
	const double p = clampf((x - VORM_VAN) / VORM_STAP, 0.0, RIJEN - 1.0);
	const int i = static_cast<int>(minf(p, RIJEN - 2.0));
	return lerpf(AVONTUURVORM[i][k], AVONTUURVORM[i + 1][k], p - i);
}
double dek(double x, double z) { return lerpf(vorm(x, DEK_MIDDEN), vorm(x, DEK_BOORD), minf(z * z / 2.56, 1.32)); }

/// Een lijn door punten (x, waarde).
template <size_t N> double langs(const double (&p)[N][2], double x) {
	for (size_t i = 1; i < N; i++) if (x < p[i][0]) return lerpf(p[i - 1][1], p[i][1], clampf((x - p[i - 1][0]) / (p[i][0] - p[i - 1][0]), 0.0, 1.0));
	return p[N - 1][1];
}
constexpr double ROEF_B[][2] = {{-4.92, 1.40}, {-2.4, 1.47}, {2.4, 1.52}, {6.86, 1.48}}, ROEF_Y[][2] = {{-4.92, 1.655}, {-2.4, 1.675}, {0.0, 1.705}, {2.4, 1.755}, {4.4, 1.825}, {6.86, 1.925}};
constexpr double KAP_B[][2] = {{-10.66, 1.17}, {-9.8, 1.30}, {-9.0, 1.35}, {-7.13, 1.41}}, KAP_Y[][2] = {{-11.02, 1.795}, {-10.6, 1.782}, {-9.4, 1.715}, {-8.2, 1.655}, {-7.13, 1.612}};

bool in_de_hut(double x, double z) { return x > HUT_ACHTER && x < HUT_VOOR && absf(z) < HUT_B; }
bool binnen_reling(double x, double z) { return x > ACHTER && x < VOOR && absf(z) < vorm(x, BOORD) - 0.10; }
}  // namespace

Avontuurdek::Avontuurdek(double steiger_) : steiger(steiger_) { stuurplek = Vector3(-6.94, HUT_VLOER, 0.0); }

void Avontuurdek::verder(double dt) {
	for (int k = 0; k < 2; k++) {
		const bool open = aan_boord && std::hypot(lok.x - (DEUR_X[0] + DEUR_X[1]) * 0.5, lok.z - (k == 0 ? -HUT_B : HUT_B)) < DEUR_R;
		deur[k] = move_toward(deur[k], open ? 1.0 : 0.0, dt * DEUR_S);
	}
}

double Avontuurdek::top(double x, double z) const {
	if (x < ACHTER || x > VOOR) return NIETS;
	const double rand = vorm(x, BOORD), az = absf(z);
	if (plank && x > PLANK_X[0] && x < PLANK_X[1] && z > rand - 0.05 && z < PLANK_Z)
		return lerpf(vorm(x, RELING) + 0.03, steiger + 0.03 - nul.y, clampf((z - rand) / (PLANK_Z - rand), 0.0, 1.0));
	if (az > rand) return NIETS;
	if (az > rand - 0.10) return vorm(x, RELING);           // de reling: je stapt eroverheen
	if (in_de_hut(x, z)) return in_hut(x, z);
	// lange roef en roef achter: te hoog om op te stappen
	if (hut > 0.99 && x > -4.44 && x < -1.86 && az < 1.17) return 1.92;                     // het dak van de stuurhut op de kajuit, met de zonnepanelen
	if (x > 0.24 && x < 1.67 && az < 0.515) return 2.045 - 0.34 * az;                     // lichtkap
	if (x > RAND_X[1] && x < 6.88 && az < langs(ROEF_B, x)) return langs(ROEF_Y, x) + 0.085 * (1.0 - std::pow(az / 1.52, 2.0));
	if (x > -11.05 && x < RAND_X[0]) {
		const double bocht = maxf(-10.66 - x, 0.0);
		if (az < langs(KAP_B, x) - 0.36 + std::sqrt(maxf(0.36 * 0.36 - bocht * bocht, 0.0))) return langs(KAP_Y, x) + 0.15 * (1.0 - std::pow(minf(az / 1.33, 1.0), 2.0));
	}
	if (x > RAND_X[0] && x < RAND_X[1] && az < RAND_B) {
		if (absf(x + 5.28) < 0.12 && absf(z - 1.10) < 0.12) return MUUR;                 // kachelpijp
		if (az > 1.07 || x < HUT_VOOR) return RAND_Y;
		return absf(x + 4.98) < 0.05 && z > -1.0 && z < -0.25 ? 2.07 : x < -5.30 && z > 0.20 && z < 0.92 ? 1.62 : 1.42;      // rode beugel, kast en het schuine luik
	}
	if (x > 6.87 && x < 7.07 && z > -0.09 && z < 0.15) return MUUR;                      // koker van de mast
	if (x > 8.65 && x < 9.52 && z > -0.44 && z < 0.45) return dek(x, z) + 0.125;         // luik
	if (x > 10.74 && x < 11.36 && z > -0.80 && z < 0.0) return 2.15;                     // ankerlier
	if (x > 10.33 && x < 10.84 && az > 0.79 && az < 1.38) return dek(x, z) + 0.05;
	return dek(x, z);
}

/// Vloer, wanden met de deuren, stuurstand, lessenaar en het kastje met de marifoons.
double Avontuurdek::in_hut(double x, double z) const {
	const double muur = hut < 0.99 ? MUUR : RAAM_Y, az = absf(z);
	if (az > HUT_B - 0.06) return x > DEUR_X[0] + 0.03 && x < DEUR_X[1] - 0.03 && deur[z < 0.0 ? 0 : 1] > 0.85 ? RAND_Y + 0.025 : muur;
	if (x < HUT_ACHTER + 0.06 || x > HUT_VOOR - 0.06) return muur;
	if (x > -6.34 && z > -0.53 && z < 0.27) return MUUR;                 // stuurstand
	if (x > -6.32 && z > 0.38) return MUUR;                              // lessenaar met de meters
	if (x > -6.57 && x < -6.34 && az < 0.43) return MUUR;                // het stuurwiel
	if (x < -7.03 && z < -0.64) return MUUR;                             // marifoons
	return HUT_VLOER;
}

double Avontuurdek::sta(double x, double z, double voet, double stap) const {
	const double h = top(x, z);
	return std::isnan(h) || h > voet + stap ? NIETS : h;
}

/// Niet door de romp, de reling op van onder water, wanden, roefen of de stuurstand. Overboord alleen met een sprong of over de loopplank.
bool Avontuurdek::mag(const Vector3& van, const Vector3& naar, bool zwemt) const {
	const double stap = zwemt ? TREDE_ZWEM : TREDE, dx = naar.x - van.x, dz = naar.z - van.z, ver = std::hypot(dx, dz);
	const double vx = ver > 1e-5 ? dx / ver * LIJF : 0.0, vz = ver > 1e-5 ? dz / ver * LIJF : 0.0;
	const bool op_dek = binnen_reling(van.x, van.z);
	// schuin langs een wand kijkt de tweede plek er bijna langs: blijf er ook dwars een klein stukje vanaf
	const double plekken[3][2] = {{naar.x, naar.z}, {naar.x + vx, naar.z + vz}, {naar.x + (absf(dx) > 1e-4 ? signf(dx) : 0.0) * RAND, naar.z + (absf(dz) > 1e-4 ? signf(dz) : 0.0) * RAND}};
	for (const auto& q : plekken) {
		const double h = top(q[0], q[1]);
		if (h > van.y + stap) return false;
		const bool bij_plank = plank && q[0] > PLANK_X[0] + 0.05 && q[0] < PLANK_X[1] - 0.05 && q[1] > 0.0;
		if (op_dek && !binnen_reling(q[0], q[1]) && !bij_plank && van.y < h + 0.3) return false;
	}
	return true;
}

/// De loopplank zelf hoort bij de steiger.
bool Avontuurdek::hoort_erbij(const Vector3& l) const { return absf(l.z) <= vorm(l.x, BOORD); }
bool Avontuurdek::binnen() const { return aan_boord && in_de_hut(lok.x, lok.z) && lok.y > HUT_VLOER - 0.2; }
bool Avontuurdek::bij_wiel() const { return binnen() && std::hypot(lok.x - stuurplek.x, lok.z - stuurplek.z) < WIEL_R; }

int Avontuurdek::bij_bolder(const Vector3* bolder, int aantal) const {
	int uit = -1;
	double best = BOLDER_R;
	for (int i = 0; i < aantal; i++) if (const double d = std::hypot(lok.x - bolder[i].x, lok.z - bolder[i].z); aan_boord && d < best) best = d, uit = i;
	return uit;
}

}  // namespace vletspel
