// Waar de praters staan en kijken, de sterke verhalen bij Aeolus en de bewaker van het welpenlokaal. Alles in meters op het terrein (helling/terrein.h).
#include "praters.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace vletspel {

using namespace helling;

namespace {
constexpr double TAU = 6.283185307179586;
constexpr double VEER = 4.0;                                       // 1/s: hoe vlot een hoofd draait
constexpr double NEK = 1.15, OMDRAAI = 0.8, DRAAI = 1.8, STAPJE = 0.4;      // rad, rad, rad/s, en m/s voor zijn benen als hij zich omdraait
constexpr double OOG = 1.6;
constexpr double HOORT = 34.0;                                     // m: verder weg vertellen ze door zonder jou, en wachten ze met het volgende verhaal
constexpr Plek DEUR{8.7, -37.55};                                  // van het welpenlokaal, boven aan het paadje
constexpr double KOMT = 7.0, HALT = 3.0;                           // m van de deur: dan begint hij, en dan gaan zijn armen omhoog
constexpr double VOOR_DEUR = 0.75, UITSTAP = 0.55, LOOPT = 1.3;    // m, m opzij, m/s

/// Lang genoeg om te lezen, ook als je net leert lezen.
double duur(const char* zin) { return 1.7 + 0.055 * static_cast<double>(std::strlen(zin)); }

void veer(double& x, double& v, double doel, double dt) {
	v += (VEER * VEER * (doel - x) - 2.0 * VEER * v) * dt;
	x += v * dt;
}
}

Praters::Praters() {
	gril.zet_seed(6318);
	wie.reserve(9);
	const auto erbij = [&](Prater::Groep g, const Plek& p, const Plek& naar, int huid, int haar, int jas, int broek) {
		Prater q;
		q.groep = g, q.start = q.p = p, q.naar = naar;
		q.huid = huid, q.haar = haar, q.jas = jas, q.broek = broek;
		q.kijk = std::atan2(naar.d - p.d, naar.a - p.a);
		q.let_t = gril.randf() * 3.0;
		wie.push_back(std::move(q));
	};
	erbij(Prater::BALKON, {5.1, -9.05}, {6.5, 0.0}, 1, 1, 6, 1);
	erbij(Prater::BALKON, {6.0, -9.20}, {6.5, 0.0}, 0, 3, 7, 6);
	erbij(Prater::BALKON, {7.1, -9.05}, {7.0, 0.0}, 3, 0, 4, 6);
	erbij(Prater::BALKON, {8.0, -9.25}, {6.5, -1.0}, 1, 4, 8, 6);
	constexpr Plek KRING{31.7, -44.8};      // binnen het hek van Aeolus, naast de ingang
	const struct { double hoek; int huid, haar, jas, broek; } MANNEN[] = {{0.5, 1, 5, 6, 6}, {2.1, 0, 1, 2, 6}, {3.6, 2, 0, 9, 1}, {5.2, 1, 2, 1, 6}};
	for (const auto& m : MANNEN) erbij(Prater::AEOLUS, {KRING.a + 0.85 * std::cos(m.hoek), KRING.d + 0.85 * std::sin(m.hoek)}, KRING, m.huid, m.haar, m.jas, m.broek);
	erbij(Prater::WELPEN, {DEUR.a + VOOR_DEUR, DEUR.d}, {14.0, -36.0}, 1, 2, 2, 6);
}

const char* Praters::pak(const Zinnen& uit) {
	Zak& z = zakken[&uit];
	if (z.over.empty()) for (size_t i = 0; i < uit.size(); i++) z.over.push_back(i);
	const size_t k = static_cast<size_t>(gril.randf() * static_cast<double>(z.over.size())) % z.over.size(), i = z.over[k];
	z.over.erase(z.over.begin() + static_cast<std::ptrdiff_t>(k));
	return uit[i];
}

void Praters::zeg(Prater& q, const char* tekst) {
	q.zegt = tekst;
	q.zegt_t = duur(tekst);
}

/// Draait zijn hoofd erheen, en als dat te ver is ook zichzelf.
void Praters::kijk(Prater& q, const Plek& naar, double hoogte, double dt) {
	const double af = std::remainder(std::atan2(naar.d - q.p.d, naar.a - q.p.a) - q.kijk, TAU);
	if (std::fabs(af) > OMDRAAI) {
		q.kijk += std::clamp(af, -DRAAI * dt, DRAAI * dt);
		q.vaart = std::fmax(q.vaart, STAPJE);
	}
	veer(q.kop, q.kop_v, std::clamp(af, -NEK, NEK), dt);
	veer(q.op, q.op_v, std::clamp(std::atan2(hoogte - OOG, std::fmax(0.8, afstand(naar, q.p))), -0.45, 0.25), dt);
}

/// Ieder kijkt om de beurt naar wie er praat, naar een ander of naar buiten, en niet allemaal op hetzelfde moment.
void Praters::let_op(double dt, const Ziet& z) {
	const Boot* boot_nu = blikvanger(z);
	for (size_t i = 0; i < wie.size(); i++) {
		Prater& q = wie[i];
		q.vaart = 0.0;
		if (q.groep == Prater::WELPEN) continue;
		if ((q.let_t -= dt) <= 0.0) {
			q.let_t = 0.8 + 2.6 * gril.randf();
			q.let_op = -1;
			for (size_t k = 0; k < wie.size(); k++) if (k != i && wie[k].groep == q.groep && wie[k].praat() && gril.randf() < (q.groep == Prater::BALKON && boot_nu ? 0.35 : 0.85)) q.let_op = static_cast<int>(k);
			if (q.let_op < 0 && gril.randf() < (q.groep == Prater::BALKON ? 0.2 : 0.55)) {
				const size_t k = static_cast<size_t>(gril.randf() * static_cast<double>(wie.size())) % wie.size();
				if (k != i && wie[k].groep == q.groep) q.let_op = static_cast<int>(k);
			}
		}
		if (q.let_op >= 0) kijk(q, wie[static_cast<size_t>(q.let_op)].p, OOG, dt);
		else if (q.groep == Prater::BALKON && boot_nu) kijk(q, boot_nu->p, 1.0 - BALKON_HOOG, dt);
		else if (q.groep == Prater::BALKON && z.te_voet && afstand(z.jij, q.p) < 20.0) kijk(q, z.jij, z.hoog + OOG - BALKON_HOOG, dt);
		else kijk(q, q.naar, q.groep == Prater::BALKON ? 0.0 : 1.3, dt);
	}
}

void Praters::verhalen(double dt, const Ziet& z) {
	const Plek midden{31.7, -44.8};
	std::vector<Prater*> kring;
	for (Prater& q : wie) if (q.groep == Prater::AEOLUS) kring.push_back(&q);
	if ((volgende -= dt) > 0.0) return;
	if (verhaal < 0) {
		if (!z.telt || afstand(z.jij, midden) > HOORT) return;
		if (nog.empty()) for (size_t i = 0; i < VERHALEN.size(); i++) nog.push_back(i);
		const size_t k = static_cast<size_t>(gril.randf() * static_cast<double>(nog.size())) % nog.size();
		verhaal = static_cast<int>(nog[k]);
		nog.erase(nog.begin() + static_cast<std::ptrdiff_t>(k));
		regel = 0;
	}
	const std::vector<Verhaal::Regel>& r = VERHALEN[static_cast<size_t>(verhaal)].regels;
	zeg(*kring[static_cast<size_t>(r[regel].wie) % kring.size()], r[regel].zin);
	volgende = duur(r[regel].zin) + 0.35;
	if (++regel >= r.size()) {
		verhaal = -1;
		volgende += 4.0 + 5.0 * gril.randf();
	}
}

/// Hij blijft tussen jou en de deur staan.
void Praters::wacht(double dt, const Ziet& z) {
	Prater& q = wie.back();
	const double ver = afstand(z.jij, DEUR);
	const bool hier = z.telt && z.te_voet && !z.zwemt && ver < KOMT && z.jij.a > DEUR.a - 0.5;
	Plek heen = q.start;
	if (hier) heen.d += std::clamp((z.jij.d - DEUR.d) * 0.4, -UITSTAP, UITSTAP);
	const double af = afstand(heen, q.p), schuif = std::fmin(af, LOOPT * dt);
	if (af > 0.02) {
		q.p.a += (heen.a - q.p.a) / af * schuif;
		q.p.d += (heen.d - q.p.d) / af * schuif;
		q.vaart = 0.6;
	}
	kijk(q, hier ? z.jij : q.naar, hier ? OOG : 1.4, dt);
	q.armen = std::clamp(q.armen + (hier && ver < HALT ? dt : -dt) * 2.2, 0.0, 1.0);
	wacht_t -= dt;
	if (!hier) {
		if (weg_t < 1.0 && weg_t + dt >= 1.0 && zin > 1 && z.telt && z.te_voet) zeg(q, pak(WACHT_WEG));
		if ((weg_t += dt) > 25.0) zin = 0;
		return;
	}
	weg_t = 0.0;
	if (q.praat() || wacht_t > 0.0) return;
	const char* tekst = zin < WACHT_Z.size() ? WACHT_Z[zin] : pak(WACHT_NOG);      // eerst wat iedereen moet weten, daarna van alles door elkaar
	zeg(q, tekst);
	wacht_t = duur(tekst) + (zin < WACHT_Z.size() ? 1.2 : 5.0);
	zin++;
}

void Praters::stap(double dt, const Ziet& z) {
	for (Prater& q : wie) {
		q.zwaai_t -= dt;
		if ((q.zegt_t -= dt) <= 0.0) q.zegt.clear();
	}
	let_op(dt, z);
	balkon(dt, z);
	verhalen(dt, z);
	wacht(dt, z);
}

void Praters::beweeg(size_t i, double dt) {
	Prater& q = wie[i];
	q.lijf->volg(dt, {q.zwaai_t > 0.0 ? LijfStand::ZWAAI : LijfStand::GANG, q.vaart, 0.0, q.praat()});
	q.lijf->kijk(q.kop, q.op);
	if (q.armen <= 0.0) return;
	const std::vector<float> zo = q.lijf->stand_nu();      // met zijn armen wijd voor de deur
	const double f = q.armen * q.armen * (3.0 - 2.0 * q.armen);
	Verzet v;
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> e = q.lijf->enkel_in(zo, k), h = q.lijf->palm_in(zo, k);
		std::copy(e.begin(), e.end(), v.enkel[k]);
		const double wijd[3] = {0.30, 1.34, k == 0 ? -0.56 : 0.56};
		v.hand[k].f = 1.0;
		for (size_t n = 0; n < 3; n++) v.hand[k].plek[n] = h[n] + (wijd[n] - h[n]) * f;
	}
	q.lijf->zet(q.lijf->verzet(zo, v));
}

}  // namespace vletspel
