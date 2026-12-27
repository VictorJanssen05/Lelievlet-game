// De houding van de stuurman bij elke stand van het roer, en vloeiend van de ene hand naar de andere.
#include "stuurman.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace vletspel {

namespace {
constexpr double OVERPAK = 0.35;      // s om van hand te wisselen
constexpr double SPELING = 0.02;      // zoveel voorbij het wisselpunt, anders blijft hij heen en weer pakken
}

bool Stuurman::lees(const std::string& bin) {
	aantal = 0;
	int nh = 0;
	for (const Deel& d : delen) {
		aantal += d.punten;
		nh += d.hoeken;
	}
	const size_t n = static_cast<size_t>(aantal), np = (n + 1) * 3, nn = n * 3;
	size_t standen = 0;
	for (const Kant& k : kanten) {
		if (k.roer.empty() || k.roer.size() != k.hand.size()) return false;
		standen += k.roer.size();
	}
	if (aantal == 0 || kanten.size() != 2 || bin.size() != standen * (np * 2 + nn) + n * 8 + static_cast<size_t>(nh) * 4) return false;
	const char* p = bin.data();
	const auto pak = [&](void* doel, size_t bytes) {
		std::memcpy(doel, p, bytes);
		p += bytes;
	};
	std::vector<std::vector<Vorm>> nieuw(2);
	for (size_t k = 0; k < 2; k++) {
		nieuw[k].resize(kanten[k].roer.size());
		for (Vorm& v : nieuw[k]) {
			v.plek.resize(np);
			v.normaal.resize(nn);
			// in de volgorde van het bestand: plekken, de vrije hand, normalen
			pak(v.plek.data(), np * 2);
			pak(v.normaal.data(), nn);
		}
	}
	vormen = std::make_shared<const std::vector<std::vector<Vorm>>>(std::move(nieuw));
	plaatje.resize(n * 2);
	pak(plaatje.data(), n * 8);
	hoeken.resize(static_cast<size_t>(nh));
	pak(hoeken.data(), static_cast<size_t>(nh) * 4);
	int h = 0;
	for (const Deel& d : delen) {
		for (int i = 0; i < d.hoeken; i++, h++) {
			if (hoeken[static_cast<size_t>(h)] < 0 || hoeken[static_cast<size_t>(h)] >= d.punten) return false;
		}
	}
	plek.assign(np, 0.0f);
	rest.assign(np, 0.0f);
	normaal.assign(nn, 0.0f);
	nu_kant = nu_hand = -1;
	return true;
}

bool Stuurman::volg(double dt, double roer, int kant) {
	if (!vormen) return false;
	const bool sprong = kant != nu_kant;
	if (!sprong && over <= 0.0 && std::fabs(roer - vorig_roer) < 2e-4) return false;
	const Kant& k = kanten[static_cast<size_t>(kant)];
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

	const Vorm &a = (*vormen)[static_cast<size_t>(kant)][i], &b = (*vormen)[static_cast<size_t>(kant)][i + 1];
	const float fa = static_cast<float>((1.0 - f) / per_meter), fb = static_cast<float>(f / per_meter);
	if (wissel) {
		rest = plek;
		for (size_t q = 0; q < plek.size(); q++) rest[q] -= a.plek[q] * fa + b.plek[q] * fb;
		over = 1.0;
	} else {
		over = std::max(0.0, over - dt / OVERPAK);
	}
	const float r = static_cast<float>(over * over * (3.0 - 2.0 * over));
	for (size_t q = 0; q < plek.size(); q++) plek[q] = a.plek[q] * fa + b.plek[q] * fb + rest[q] * r;
	const float na = static_cast<float>((1.0 - f) / 127.0), nb = static_cast<float>(f / 127.0);
	for (size_t q = 0; q < normaal.size(); q++) normaal[q] = a.normaal[q] * na + b.normaal[q] * nb;
	vorig_roer = roer;
	nu_kant = kant;
	nu_hand = hand;
	return true;
}

}  // namespace vletspel
