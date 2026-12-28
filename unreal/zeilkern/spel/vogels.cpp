// Welke vogel wanneer roept, en waar hij zit.
#include "vogels.h"

#include <algorithm>
#include <cmath>

#include "klanken.h"
#include "zwanen.h"

namespace vletspel {

// Soorten die in de zomer echt langs de plas en het Veluwemeer zitten. De karekiet zingt in het riet, ook 's nachts; de halsbandparkiet hoort bij Rotterdam.
const std::vector<VogelSoort> VOGELS = {
	{"karekiet", 4, V_RIET, {2.5, 2.5, 3.0, 0.6}, 4, 8.0, 70.0, 0.34, false},
	{"meerkoet", 4, V_WATER, {1.6, 1.4, 1.0, 0.25}, 4, 15.0, 110.0, 0.40, false},
	{"eend", 4, V_WATER, {1.2, 1.2, 0.8, 0.2}, 2, 0.0, 120.0, 0.42, false, WaterVogel::EEND},
	{"gans", 4, V_WATER, {0.6, 0.8, 0.5, 0.1}, 3, 0.0, 150.0, 0.50, false, WaterVogel::GANS},
	{"zwaan", 1, V_WATER, {0.8, 0.8, 0.4, 0.0}, 2, 0.0, 45.0, 0.26, false, WaterVogel::ZWAAN},      // de knobbelzwaan bromt alleen zacht
	{"reiger", 3, V_WATER, {0.15, 0.25, 0.3, 0.1}, 2, 0.0, 130.0, 0.46, false, WaterVogel::REIGER},
	{"merel", 5, V_BOOM, {0.8, 2.2, 3.0, 0.0}, 6, 15.0, 160.0, 0.50, false},
	{"koolmees", 3, V_BOOM, {1.6, 0.8, 0.0, 0.0}, 3, 12.0, 120.0, 0.34, false},
	{"tjiftjaf", 2, V_BOOM, {1.4, 0.8, 0.0, 0.0}, 2, 12.0, 130.0, 0.36, false},
	{"halsbandparkiet", 3, V_BOOM, {0.8, 1.0, 0.2, 0.0}, 2, 20.0, 160.0, 0.42, true},
	{"bosuil", 2, V_BOOM, {0.0, 0.0, 0.15, 0.6}, 2, 50.0, 200.0, 0.55, false},
	{"geit", 2, V_WATER, {0.7, 0.4, 0.1, 0.0}, 2, 0.0, 260.0, 0.50, true, BOERDERIJ},      // kinderboerderij De Kraal
	{"schaap", 1, V_WATER, {0.4, 0.3, 0.1, 0.0}, 2, 0.0, 260.0, 0.50, true, BOERDERIJ},
	{"haan", 3, V_WATER, {0.35, 0.1, 0.0, 0.0}, 2, 0.0, 400.0, 0.62, true, BOERDERIJ},
	{"kerkklok", 1, V_LUCHT, {0.12, 0.12, 0.0, 0.0}, 1, 0.0, 2600.0, 5.0, true, KERK},      // hoe vaak ze luiden is een aanname
	{"kokmeeuw", 4, V_LUCHT, {1.2, 0.9, 0.2, 0.0}, 3, 25.0, 130.0, 0.50, false},
	{"zilvermeeuw", 1, V_LUCHT, {0.35, 0.3, 0.05, 0.0}, 1, 40.0, 180.0, 0.60, false},
	{"ganzen", 1, V_LUCHT, {0.10, 0.25, 0.20, 0.0}, 1, 60.0, 200.0, 0.70, false},
};

double Vogels::r() {
	zaad = zaad * 1664525U + 1013904223U;
	return static_cast<double>(zaad >> 8) / 16777216.0;
}

double Vogels::pauze(double keer) { return -std::log(std::max(1.0 - r(), 1e-6)) * 60.0 / keer; }

Vogels::Vogels() : lijst(VOGELS.size()) {}

bool Vogels::zoek(const VogelSoort& s, const Punt& oor, const Waar& waar, const std::vector<Dier>& dieren, Een& e) {
	e.wie = -1;
	if (s.dier >= 0) {
		int n = 0;
		for (size_t k = 0; k < dieren.size(); k++) {
			const Dier& d = dieren[k];
			if (d.soort != s.dier || std::hypot(d.plek.x - oor.x, d.plek.z - oor.z) > s.tot) continue;
			if (r() * ++n < 1.0) e.wie = static_cast<int>(k);      // elk evenveel kans
		}
		return n > 0;
	}
	for (int keer = 0; keer < 24; keer++) {
		const double hoek = r() * 6.283185307179586, ver = s.van + (s.tot - s.van) * r();
		const double x = oor.x + std::cos(hoek) * ver, z = oor.z + std::sin(hoek) * ver;
		if (!waar(s.waar, x, z)) continue;
		e.plek = {x, s.waar == V_BOOM ? 6.0 : s.waar == V_LUCHT ? 15.0 + 15.0 * r() : 0.5, z};
		return true;
	}
	return false;
}

void Vogels::verder(const Punt& oor, int dag, bool stad, double wind, const Waar& waar, const std::vector<Dier>& dieren, double dt, std::vector<VogelRoep>& uit) {
	if (dt <= 0.0) return;
	const double stil = 1.0 - 0.8 * std::clamp((wind - 6.0) / 7.0, 0.0, 1.0);
	for (size_t k = 0; k < lijst.size(); k++) {
		const VogelSoort& s = VOGELS[k];
		Een& e = lijst[k];
		const double keer = s.stad && !stad ? 0.0 : s.keer[std::clamp(dag, 0, 3)] * stil;
		if (keer <= 0.0) {
			e = Een();
			continue;
		}
		if (s.dier >= 0) {      // hij schrikt van een boot
			int wie = -1;
			for (size_t d = 0; d < dieren.size(); d++) if (dieren[d].soort == s.dier && dieren[d].schrikt && std::hypot(dieren[d].plek.x - oor.x, dieren[d].plek.z - oor.z) < 45.0) wie = static_cast<int>(d);
			if (wie >= 0 && !e.schrok && r() < 0.6) {
				e.wie = wie;
				e.nog = 1 + static_cast<int>(r() * s.roepen);
				e.wacht = 0.01 + 0.8 * r();
			}
			e.schrok = wie >= 0;
		}
		if (e.wacht <= 0.0 && e.nog == 0) e.wacht = pauze(keer);      // net begonnen, of een ander dagdeel
		e.wacht -= dt;
		if (e.wacht > 0.0) continue;
		if (e.nog == 0) {
			if (!zoek(s, oor, waar, dieren, e)) {      // hier zit hij niet: straks nog eens kijken
				e.wacht = 5.0 + 10.0 * r();
				continue;
			}
			e.nog = 1 + static_cast<int>(r() * s.roepen);
		}
		if (e.wie >= static_cast<int>(dieren.size())) {      // er zijn geen vogels meer: een les of wedstrijd begon
			e = Een();
			continue;
		}
		if (e.wie >= 0) e.plek = dieren[e.wie].plek;
		const double ver = std::hypot(e.plek.x - oor.x, e.plek.y - oor.y, e.plek.z - oor.z);
		if (ver > s.tot * 1.5) {      // je bent weggevaren
			e = Een();
			continue;
		}
		const int nr = 1 + std::min(static_cast<int>(r() * s.aantal), s.aantal - 1);
		uit.push_back({&s, nr, s.hard * 2.0 * afstand_deel(ver, 14.0) * (0.8 + 0.4 * r()), s.dier == KERK ? 1.0 : 0.96 + 0.08 * r(), e.plek});
		e.nog--;
		e.wacht = e.nog > 0 ? (s.waar == V_WATER ? 1.5 + 4.0 * r() : 6.0 + 6.0 * r()) : pauze(keer);
	}
}

}  // namespace vletspel
