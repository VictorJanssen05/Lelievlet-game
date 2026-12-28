// De hand van de stuurman aan de helmstok (stuurhand.h).
#include "stuurhand.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"
#include "../wal/lijf_reken.h"

namespace vletspel {

namespace {
constexpr double STOK_LANG = 0.50;                  // m: over zoveel van de helmstok kan hij hem vastpakken
constexpr double GOED = 0.004, MIS = 0.06;          // m ernaast: dan is het goed, en vanaf hier leunt hij er helemaal heen
constexpr double ARM = 0.40;                        // m van zijn schouder: verder leunt en schuift hij mee
constexpr double VLOT = 14.0, SNEL = 1.6;            // per s, m/s: zo vlot en hoogstens zo hard gaat hij erheen
constexpr double GEHEEL = 0.12;                     // m die hij samen verder reikt: dan zit hij helemaal in de nieuwe houding
constexpr double ELLEBOOG = 6.0;                     // per s
constexpr double OPLOOP = 0.13;                     // zoveel loopt dat dek naar achteren op
using P3 = std::array<double, 3>;
}

std::vector<float> Stuurhand::volg(double dt, Lijf& lijf, const std::vector<float>& stand, int hand, const Zitplaats& z, const Omgeving& om, double deel) {
	if (om.roer_as[0] == 0.0 && om.roer_as[1] == 0.0) return stand;
	const lijf_reken::Draai om_as(om.roer_as, om.roer_hoek, om.roer);
	const auto op = [&](double x) {
		float b[12] = {};
		for (size_t k = 0; k < 3; k++) b[9 + k] = static_cast<float>(om.roer[k] + (k == 0 ? x : k == 1 ? z.stok_hoog : 0.0));
		om_as.zet(b);
		return P3{b[9], b[10], b[11]};
	};
	const P3 a = op(z.stok_van), e = op(z.stok_van + STOK_LANG), palm = lijf.palm_in(stand, hand), heup = lijf.heup_in(stand);
	const auto langs = [&](const P3& p) {      // hoe ver over de stok het dichtst bij dit punt is, 0..1
		double boven = 0.0, onder = 0.0;
		for (size_t k = 0; k < 3; k++) boven += (p[k] - a[k]) * (e[k] - a[k]), onder += (e[k] - a[k]) * (e[k] - a[k]);
		return std::clamp(boven / onder, 0.0, 1.0);
	};
	const auto punt = [&](double t) { return P3{a[0] + (e[0] - a[0]) * t, a[1] + (e[1] - a[1]) * t, a[2] + (e[2] - a[2]) * t}; };
	const auto ver = [](const P3& p, const P3& q) { return std::hypot(p[0] - q[0], p[1] - q[1], p[2] - q[2]); };
	const double hier = langs(palm), naast = ver(palm, punt(hier));
	const double mis = zeil::smoothstep(GOED, MIS, naast);
	const P3 schouder{heup[0] - 0.05, heup[1] + 0.45, heup[2] + (hand == 0 ? -0.17 : 0.17)};
	const P3 doel = punt(hier);
	const double lang = ver(schouder, doel), tekort = std::max(0.0, lang - ARM) / std::max(lang, 1e-6) * mis * deel;
	double wil[3] = {(doel[0] - schouder[0]) * tekort, 0.0, (doel[2] - schouder[2]) * tekort};
	if (om.kast) wil[1] = -OPLOOP * wil[0];      // de vlet, waar hij op het achterdek zit
	const auto naar_toe = [&](double (&nu)[3], const double (&heen)[3]) {
		const double mee = 1.0 - std::exp(-VLOT * dt), stap = std::hypot(heen[0] - nu[0], heen[1] - nu[1], heen[2] - nu[2]) * mee, f = stap > SNEL * dt ? mee * SNEL * dt / stap : mee;
		for (size_t k = 0; k < 3; k++) nu[k] += (heen[k] - nu[k]) * f;
		return std::hypot(nu[0], nu[1], nu[2]);
	};
	double samen = naar_toe(schuif, wil);
	for (int k = 0; k < 2; k++) {
		double heen[3] = {wil[0], wil[1], wil[2]};      // de schoot gaat mee
		if (k == hand) for (size_t as = 0; as < 3; as++) heen[as] = (doel[as] - palm[as]) * mis * deel;
		samen += naar_toe(reikt[k], heen);
	}
	if (samen < 1e-4) {
		for (auto& oud : elleboog) std::fill(oud, oud + 3, 0.0);
		return stand;
	}
	Verzet v;
	std::copy(schuif, schuif + 3, v.schuif);
	for (int k = 0; k < 2; k++) {
		const P3 enkel = lijf.enkel_in(stand, k), p = lijf.palm_in(stand, k);
		std::copy(enkel.begin(), enkel.end(), v.enkel[k]);
		v.hand[k].f = 1.0;
		v.hand[k].was = &elleboog[k];
		v.hand[k].mee = 1.0 - std::exp(-ELLEBOOG * dt);
		for (size_t as = 0; as < 3; as++) v.hand[k].plek[as] = p[as] + reikt[k][as];
	}
	const std::vector<float> uit = lijf.verzet(stand, v);
	return samen >= GEHEEL ? uit : lijf.tussen(stand, uit, zeil::smoothstep(0.0, GEHEEL, samen));      // zijn knieen en ellebogen staan daarin net anders
}

}  // namespace vletspel
