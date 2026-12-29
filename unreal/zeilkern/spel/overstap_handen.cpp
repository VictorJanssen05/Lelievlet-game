// Wat iemand die van kant wisselt met zijn handen doet: de helmstok blijft altijd in een hand, en de schoot gaat naar de andere.
#include "overstap.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"
#include "../wal/lijf_reken.h"

namespace vletspel {

namespace {
constexpr double OVERPAK = 0.50;                      // s om een hand te verplaatsen
constexpr double LOS = 0.62;                          // zo ver onderweg laat zijn oude hand de helmstok los; de nieuwe had hem toen al
constexpr double NAAST = 0.09;                        // m tussen twee handen aan dezelfde helmstok
double glad(double a, double b, double x) { return zeil::smoothstep(a, b, x); }
}

/// De plek op de helmstok die het dichtst bij zijn schouder is.
void Overstap::pak_stok(const Zitplaats& z, const std::array<double, 3>& heup, const Omgeving& om) {
	if (om.roer_as[0] == 0.0 && om.roer_as[1] == 0.0) {
		for (size_t k = 0; k < 3; k++) stok_nu[k] = z.stok[0][k] + (z.stok[1][k] - z.stok[0][k]) * plek;
		return;
	}
	const lijf_reken::Draai om_as(om.roer_as, om.roer_hoek, om.roer);
	const auto op = [&](double x) {
		float b[12] = {};
		const std::array<double, 3> q = z.helm.punt(x);
		for (size_t k = 0; k < 3; k++) b[9 + k] = static_cast<float>(om.roer[k] + q[k]);
		om_as.zet(b);
		return std::array<double, 3>{b[9], b[10], b[11]};
	};
	const std::array<double, 3> a = op(z.helm.begin), e = op(z.helm.eind), schouder{heup[0] - 0.10, heup[1] + 0.45, heup[2]};
	const double stok_lang = z.helm.eind - z.helm.begin;
	double lang = 0.0, ver = 0.0;
	for (size_t k = 0; k < 3; k++) {
		langs[k] = (e[k] - a[k]) / stok_lang;
		lang += langs[k] * langs[k];
		ver += (schouder[k] - a[k]) * langs[k];
	}
	ver = std::clamp(ver / lang, 0.0, stok_lang);
	for (size_t k = 0; k < 3; k++) stok_nu[k] = a[k] + langs[k] * ver;
}

void Overstap::stuurhanden(double dt, bool meteen, const Zitplaats& z, Verzet& v) {
	std::array<double, 3> schoot{};
	for (size_t k = 0; k < 3; k++) schoot[k] = z.vrij[0][k] + (z.vrij[1][k] - z.vrij[0][k]) * plek;
	schoot[0] += v.schuif[0];
	schoot[1] += v.schuif[1];
	bool houdt[2];
	for (int k = 0; k < 2; k++) {
		const bool begin = z.hand[0] == k, einde = z.hand[1] == k;
		houdt[k] = plek <= 0.0 ? begin : plek >= 1.0 ? einde : (begin && plek < LOS) || (einde && plek > 1.0 - LOS);
	}
	for (int k = 0; k < 2; k++) {
		const bool blijft = houdt[k] || (pak[k] > 0.95 && pak[1 - k] < 0.95);      // pas loslaten als zijn andere hand hem heeft
		pak[k] = meteen ? (houdt[k] ? 1.0 : 0.0) : pak[k] + std::clamp((blijft ? 1.0 : 0.0) - pak[k], -dt / OVERPAK, dt / OVERPAK);
	}
	for (int k = 0; k < 2; k++) {
		const double f = glad(0.0, 1.0, pak[k]), samen = pak[0] > 0.0 && pak[1] > 0.0 ? glad(0.0, 1.0, std::min(pak[0], pak[1])) : 0.0;
		Verzet::Hand& h = v.hand[k];
		h.f = 1.0;
		h.knik = 1.0;
		h.zoals = nullptr;
		for (size_t as = 0; as < 3; as++) h.plek[as] = schoot[as] + (stok_nu[as] + langs[as] * (k == 0 ? -0.5 : 0.5) * NAAST * samen - schoot[as]) * f;
		const double boog = std::sin(3.14159265358979 * pak[k]);      // met een boogje voor zijn buik langs, niet vlak onder zijn oksel door
		h.plek[0] += 0.10 * boog;
		h.plek[1] -= 0.14 * boog;
		const double w = trek * (1.0 - f);      // aantrekken of vieren: die hand gaat heen en weer
		h.plek[0] += 0.09 * w * std::sin(klok * 7.0);
		h.plek[1] += 0.05 * w * std::cos(klok * 7.0);
	}
}

void Overstap::fokhanden(double dt, bool meteen, const Lijf& lijf, const Zitplaats& z, const std::array<double, 3>& heup, Verzet& v) {
	const int aan = plek > 0.5 ? 1 : 0;
	const bool mag = staat <= 0.0 && !steekt_over && rust <= 0.0 && std::fabs(doel - plek) < 0.35 && buk < 0.3;
	const double kant = std::clamp(5.0 * (plek - 0.5), -1.0, 1.0), draai = v.draai + kant * 0.12;
	for (int k = 0; k < 2; k++) {
		const bool houdt = mag && z.hand[aan] == k;
		pak[k] = meteen ? (houdt ? 1.0 : 0.0) : pak[k] + std::clamp((houdt ? 1.0 : 0.0) - pak[k], -dt / OVERPAK, dt / OVERPAK);
		if (pak[k] <= 0.0) continue;
		vast[k] = true;
		const double voor = 0.36 + 0.10 * trek * std::sin(klok * 7.0) - 0.06 * hang, omhoog = 0.20 + 0.05 * trek * std::cos(klok * 7.0), zij = k == 0 ? -0.09 : 0.09;
		const double c = std::cos(draai), s = std::sin(draai);
		v.hand[k].f = v.hand[k].knik = glad(0.0, 1.0, pak[k]);
		v.hand[k].plek = {heup[0] + c * voor + s * zij, heup[1] + omhoog, heup[2] - s * voor + c * zij};
		v.hand[k].zoals = z.greep[1 - k];      // aan bakboord houdt hij de schoot rechts vast, aan stuurboord links
	}
}

}  // namespace vletspel
