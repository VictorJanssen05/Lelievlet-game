// De schermen van de zeillessen tekenen: lijst, uitleg, vraag, uitslag en pauze.
#include <cmath>

#include "les_scherm.h"
#include "les_tekening.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;
using lessen::Leerlijn;

static constexpr double KAART_B = 1180.0, KAART_H = 700.0, KOLOM = 614.0;

void LesScherm::teken() {
	switch (wat) {
		case LIJST: teken_lijst(); break;
		case UITSLAG:
		case DIPLOMA: teken_uitslag(); break;
		case PAUZE: teken_pauze(); break;
		default: teken_kaart(); break;
	}
}

/// Drie sterren; met groei verschijnen ze één voor één.
void LesScherm::sterren_rij(double x, double y, double r, int aantal, bool groei) {
	for (int i = 0; i < 3; i++) {
		const double f = i >= aantal ? 0.0 : groei ? clampf((t - 0.25 - i * 0.35) * 4.0, 0.0, 1.0) : 1.0;
		const double maat = r * (groei && f > 0.0 ? 1.0 + 0.35 * std::sin(GD_PI * f) : 1.0), mx = x + i * r * 2.3;
		std::vector<float> p{static_cast<float>(mx), static_cast<float>(y)};
		for (int k = 0; k <= 10; k++) rond(p, mx, y, maat * (k % 2 == 0 ? 1.0 : 0.45), k * 36.0);
		doek.vlak(p, f > 0.0 ? GEEL : LEEG);
	}
}

void LesScherm::teken_lijst() {
	const double x = 36.0, b = KOLOM - 72.0;
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	doek.tekst(x + 8, 22, "Zeillessen", WIT, 52);
	const double tb = (b - 3 * 12.0) / 4.0;
	for (int n = 1; n <= Leerlijn::NIVEAUS; n++) {
		const double tx = x + (n - 1) * (tb + 12.0);
		const bool open = spel.lijn.niveau_open(n);
		knoppen.vlak(doek, NIVEAU + n, tx, 98, tb, 70, n == niveau ? Knoppen::HOOFD : Knoppen::GEWOON);
		doek.tekst(tx + tb * 0.5, 104, "WSA " + std::to_string(n), open ? WIT : DIM, 28, 0);
		doek.tekst(tx + tb * 0.5, 137, spel.lijn.heeft_diploma(n) ? "gehaald" : open ? "open" : "dicht", spel.lijn.heeft_diploma(n) ? GEEL : DIM, 20, 0);
	}
	const Variant rijen = spel.lijn.lessen_van(niveau);
	const double ruimte = 974.0 - 188.0, h = minf(66.0, ruimte / static_cast<double>(rijen.size()) - 6.0);
	double y = 188.0;
	int i = 0;
	for (const Variant& l : rijen) {
		const bool open = spel.lijn.les_open(l);
		knoppen.vlak(doek, LES + i++, x, y, b, h);
		doek.plaatje(x + 16, y + h * 0.16, h * 0.68, tekst(l["icoon"]));
		doek.tekst(x + h + 16, y + h * 0.5 - 17, tekst(l["titel"]), open ? WIT : DIM, 27);
		if (open) sterren_rij(x + b - 84, y + h * 0.5, 13, spel.lijn.sterren(tekst(l["id"])), false);
		else doek.tekst(x + b - 20, y + h * 0.5 - 13, "eerst de lessen", DIM, 20, 1);
		y += h + 6.0;
	}
	knoppen.knop(doek, TERUG, x, 990, b, 66, "Terug", "terug");
	// naast de kolom: wat deze les is
	const int nr = knoppen.gekozen - LES;
	if (nr < 0 || nr >= rijen.size()) return;
	const Variant& l = rijen[nr];
	const double kx = KOLOM + 40.0;
	doek.vak(kx, 850, 700, 180, DICHT, 22.0);
	doek.tekst(kx + 34, 876, tekst(l["titel"]), WIT, 40);
	doek.blok(kx + 34, 934, 640, spel.lijn.les_open(l) ? tekst(l["kort"]) : "Haal eerst alle lessen, dan gaat het examen open.", DIM, 29);
}

void LesScherm::vaar_knoppen(double x, double y) {
	const bool examen = Leerlijn::is_examen(les);
	const double b = 330.0;
	if (!examen) knoppen.knop(doek, KIJK, x - 2 * b - 20, y, b, 84, "Doe het voor", "camera");
	knoppen.knop(doek, VAREN, x - b, y, b, 84, examen ? "Examen varen" : "Zelf varen", "zeilboot", Knoppen::HOOFD);
}

/// Uitleg, vraag of antwoord: links het plaatje, rechts de tekst, onder de knoppen.
void LesScherm::teken_kaart() {
	const double x = midden - KAART_B * 0.5, y = 190.0, rechts = x + KAART_B - 40.0, onder = y + KAART_H - 116.0;
	doek.vak(x, y, KAART_B, KAART_H, DICHT, 26.0);
	const Variant& uitleg = les["uitleg"];
	const int aantal = static_cast<int>(uitleg.size());
	const Variant nu = wat == UITLEG ? uitleg[std::min(kaart, aantal - 1)] : vraag;
	const Variant tekening = nu.has("tekening") ? nu["tekening"] : uitleg[0]["tekening"];
	doek.tekst(x + 40, y + 28, wat == ANTWOORD ? (goed ? "Goed!" : "Nog niet goed") : tekst(les["titel"]), wat == ANTWOORD ? (goed ? GROEN : GEEL) : WIT, 46);
	const std::string boven = wat == UITLEG ? std::to_string(kaart + 1) + " van " + std::to_string(aantal) : rij.empty() ? "klaar" : "nog " + std::to_string(rij.size());
	doek.tekst(rechts, y + 40, boven, DIM, 28, 1);
	les_tekening(doek, tekening, x + 40, y + 108, 480, 440, t);
	const double tx = x + 560, tb = KAART_B - 600.0;
	if (wat == VRAAG) {
		double hy = y + 108 + doek.blok(tx, y + 108, tb, tekst(nu["vraag"]), WIT, 34) + 18.0;
		for (size_t i = 0; i < volgorde.size(); i++) {
			knoppen.knop(doek, OPTIE + static_cast<int>(i), tx, hy, tb, 92, std::string(1, static_cast<char>('A' + i)) + "   " + tekst(nu["opties"][volgorde[i]]), "", Knoppen::GEWOON, 29);
			hy += 106.0;
		}
		knoppen.knop(doek, TERUG, x + 40, onder, 260, 84, "Terug", "terug");
		return;
	}
	if (wat == ANTWOORD) {
		doek.blok(tx, y + 120, tb, tekst(nu["uitleg"]) + (goed ? "" : "\n\nDeze vraag komt straks terug."), WIT, 34);
		const bool varen = rij.empty() && les.has("opdrachten");
		knoppen.knop(doek, VRAAG_VERDER, rechts - 380, onder, 380, 84, !rij.empty() ? "Volgende vraag" : varen ? "Zelf varen" : "Klaar", varen ? "zeilboot" : "verder", Knoppen::HOOFD);
		return;
	}
	doek.blok(tx, y + 120, tb, met_toetsen(tekst(nu["tekst"]), pad), WIT, 38);
	knoppen.knop(doek, TERUG, x + 40, onder, 260, 84, kaart > 0 ? "Vorige" : "Terug", "terug");
	if (kaart + 1 < aantal) knoppen.knop(doek, VERDER, rechts - 330, onder, 330, 84, "Volgende", "verder", Knoppen::HOOFD);
	else if (les.has("vragen")) knoppen.knop(doek, VRAGEN, rechts - 330, onder, 330, 84, "Vragen", "verder", Knoppen::HOOFD);
	else vaar_knoppen(rechts, onder);
}

void LesScherm::teken_uitslag() {
	const double b = 1120.0, x = midden - b * 0.5, y = 230.0, h = 610.0, onder = y + h - 116.0;
	doek.vak(x, y, b, h, DICHT, 26.0);
	static const char* const namen[] = {"Gelukt!", "Gelukt!", "Goed gedaan!", "Netjes gevaren!"};
	const bool examen = Leerlijn::is_examen(les);
	std::string kop = examen ? (gehaald ? "Geslaagd!" : "Bijna gehaald") : namen[clampi(sterren, 0, 3)];
	if (!les.has("opdrachten") && sterren == 3) kop = "Alles goed!";
	std::string zin = tekst_uitslag;
	if (wat == DIPLOMA) {
		kop = "Diploma WSA " + std::to_string(niveau);
		zin = niveau < Leerlijn::NIVEAUS ? "Je hebt het examen gehaald!\n\nWSA " + std::to_string(niveau + 1) + " is nu open: " + tekst(spel.lijn.niveau(niveau + 1)["kort"]) : "Je hebt alle examens gehaald. Jij bent een schipper!";
	}
	doek.tekst(midden, y + 32, kop, wat == DIPLOMA || gehaald ? WIT : GEEL, 56, 0);
	sterren_rij(midden - 46 * 2.3, y + 160, 46, sterren, true);
	doek.blok(midden, y + 238, b - 140, met_toetsen(zin, pad), WIT, 32, 0);
	const bool straks = gehaald && (wat == DIPLOMA ? niveau < Leerlijn::NIVEAUS : hierna().soort == Variant::BOEK);
	const double kb = (b - 80 - 40) / 3.0;
	knoppen.knop(doek, LESSEN, x + 40, onder, kb, 84, "Andere les", "route");
	knoppen.knop(doek, OPNIEUW, x + 60 + kb, onder, kb, 84, "Nog een keer", "bocht", straks ? Knoppen::GEWOON : Knoppen::HOOFD);
	if (straks) knoppen.knop(doek, VOLGENDE, x + 80 + 2 * kb, onder, kb, 84, wat == DIPLOMA ? "WSA " + std::to_string(niveau + 1) : Leerlijn::is_examen(hierna()) ? "Examen" : "Volgende les", "verder", Knoppen::HOOFD);
}

void LesScherm::teken_pauze() {
	const double x = 36.0, b = KOLOM - 72.0;
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	doek.tekst(x + 8, 34, "Pauze", WIT, 52);
	doek.blok(x + 8, 108, b, tekst(spel.les()["titel"]), DIM, 32);
	knoppen.knop(doek, VAREN, x, 200, b, 118, "Verder varen", "verder", Knoppen::HOOFD, 38);
	knoppen.knop(doek, OPNIEUW, x, 338, b, 104, "Opdracht opnieuw", "bocht", Knoppen::GEWOON, 32);
	knoppen.knop(doek, UITLEG_KNOP, x, 462, b, 104, "Uitleg", "boei", Knoppen::GEWOON, 32);
	knoppen.knop(doek, LESSEN, x, 586, b, 104, "Andere les", "route", Knoppen::GEWOON, 32);
}

}  // namespace vletspel
