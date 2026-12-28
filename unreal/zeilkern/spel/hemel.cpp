// De stand van de zon boven Rotterdam op elk uur, en bij elke windkracht de wolken die daar meestal bij horen.
#include "hemel.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr double RAD = 0.017453292519943295;
constexpr double BREEDTE = 51.93, LENGTE = 4.52;      // Kralingse Plas
constexpr double DAG = 196.0, KLOK = 2.0;             // 15 juli, uur voor op UTC
constexpr double HARDER = 1.6, DRAAI = 20.0;          // wolken gaan harder dan de wind beneden, en die waait daar een stuk met de klok mee gedraaid
constexpr double GROEI = 0.7;                         // m/s
constexpr double STEVIG = 3.0;                         // s tot de planten bij een nieuwe windkracht passen
constexpr double VLAAG_MEE = 0.8;                      // deel van de windsnelheid waarmee een vlaag over het gras loopt
constexpr double ROOD = 5.0, WIT = 9.0;                // graden: onder ROOD houden de wolken hun warme kleur, vanaf WIT zijn ze bijna wit
constexpr double BOVEN = 0.88;                         // deel van de lucht dat boven de wolken zit
constexpr double VERSTROOID[] = {0.046, 0.109, 0.265}, OOG[] = {0.21, 0.72, 0.07};      // rood, groen, blauw: wat de lucht recht omhoog verstrooit, en hoe licht je oog het ziet
constexpr double AVOND[] = {4.0, 9.0, 14.0, 30.0};      // graden: tussen de middelste twee is de lucht het groenst
constexpr double MINDER_GROEN[] = {1.12, 0.90, 1.04};
struct Weer { double bft; Wolkendek dek; };
// van mooi weer met een paar wolkjes tot een lucht vol buienwolken, met steeds nog blauw ertussen
constexpr Weer WEER[] = {
	{1.0, {0.10, 1200.0, 300.0, 0.022, 0.00}},
	{2.0, {0.18, 1150.0, 380.0, 0.022, 0.02}},
	{3.0, {0.28, 1050.0, 480.0, 0.023, 0.05}},
	{4.0, {0.40, 950.0, 600.0, 0.024, 0.10}},
	{5.0, {0.54, 850.0, 700.0, 0.026, 0.18}},
	{6.0, {0.67, 750.0, 800.0, 0.028, 0.26}},
	{8.0, {0.85, 600.0, 950.0, 0.032, 0.40}},
};
}

ZonStand zonstand(double uur) {
	const double b = 360.0 * RAD * (DAG - 81.0) / 364.0;
	const double scheef = 23.45 * RAD * std::sin(360.0 * RAD * (284.0 + DAG) / 365.0);
	const double min = 9.87 * std::sin(2.0 * b) - 7.53 * std::cos(b) - 1.5 * std::sin(b);      // de zon loopt niet gelijk met de klok
	const double h = 15.0 * RAD * (uur - KLOK + LENGTE / 15.0 + min / 60.0 - 12.0), f = BREEDTE * RAD;
	const double op = std::sin(f) * std::sin(scheef) + std::cos(f) * std::cos(scheef) * std::cos(h);
	const double kant = std::atan2(-std::cos(scheef) * std::sin(h), std::sin(scheef) * std::cos(f) - std::cos(scheef) * std::sin(f) * std::cos(h)) / RAD;
	return {std::asin(op) / RAD, kant < 0.0 ? kant + 360.0 : kant};
}

Wolkkleur wolkkleur(double zonhoogte, double wit) {
	const double t = std::clamp((zonhoogte - ROOD) / (WIT - ROOD), 0.0, 1.0), deel = wit * t * t * (3.0 - 2.0 * t);
	const double weg = BOVEN / std::sin(std::max(zonhoogte, ROOD) * RAD);      // door zoveel keer de dikte van de lucht komt het licht
	double k[3], was = 0.0, wordt = 0.0;
	for (int i = 0; i < 3; i++) {
		const double zon = std::exp(-weg * VERSTROOID[i]);
		k[i] = std::exp(deel * weg * VERSTROOID[i]);
		was += OOG[i] * zon;
		wordt += OOG[i] * zon * k[i];
	}
	return {k[0] * was / wordt, k[1] * was / wordt, k[2] * was / wordt};
}

Wolkkleur luchtkleur(double zonhoogte, double warm) {
	const double op = std::clamp((zonhoogte - AVOND[0]) / (AVOND[1] - AVOND[0]), 0.0, 1.0), af = std::clamp((AVOND[3] - zonhoogte) / (AVOND[3] - AVOND[2]), 0.0, 1.0);
	const double deel = warm * std::min(op, af);
	return {1.0 + (MINDER_GROEN[0] - 1.0) * deel, 1.0 + (MINDER_GROEN[1] - 1.0) * deel, 1.0 + (MINDER_GROEN[2] - 1.0) * deel};
}

Wolkendek wolkendek(double bft) {
	const Weer* a = WEER;
	const Weer* eind = WEER + sizeof(WEER) / sizeof(WEER[0]) - 1;
	if (bft <= a->bft) return a->dek;
	while (a < eind && a[1].bft < bft) a++;
	if (a == eind) return a->dek;
	const double t = (bft - a->bft) / (a[1].bft - a->bft);
	const auto m = [t](double x, double y) { return x + (y - x) * t; };
	const Wolkendek& p = a->dek;
	const Wolkendek& q = a[1].dek;
	return {m(p.bedekking, q.bedekking), m(p.onder, q.onder), m(p.dik, q.dik), m(p.dicht, q.dicht), m(p.stops, q.stops)};
}

void drijf(Punt& p, double van, double ms, double dt) {
	const double r = (van + DRAAI) * RAD, s = ms * HARDER * dt;
	p.x -= std::sin(r) * s;      // de wind komt van daar, dus de wolken gaan de andere kant op
	p.z += std::cos(r) * s;
	p.y += GROEI * dt;
}

void waai(Plantenwind& w, double van, double bft, double ms, double dt) {
	const double r = van * RAD;
	w.x = -std::sin(r);
	w.z = std::cos(r);
	const double doel = std::clamp(std::pow(std::max(bft, 0.0) / 4.0, 1.2), 0.12, 2.0);      // bij windstil beweegt er nog een beetje
	w.sterk += (doel - w.sterk) * (1.0 - std::exp(-dt / STEVIG));
	w.weg += VLAAG_MEE * ms * dt;
}

}
