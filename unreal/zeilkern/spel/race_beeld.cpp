// Wat er bij een wedstrijd op het scherm komt: je plaats, wie voorrang heeft, en de uitslag.
#include "baan_scherm.h"
#include "hud_maat.h"
#include "scherm_delen.h"
#include "voorkeuren.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

using namespace zeil;
using namespace kleur;
using namespace wedstrijd;

static constexpr double START_S = 1.5;      // zo lang blijft "Start!" staan

static std::string plaats_tekst(int n) { return std::to_string(n) + "e"; }

/// De naam van een computerboot of een andere speler op het scherm, midden boven (x, y). Met breed (het scherm) schuift hij aan de rand naar binnen, zodat je alles kunt lezen.
std::vector<MeterDing> naambordje(const std::string& naam, uint32_t kleur, double x, double y, double breed) {
	Doek d;
	const double maat = 1.0 + 0.1 * wil(TEKST_MAAT), half = (tekst_breed(naam, 30.0) * 0.5 + 30.0) * maat + 12.0;
	if (x > 0.0 && x < breed && breed > half * 2.0) x = std::clamp(x, half, breed - half);
	d.pil(x, y - 52.0, naam, kleur, 30);
	schaal_dingen(d.uit, 0, x, y, maat);
	return d.uit;
}

/// Onder de balk: wachten op de start, en voorrang als er een boot aankomt.
void BaanScherm::race_balk(double x, double y, double b) {
	bool wijken = false;
	const std::string& raad = spel.raad(wijken);
	const auto* samen = spel.samen ? &*spel.samen : nullptr;
	if (samen && samen->fase == BaanSpel::Samen::WACHT) {
		doek.vak(x, y, b, 68, 0x1E5570F0, 18.0);
		doek.blok(midden, y + 14, b - 40, samen->wacht, WIT, 28, 0);
	}
	if (samen && samen->kijker && samen->fase == BaanSpel::Samen::VAREN && spel.zin_t <= 0.0) {
		doek.vak(x, y, b, 68, 0x1E5570F0, 18.0);
		doek.tekst(midden, y + 14, "Je kijkt mee. Bij de volgende ronde doe je mee.", WIT, 28, 0);
		return;
	}
	if (spel.zin_t <= 0.0 && !raad.empty() && wil_aan(VAARREGELS)) {
		const size_t regels = regels_van(raad, 28, b - 40).size();
		doek.vak(x, y, b, 34.0 + 28 * REGEL_HOOG * static_cast<double>(regels), wijken ? 0xA8621AF0 : 0x1E5570F0, 18.0);
		doek.blok(midden, y + 14, b - 40, raad, WIT, 28, 0);
	}
}

/// Links boven het kaartje: wie er voor ligt.
void BaanScherm::race_stand() {
	const auto stand = spel.stand();
	const double h = 44.0, hoog = 20.0 + h * static_cast<double>(stand.size()), top = 716.0 - hoog;
	doek.vak(28, top, 320, hoog, 0x0C1C29D8, 18.0);
	for (size_t i = 0; i < stand.size(); i++) {
		const double ry = top + 10.0 + h * static_cast<double>(i);
		doek.tekst(48, ry + 6, plaats_tekst(static_cast<int>(i) + 1), DIM, 26);
		doek.vak(100, ry + 12, 20, 20, stand[i].kleur, 10.0);
		doek.tekst(134, ry + 6, stand[i].naam, stand[i].jij ? GEEL : WIT, 26);
		if (stand[i].tijd >= 0.0) doek.tekst(332, ry + 8, tijd_tekst(stand[i].tijd), DIM, 22, 1);
	}
}

/// Groot in beeld: 3, 2, 1, Start!
void BaanScherm::race_aftellen() {
	const double na = spel.na_toeter();
	if (na < -3.0 || na > START_S) return;
	const std::string tekst = na < 0.0 ? std::to_string(static_cast<int>(std::ceil(-na))) : "Start!";
	const double maat = 150.0, b = std::fmax(210.0, tekst_breed(tekst, maat) + 90.0);
	doek.vak(midden - b * 0.5, 330, b, 210, ACHTER, 40.0);
	doek.tekst(midden, 342, tekst, na < 0.0 ? GEEL : WIT, maat, 0);
}

/// Na een ronde van samen zeilen.
void BaanScherm::race_tussen() {
	if (!spel.samen || spel.samen->fase != BaanSpel::Samen::UITSLAG) return;
	constexpr double BB = 1000.0;
	doek.vak(midden - BB * 0.5, 215, BB, 640, DICHT, 26.0);
	doek.tekst(midden, 245, "Uitslag", WIT, 56, 0);
	doek.tekst(midden, 326, "Zo begint de volgende ronde", DIM, 28, 0);
	race_uitslag(170.0, BB);
}

void BaanScherm::race_uitleg(double x, double y) {
	sterren_rij(doek, x + 14, y + 16, 12, spel.voorsprong > 0 ? 2 : 3);
	doek.tekst(x + 100, y, "als je eerste wordt", DIM, 26);
	doek.tekst(x, y + 42, "Let op de voorrang: een fout kost 10 seconden.", DIM, 24);
}

void BaanScherm::race_uitslag(double y, double b) {
	const auto stand = spel.stand();
	const double x = midden - b * 0.5 + 220.0, breed = b - 440.0;
	double ry = y + 226.0;
	for (size_t i = 0; i < stand.size(); i++, ry += 62.0) {
		doek.vak(x, ry, breed, 54, stand[i].jij ? 0x2C7D43FF : KNOP, 14.0);
		doek.tekst(x + 24, ry + 10, plaats_tekst(static_cast<int>(i) + 1), WIT, 30);
		doek.vak(x + 92, ry + 16, 22, 22, stand[i].kleur, 11.0);
		doek.tekst(x + 130, ry + 10, stand[i].naam, WIT, 30);
		doek.tekst(x + breed - 24, ry + 10, stand[i].tijd >= 0.0 ? tijd_tekst(stand[i].tijd) : stand[i].gestopt ? "niet binnen" : "vaart nog", stand[i].tijd >= 0.0 ? WIT : DIM, 30, 1);
	}
	if (spel.verloop().straf > 0.0) doek.tekst(midden, ry + 6, "Bij jouw tijd zit " + std::to_string(static_cast<int>(spel.verloop().straf)) + " s straf", GEEL, 24, 0);
}

}  // namespace vletspel
