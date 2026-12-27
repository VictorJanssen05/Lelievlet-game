// De houding van de stuurman bij elke stand van het roer, en vloeiend van de ene hand naar de andere.
#include "stuurman.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr double OVERPAK = 0.55;      // s om van hand te wisselen
constexpr double SPELING = 0.02;      // zoveel voorbij het wisselpunt, anders blijft hij heen en weer pakken
}

void Stuurman::volg(double dt, const Lijf& mal, const AanBoord::Boot& boot, double roer, int kant) {
	const bool sprong = kant != nu_kant;
	const AanBoord::Kant& k = boot.kant[static_cast<size_t>(kant)];
	const size_t laatste = k.roer.size() - 1;
	size_t i = 0;
	while (i + 1 < laatste && k.roer[i + 1] < roer) i++;
	double f = k.roer[i + 1] > k.roer[i] ? std::clamp((roer - k.roer[i]) / (k.roer[i + 1] - k.roer[i]), 0.0, 1.0) : 0.0;
	int hand = k.hand[f < 0.5 ? i : i + 1];
	if (!sprong && hand != nu_hand) {
		// net voorbij het wisselpunt blijft hij nog even staan met de oude hand
		size_t w = 0;
		while (w < laatste && k.hand[w] == k.hand[w + 1]) w++;
		if (w < laatste && std::fabs(roer - k.roer[w]) < SPELING) {
			hand = nu_hand;
			i = w;
			f = k.hand[w] == hand ? 0.0 : 1.0;
		}
	}
	if (k.hand[i] != k.hand[i + 1]) f = k.hand[i] == hand ? 0.0 : 1.0;      // nooit halverwege twee handen
	const bool wissel = !sprong && hand != nu_hand;
	if (sprong) over = 0.0;

	const AanBoord::Stand &a = k.stand[i], &b = k.stand[i + 1];
	const float fb = static_cast<float>(f);
	std::vector<float> wil(a.size());
	for (size_t q = 0; q < a.size(); q++) wil[q] = a[q] + (b[q] - a[q]) * fb;
	std::array<double, 3> los{};
	for (size_t q = 0; q < 3; q++) los[q] = k.vrij[i][q] + (k.vrij[i + 1][q] - k.vrij[i][q]) * f;
	std::array<double, 3> vast = mal.palm_in(wil, hand);
	if (wissel) {
		van = nu;
		for (size_t q = 0; q < 3; q++) {
			vrij_rest[q] = vrij[q] - los[q];
			greep_rest[q] = greep[q] - vast[q];
		}
		over = 1.0;
	} else {
		over = std::max(0.0, over - dt / OVERPAK);
	}
	const double r = over * over * (3.0 - 2.0 * over);
	if (r > 0.0) {
		wil = mal.tussen(van, wil, 1.0 - r);
		for (size_t q = 0; q < 3; q++) {
			los[q] += vrij_rest[q] * r;
			vast[q] += greep_rest[q] * r;
		}
	}
	nu = std::move(wil);
	vrij = los;
	greep = vast;
	nu_kant = kant;
	nu_hand = hand;
}

}  // namespace vletspel
