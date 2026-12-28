// De hand aan de hendel van het zwaard (zwaardhand.h).
#include "zwaardhand.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"
#include "vuist.h"

namespace vletspel {

namespace {
constexpr double ERHEEN = 0.75, NA = 0.35;      // s tot zijn hand er is, en hoe lang hij hem daarna nog vasthoudt
constexpr double GAAT = 0.02;                   // per s: langzamer telt als stil
constexpr double ARM = 0.44;                    // m van zijn schouder: verder schuift en leunt hij erheen
constexpr double SCHUIFT = 0.34;                // m over de bank, hoogstens
constexpr double BUIGT = 3.0;                   // rad/s, hoogstens
constexpr double SCHOUDER = 0.43;               // m boven zijn heupen
constexpr double PLAT = 0.12;                   // is het zwaard zo ver neer, dan klapt de hendel om op de vloer en laat hij hem los
}

void Zwaardhand::volg(double dt, double stand, bool mag, const std::array<double, 3>& hendel) {
	const double weg = was < 0.0 ? 0.0 : std::fabs(stand - was);
	was = stand;
	dt_nu = dt;
	if (dt <= 0.0) return;
	nog = weg > GAAT * dt && weg < 0.2 ? NA : nog - dt;
	if (!mag || stand < PLAT) nog = 0.0;
	klaar = zeil::move_toward(klaar, nog > 0.0 ? 1.0 : 0.0, dt / ERHEEN);
	if (nog > 0.0) daar = hendel;      // laat hij los, dan komt zijn hand van waar de hendel toen was
}

std::vector<float> Zwaardhand::pak(Lijf& lijf, const std::vector<float>& zat, const std::array<const std::vector<float>*, 2>& dicht) {
	const double f = zeil::smoothstep(0.0, 1.0, klaar);
	const std::array<double, 3> heup = lijf.heup_in(zat);
	if (klaar <= 0.0) {
		buk = 0.0;
		return zat;
	}
	if (f < 0.05) met = heup[2] > 0.0 ? 1 : 0;      // hij zit met zijn gezicht naar het midden: de hendel is schuin voor hem
	Verzet v;
	const double opzij = daar[2] - heup[2], voor = daar[0] - heup[0], hoog = daar[1] - heup[1] - SCHOUDER;
	const double tekort = std::max(0.0, std::hypot(opzij, voor, hoog) - ARM);
	v.schuif[2] = std::copysign(std::min(SCHUIFT, tekort), opzij) * f;
	const double nu = std::atan2(-zat[8], zat[6]);      // waar hij heen kijkt
	v.draai = std::clamp(std::remainder(std::atan2(-opzij, voor) - nu, zeil::GD_TAU), -0.70, 0.70) * f;
	v.buk = std::clamp(1.3 * std::max(0.0, tekort - 0.5 * SCHUIFT) - 1.7 * std::min(0.0, hoog + 0.20), 0.0, 1.15) * f;
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> enkel = lijf.enkel_in(zat, k);
		std::copy(enkel.begin(), enkel.end(), v.enkel[k]);
	}
	Verzet::Hand& h = v.hand[met];
	h.f = f;
	h.knik = f;
	h.plek = daar;
	if (const std::vector<float>* greep = dicht[static_cast<size_t>(met)]; greep && !greep->empty()) {
		vuist = *greep;
		draai_vuist(lijf, vuist, met, {voor, hoog, opzij}, {0.0, 1.0, 0.0});
		h.zoals = &vuist;
	}
	std::vector<float> uit = lijf.verzet(zat, v);
	for (int keer = 0; keer < 3; keer++) {      // komt hij er nog niet bij, dan buigt hij verder
		const std::array<double, 3> palm = lijf.palm_in(uit, met);
		const double mis = std::hypot(daar[0] - palm[0], daar[1] - palm[1], daar[2] - palm[2]);
		v.buk = std::min(1.35, v.buk + 1.6 * mis * f * f * f);      // zolang zijn hand nog onderweg is, telt dat niet mee
		uit = lijf.verzet(zat, v);
	}
	buk += std::clamp(v.buk - buk, -BUIGT * dt_nu, BUIGT * dt_nu);      // klapt de hendel om, dan gaat zijn hand mee en zijn rug rustiger
	v.buk = buk;
	return lijf.verzet(zat, v);
}

}  // namespace vletspel
