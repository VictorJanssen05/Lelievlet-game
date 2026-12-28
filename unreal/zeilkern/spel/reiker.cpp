// Ergens bij reiken vanaf de bank (reiker.h).
#include "reiker.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"
#include "vuist.h"

namespace vletspel {

namespace {
constexpr double ARM = 0.44;                    // m van zijn schouder: verder schuift en leunt hij erheen
constexpr double SCHOUDER = 0.43;               // m boven zijn heupen
constexpr double SCHOUDER_OPZIJ = 0.17;
constexpr double DRAAIT = 0.70, DIEPST = 1.50;  // rad, hoogstens
constexpr double BUIGT = 3.0;                   // rad/s, hoogstens
}

std::vector<float> Reiker::reik(double dt, Lijf& lijf, const std::vector<float>& zat, const std::array<double, 3>& daar, int hand, double f, double schuift, double bukt, const std::vector<float>* dicht) {
	const std::array<double, 3> heup = lijf.heup_in(zat);
	Verzet v;
	const double nu = std::atan2(-zat[8], zat[6]);      // waar hij heen kijkt
	// waar zijn schouder is als hij zoveel gedraaid is, en hoe ver het vandaar nog is
	const auto van_schouder = [&](double draai) {
		const double zij = hand == 0 ? SCHOUDER_OPZIJ : -SCHOUDER_OPZIJ, h = nu + draai;
		return std::array<double, 3>{daar[0] - heup[0] + zij * std::sin(h), daar[1] - heup[1] - SCHOUDER, daar[2] - heup[2] + zij * std::cos(h)};
	};
	double wijst = std::remainder(std::atan2(heup[2] - daar[2], daar[0] - heup[0]) - nu, zeil::GD_TAU);      // hoe ver opzij van hem het is, links is meer
	if (hand == 0 && wijst < -1.57) wijst += zeil::GD_TAU;      // wat achter hem is, daar draait hij zich naartoe over de schouder van die hand
	if (hand == 1 && wijst > 1.57) wijst -= zeil::GD_TAU;
	v.draai = std::clamp(wijst, -DRAAIT, DRAAIT) * f;
	std::array<double, 3> weg = van_schouder(v.draai);
	const double ver = std::hypot(weg[0], weg[1], weg[2]), tekort = std::max(0.0, ver - ARM), schuif = std::clamp(weg[2] * tekort / std::max(ver, ARM), -schuift, schuift);
	v.schuif[2] = schuif * f;
	weg[2] -= schuif;
	const double voor = zeil::smoothstep(0.1, 0.7, std::cos(wijst - v.draai));      // naar iets achter hem buigt hij niet voorover
	v.buk = voor * std::clamp(1.3 * std::max(0.0, tekort - 0.5 * schuift) - 1.7 * std::min(0.0, weg[1] + 0.20), bukt * std::min(1.0, std::fabs(schuif) / 0.3), 1.15) * f;
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> enkel = lijf.enkel_in(zat, k);
		std::copy(enkel.begin(), enkel.end(), v.enkel[k]);
	}
	Verzet::Hand& h = v.hand[hand];
	h.f = f;
	h.knik = f;
	h.plek = daar;
	if (dicht && !dicht->empty()) {
		vuist = *dicht;
		draai_vuist(lijf, vuist, hand, weg, {0.0, 1.0, 0.0});
		h.zoals = &vuist;
	}
	std::vector<float> uit = lijf.verzet(zat, v);
	for (int keer = 0; keer < 5; keer++) {      // komt hij er nog niet bij, dan buigt hij verder
		const std::array<double, 3> palm = lijf.palm_in(uit, hand);
		const double mis = std::hypot(daar[0] - palm[0], daar[1] - palm[1], daar[2] - palm[2]);
		v.buk = std::min(DIEPST, v.buk + 1.6 * voor * mis * f * f * f);      // zolang zijn hand nog onderweg is, telt dat niet mee
		v.schuif[2] = std::clamp(v.schuif[2] + 0.9 * (daar[2] - palm[2]) * f * f * f, -schuift, schuift);
		uit = lijf.verzet(zat, v);
	}
	buk += std::clamp(v.buk - buk, -BUIGT * dt, BUIGT * dt);      // zijn hand mag snel, zijn rug gaat rustiger
	v.buk = buk;
	return lijf.verzet(zat, v);
}

}  // namespace vletspel
