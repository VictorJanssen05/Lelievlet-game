// Wat er bij een wedstrijd op het scherm komt: je plaats, wie voorrang heeft, en de uitslag.
#include "baan_scherm.h"
#include "scherm_delen.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;
using namespace wedstrijd;

extern const uint32_t BOOT_KLEUR[];
const uint32_t BOOT_KLEUR[Race::MAX_BOTEN] = {0xD8493AFF, 0x3D7FD6FF, 0xF08A2CFF, 0xEDE2CCFF};      // zelfde volgorde als hun namen

static std::string plaats_tekst(int n) { return std::to_string(n) + "e"; }
static uint32_t kleur_van(const std::string& naam, const Race& r) {
	for (size_t i = 0; i < r.boten.size(); i++) if (r.boten[i].naam == naam) return BOOT_KLEUR[i];
	return WIT;
}

/// De naam van een computerboot op het scherm, midden boven (x, y). nr: de hoeveelste.
std::vector<MeterDing> naambordje(const std::string& naam, int nr, double x, double y) {
	Doek d;
	d.pil(x, y - 52.0, naam, BOOT_KLEUR[nr % Race::MAX_BOTEN], 30);
	return d.uit;
}

/// Onder de balk: voorrang als er een boot aankomt, en links wie er voor ligt.
void BaanScherm::race_balk(double x, double y, double b) {
	const RaceSpel& r = *spel.wedstrijd();
	if (spel.zin_t <= 0.0 && !r.scheids.raad.empty()) {
		doek.vak(x, y, b, 68, r.scheids.raad_wijken ? 0xA8621AF0 : 0x1E5570F0, 18.0);
		doek.blok(midden, y + 14, b - 40, r.scheids.raad, WIT, 28, 0);
	}
	const auto stand = r.race.stand(spel.verloop(), spel.plek());
	const double h = 44.0, hoog = 20.0 + h * static_cast<double>(stand.size()), top = 716.0 - hoog;
	doek.vak(28, top, 320, hoog, 0x0C1C29D8, 18.0);
	for (size_t i = 0; i < stand.size(); i++) {
		const double ry = top + 10.0 + h * static_cast<double>(i);
		doek.tekst(48, ry + 6, plaats_tekst(static_cast<int>(i) + 1), DIM, 26);
		doek.vak(100, ry + 12, 20, 20, kleur_van(stand[i].naam, r.race), 10.0);
		doek.tekst(134, ry + 6, stand[i].naam, stand[i].jij ? GEEL : WIT, 26);
		if (stand[i].tijd >= 0.0) doek.tekst(332, ry + 8, tijd_tekst(stand[i].tijd), DIM, 22, 1);
	}
}

void BaanScherm::race_uitleg(double x, double y) {
	sterren_rij(doek, x + 14, y + 16, 12, 3);
	doek.tekst(x + 100, y, "als je eerste wordt", DIM, 26);
	doek.tekst(x, y + 42, "Let op de voorrang: een fout kost 10 seconden.", DIM, 24);
}

void BaanScherm::race_uitslag(double y, double b) {
	const RaceSpel& r = *spel.wedstrijd();
	const auto stand = r.race.stand(spel.verloop(), spel.plek());
	const double x = midden - b * 0.5 + 220.0, breed = b - 440.0;
	double ry = y + 226.0;
	for (size_t i = 0; i < stand.size(); i++, ry += 62.0) {
		doek.vak(x, ry, breed, 54, stand[i].jij ? 0x2C7D43FF : KNOP, 14.0);
		doek.tekst(x + 24, ry + 10, plaats_tekst(static_cast<int>(i) + 1), WIT, 30);
		doek.vak(x + 92, ry + 16, 22, 22, kleur_van(stand[i].naam, r.race), 11.0);
		doek.tekst(x + 130, ry + 10, stand[i].naam, WIT, 30);
		doek.tekst(x + breed - 24, ry + 10, stand[i].tijd >= 0.0 ? tijd_tekst(stand[i].tijd) : "vaart nog", stand[i].tijd >= 0.0 ? WIT : DIM, 30, 1);
	}
	if (spel.verloop().straf > 0.0) doek.tekst(midden, ry + 6, "Bij jouw tijd zit " + std::to_string(static_cast<int>(spel.verloop().straf)) + " s straf", GEEL, 24, 0);
}

}  // namespace vletspel
