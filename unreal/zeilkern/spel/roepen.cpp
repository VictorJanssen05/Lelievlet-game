// Kiezen wat je roept, en hoe die lijst eruitziet.
#include "roepen.h"

#include "../net/afspraken.h"
#include "pad_namen.h"
#include "toetsen.h"

namespace vletspel {

namespace {
constexpr double EERST = 2.5, VERDER = 1.3;      // s na de laatste druk wordt er geroepen; de eerste keer moet je de lijst nog lezen
static_assert(ROEP_ZINNEN <= net::ROEPEN_MEEST);
}

std::string bordnaam(const std::string& naam, const std::string& roept) { return naam.empty() || roept.empty() ? naam : naam + ": " + roept; }

int RoepKeuze::volg(double dt, bool toets) {
	if (toets) {
		t = keus < 0 ? EERST : VERDER;
		keus = (keus + 1) % (ROEP_ZINNEN + 1);
		return -1;
	}
	if (keus < 0 || (t -= dt) > 0.0) return -1;
	const int zin = keus < ROEP_ZINNEN ? keus : -1;
	keus = -1;
	return zin;
}

void roep_lijst(Doek& d, const Meters& m, double breed, bool controller) {
	if (m.roept < 0) return;
	constexpr double B = 470.0, RIJ = 50.0;
	const double hoog = RIJ * (ROEP_ZINNEN + 1) + 142.0, x = breed * 0.62, y = 150.0, mx = x + B * 0.5;      // naast je boot, boven de windroos
	d.vak(x, y, B, hoog, kleur::DICHT);
	d.tekst(mx, y + 14.0, "Roepen", kleur::WIT, 36, 0);
	for (int i = 0; i <= ROEP_ZINNEN; i++) {
		const double ry = y + 66.0 + i * RIJ;
		if (i == m.roept) d.vak(x + 14.0, ry, B - 28.0, RIJ - 4.0, kleur::HOOFD, 10.0);
		d.tekst(mx, ry + 6.0, i < ROEP_ZINNEN ? ROEPEN_LIJST[i].zin : "Toch niets", i == m.roept ? kleur::WIT : kleur::DIM, 28, 0);
	}
	d.tekst(mx, y + hoog - 64.0, "Volgende: " + (controller ? pad_naam(PAD_OP) : toets_naam(ROEPEN)), kleur::GEEL, 24, 0);
	d.tekst(mx, y + hoog - 36.0, "Even wachten is roepen", kleur::DIM, 22, 0);
}

}  // namespace vletspel
