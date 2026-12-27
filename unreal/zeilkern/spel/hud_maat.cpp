// Blokken van de tekenlijst groter maken.
#include "hud_maat.h"

#include <algorithm>

#include "voorkeuren.h"

namespace vletspel {

constexpr double PAST = 1600.0;      // breedte waarbij gewone blokken precies ruim naast elkaar staan

double hud_maat(double breed) { return std::max(1.0, std::min(1.0 + 0.1 * wil(TEKST_MAAT), breed / PAST)); }

void hud_groot(std::vector<MeterDing>& uit, size_t van, HudPlek plek, double breed) {
	const double ax = plek == MIDDENBOVEN ? breed * 0.5 : plek == RECHTSONDER || plek == RECHTSBOVEN ? breed - HUD_RAND : HUD_RAND;
	const double ay = plek == LINKSBOVEN || plek == RECHTSBOVEN ? HUD_RAND : plek == MIDDENBOVEN ? HUD_BOVEN : HUD_ONDER;
	schaal_dingen(uit, van, ax, ay, hud_maat(breed));
}

void schaal_dingen(std::vector<MeterDing>& uit, size_t van, double ax, double ay, double maat) {
	if (maat == 1.0) return;
	const auto k = static_cast<float>(maat);
	for (size_t i = van; i < uit.size(); i++) {
		MeterDing& d = uit[i];
		const bool vlak = d.soort == MeterDing::VAK || d.soort == MeterDing::PLAATJE;      // daarvan zijn de laatste twee breedte en hoogte
		for (size_t p = 0; p < d.punten.size(); p++) {
			const float a = vlak && p >= 2 ? 0.0f : static_cast<float>(p % 2 ? ay : ax);
			d.punten[p] = a + (d.punten[p] - a) * k;
		}
		d.maat *= k;
	}
}

}  // namespace vletspel
