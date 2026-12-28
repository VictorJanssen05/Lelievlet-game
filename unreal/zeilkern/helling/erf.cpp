// Rijden, draaien en schuiven met de kar op het erf. Zelfde getallen als loods_mode.gd.
#include "erf.h"

#include <algorithm>

namespace helling {

namespace {
constexpr double PI = 3.14159265358979323846;
constexpr double HALF_B = 0.95, DRAAI_V = 0.45;           // m, halve breedte van de boot op de kar; rad/s
constexpr Stand BINNEN = {8.7, -15.7, -PI * 0.5};         // hier komt een boot op de kar als je hem ophaalt
constexpr double NAAR_BOOT = 0.9;      // rad
constexpr double ACHTER_HEM = -3.35;   // m: hier sta je als hij geparkeerd is, tussen de boot en de muur
constexpr double DUW[6][2] = {{-3.2, -0.36}, {-3.2, 0.36}, {-1.6, 1.4}, {-1.6, -1.4}, {0.6, 1.4}, {0.6, -1.4}};      // langs de voorkant, naar rechts
double verschil(double van, double naar) { return std::remainder(naar - van, 2.0 * PI); }
Plek schuin(const Stand& s, double langs, double opzij) {
	const Plek f = voorkant(s.hoek);
	return {s.a + f.a * langs - f.d * opzij, s.d + f.d * langs + f.a * opzij};
}
}

Lijn kiellijn(const Stand& s, const Boot& boot) {
	const double half = boot.half_lang + 0.05 - HALF_B;
	const Plek p = schuin(s, -half, 0.0), q = schuin(s, half, 0.0);
	return {p.a, p.d, q.a, q.d, HALF_B};
}

bool Erf::past(const Terrein& t, const Stand& s, const Boot& boot) {
	for (int i = -5; i <= 5; i++) {
		const double x = (boot.half_lang + 0.05) * i / 5.0, breed = HALF_B * (std::abs(i) < 4 ? 1.0 : 0.8);      // boeg en spiegel zijn smaller
		for (const double k : {-1.0, 0.0, 1.0}) if (t.geblokt(schuin(s, x, breed * k), k == 0.0 ? 0.12 : 0.0)) return false;
	}
	for (const double x : {-AS, AS}) for (const double k : {-1.0, 1.0}) if (!t.vloer(schuin(s, x, (SLIP_SPOOR + 0.1) * k))) return false;
	return true;
}

void Erf::rij(double dt, double rijden, double sturen, int helpers, Terrein& t, const Boot& boot) {
	const double doel_v = std::clamp(rijden, -1.0, 1.0) * std::fmin(1.2, 0.7 + 0.1 * helpers), stap = dt * 1.2;
	v = v < doel_v ? std::fmin(doel_v, v + stap) : std::fmax(doel_v, v - stap);
	const double hoek = kar.hoek + std::clamp(sturen, -1.0, 1.0) * DRAAI_V * dt;
	const Plek f = voorkant(hoek);
	const Stand heen{kar.a + f.a * v * dt, kar.d + f.d * v * dt, hoek};
	if (kar.a < 19.0 && heen.a < kar.a && afstand({kar.a, kar.d}, {LOODS_A1, -15.7}) < 6.0) t.deur_open = true;
	if (past(t, heen, boot)) {
		kar = heen;
		gereden += v * dt;
	} else if (past(t, {kar.a, kar.d, hoek}, boot)) {
		kar.hoek = hoek;
		v = 0.0;
	} else if (past(t, {heen.a, heen.d, kar.hoek}, boot)) {
		kar.a = heen.a;
		kar.d = heen.d;
	} else v = 0.0;
}

void Erf::begin_schuif(Klaar wat, const Stand& heen) {
	doet = wat;
	van = kar;
	naar = heen;
	v = t = 0.0;
	duur = std::clamp(afstand({van.a, van.d}, {naar.a, naar.d}) / 1.2 + std::fabs(verschil(van.hoek, naar.hoek)) / 0.8, 1.0, 7.0);
}

void Erf::parkeer(int nr) {
	doel = nr;
	begin_schuif(GEPARKEERD, LOODS_PLEK[nr]);
}

/// De kar is aan beide kanten gelijk: staat hij andersom, dan ligt de boeg daarna naar het water.
void Erf::op_rails() {
	omgedraaid = std::cos(kar.hoek) < 0.0;
	begin_schuif(OP_RAILS, {SLIP_A, D_BOVEN, omgedraaid ? PI : 0.0});
}

void Erf::haal(int nr) {
	kar = LOODS_PLEK[nr];
	plek = -1;
	vrij = duwt = true;
	begin_schuif(OP_DE_KAR, BINNEN);
}

Erf::Klaar Erf::schuif(double dt) {
	t += dt / duur;
	const double w = std::clamp(t, 0.0, 1.0), k = w * w * (3.0 - 2.0 * w);
	kar = {van.a + (naar.a - van.a) * k, van.d + (naar.d - van.d) * k, van.hoek + verschil(van.hoek, naar.hoek) * k};
	if (t < 1.0) return NIETS;
	const Klaar klaar = doet;
	doet = NIETS;
	if (klaar == GEPARKEERD) plek = doel;
	if (klaar == OP_RAILS) kar.hoek = 0.0;
	if (klaar != OP_DE_KAR) vrij = false;
	return klaar;
}

Plek Erf::duwplek(int i) const { return schuin(kar, DUW[std::min(i, 5)][0], DUW[std::min(i, 5)][1]); }

Plek Erf::duwkijk(int i) const {
	const Plek f = voorkant(kar.hoek), p = duwplek(i), recht = schuin(kar, DUW[std::min(i, 5)][0], 0.0);
	if (i < 2) return f;
	const double ver = std::hypot(recht.a - p.a, recht.d - p.d);
	return {f.a * std::cos(NAAR_BOOT) + (recht.a - p.a) / ver * std::sin(NAAR_BOOT), f.d * std::cos(NAAR_BOOT) + (recht.d - p.d) / ver * std::sin(NAAR_BOOT)};
}

Plek Erf::eindplek(double& hoek) const {
	hoek = schuift() ? naar.hoek : kar.hoek;
	return schuift() ? schuin(naar, ACHTER_HEM, 0.0) : duwplek(0);
}

}  // namespace helling
