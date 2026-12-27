// De knoppen links bij het maken van een parkoers: een blad om te tekenen, en een voor de naam, de wind en de sterrentijden.
#include <algorithm>
#include <cmath>

#include "bouw_scherm.h"
#include "scherm_delen.h"
#include "vlet_spel.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;
using namespace wedstrijd;

static constexpr uint32_t HOUT = 0xC79A62FF, ORANJE = 0xF08A2CFF;
static constexpr double X = 36.0, B = 614.0 - 72.0;
static const char* const PAKNAAM[] = {"Verplaatsen", "Startlijn", "Poortje", "Boei", "Finish", "Steiger", "Drenkeling", "Jouw boot"};

void BouwScherm::klein(Doek& doek, int id, double x, double y, double b, const std::string& naam, bool aan, double h) {
	knoppen.vlak(doek, id, x, y, b, h, aan ? Knoppen::HOOFD : Knoppen::GEWOON);
	doek.tekst(x + b * 0.5, y + h * 0.5 - 15.0, naam, WIT, 24, 0);
}

void BouwScherm::teken_paneel(Doek& doek) {
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29F2, 0.0);
	doek.tekst(X + 8, 20, "Parkoers maken", WIT, 46);
	const double half = (B - 12.0) * 0.5;
	klein(doek, K_TEKENEN, X, 86, half, "Tekenen", !gegevens);
	klein(doek, K_GEGEVENS, X + half + 12.0, 86, half, "Naam en wind", gegevens);
	teken_stand(doek, gegevens ? teken_gegevens(doek, 164.0) : teken_tekenen(doek, 164.0));
	knoppen.knop(doek, K_PROEF, X, 812, B, 84, "Uitproberen", "zeilboot", Knoppen::HOOFD, 34);
	klein(doek, K_BEWAAR, X, 910, half, "Opslaan", false, 66.0);
	klein(doek, K_NIEUW, X + half + 12.0, 910, half, "Nieuw", false, 66.0);
	knoppen.knop(doek, K_TERUG, X, 990, B, 66, "Terug", "terug");
}

double BouwScherm::teken_tekenen(Doek& doek, double y) {
	const double b = (B - 12.0) * 0.5;
	for (int i = 0; i < GEREEDSCHAPPEN; i++) {
		static constexpr int VOLGORDE[] = {STARTLIJN, POORTJE, BOEI, FINISH, STEIGER, DRENKELING, BOOT, SLEPEN};
		const int g = VOLGORDE[i];
		const double kx = X + (i % 2) * (b + 12.0), ky = y + i / 2 * 64.0, my = ky + 28.0;
		knoppen.vlak(doek, K_PAK + g, kx, ky, b, 56, g == pak ? Knoppen::HOOFD : Knoppen::GEWOON);
		const auto stip = [&](double sx, uint32_t k) { doek.vlak(boog(kx + sx, my, 10.0, 0.0, 360.0, 16), k); };
		switch (g) {
			case STARTLIJN: stip(24, 0xF08A2CFF); stip(50, 0xF08A2CFF); break;
			case POORTJE: stip(24, 0xFF6B5CFF); stip(50, GROEN); break;
			case BOEI: stip(37, GEEL); break;
			case FINISH: stip(24, WIT); stip(50, WIT); break;
			case STEIGER: doek.lijn({static_cast<float>(kx + 18), static_cast<float>(my), static_cast<float>(kx + 56), static_cast<float>(my)}, HOUT, 11.0); break;
			case DRENKELING: stip(37, ORANJE); break;
			case BOOT: {
				std::vector<float> p;
				for (const auto& [hoek, r] : {std::pair{0.0, 18.0}, {145.0, 15.0}, {215.0, 15.0}}) rond(p, kx + 37, my + 2, r, hoek);
				doek.vlak(p, WIT);
				break;
			}
			default:      // een kruis met vier kanten op
				doek.lijn({static_cast<float>(kx + 21), static_cast<float>(my), static_cast<float>(kx + 53), static_cast<float>(my)}, WIT, 4.0);
				doek.lijn({static_cast<float>(kx + 37), static_cast<float>(my - 16), static_cast<float>(kx + 37), static_cast<float>(my + 16)}, WIT, 4.0);
		}
		doek.tekst(kx + 76, ky + 13, PAKNAAM[g], WIT, 25);
	}
	return teken_gekozen(doek, y + 266.0);
}

/// Wat je met het gekozen punt kunt doen, of met de boot als er niets gekozen is.
double BouwScherm::teken_gekozen(Doek& doek, double y) {
	const double half = (B - 12.0) * 0.5;
	const bool er = gekozen >= 0 && gekozen < static_cast<int>(baan.poorten.size());
	if (!er) {
		doek.tekst(X + 8, y, "Jouw boot", GEEL, 26);
		doek.tekst(X + B - 8, y + 2, "wijst naar het " + windstreek(ontwerp.koers), DIM, 22, 1);
		klein(doek, K_BOOT_LINKSOM, X, y + 40, half, "Linksom");
		klein(doek, K_BOOT_RECHTSOM, X + half + 12.0, y + 40, half, "Rechtsom");
	} else {
		const Poort& p = baan.poorten[static_cast<size_t>(gekozen)];
		const Bouwpunt& q = ontwerp.punten[static_cast<size_t>(gekozen)];
		doek.tekst(X + 8, y, std::to_string(gekozen + 1) + "  " + p.naam, GEEL, 26);
		if (p.soort == Poort::BOEI) {
			doek.tekst(X + B - 8, y + 2, std::string("houd hem ") + (p.bakboord ? "links" : "rechts") + " van je", DIM, 22, 1);
			klein(doek, K_ANDERSOM, X, y + 40, B, "Andersom ronden");
		} else if (p.soort == Poort::DRENKELING) {
			doek.blok(X + 8, y + 44, B - 16.0, "Hier ligt iemand in het water. Wie dit vaart, komt langzaam langszij en ligt dan stil.", DIM, 23);
		} else if (p.soort == Poort::AANLEG) {
			doek.tekst(X + B - 8, y + 2, p.wal == "langs" ? "wind langs de steiger" : p.wal + " wal", DIM, 22, 1);
			const double b = (B - 24.0) / 3.0;
			klein(doek, K_SMALLER, X, y + 40, half, "Korter");
			klein(doek, K_BREDER, X + half + 12.0, y + 40, half, "Langer");
			klein(doek, K_LINKSOM, X, y + 106, b, "Linksom");
			klein(doek, K_RECHTSOM, X + b + 12.0, y + 106, b, "Rechtsom");
			klein(doek, K_ANDERSOM, X + 2.0 * (b + 12.0), y + 106, b, "Andere kant");
		} else {
			doek.tekst(X + B - 8, y + 2, komma(q.breed, 0) + " m breed", DIM, 22, 1);
			klein(doek, K_SMALLER, X, y + 40, half, "Smaller");
			klein(doek, K_BREDER, X + half + 12.0, y + 40, half, "Breder");
			const double b = q.richting ? (B - 24.0) / 3.0 : half;
			klein(doek, K_LINKSOM, X, y + 106, b, "Linksom");
			klein(doek, K_RECHTSOM, X + b + 12.0, y + 106, b, "Rechtsom");
			if (q.richting) klein(doek, K_RECHT, X + 2.0 * (b + 12.0), y + 106, b, "Vanzelf");
		}
		klein(doek, K_WEG, X, y + 172, half, "Dit punt weg");
	}
	if (!ontwerp.punten.empty()) klein(doek, K_ALLES_WEG, X + half + 12.0, y + 172, half, "Alles weg", gooi);
	return y + 246.0;
}

double BouwScherm::teken_gegevens(Doek& doek, double y) {
	const std::string streepje = std::fmod(t, 1.0) < 0.6 ? "|" : "";
	knoppen.vlak(doek, K_NAAM, X, y, B, 66);
	doek.tekst(X + 20, y + 20, "Naam", DIM, 24);
	doek.tekst(X + 110, y + 18, ontwerp.naam + (veld == NAAMVELD ? streepje : ""), WIT, 27);
	y += 78.0;
	knoppen.vlak(doek, K_UITLEG, X, y, B, 148);
	if (ontwerp.uitleg.empty() && veld != UITLEGVELD) doek.tekst(X + 20, y + 14, "Typ hier een uitleg voor wie hem vaart", DIM, 24);
	else doek.blok(X + 20, y + 12, B - 40.0, ontwerp.uitleg + (veld == UITLEGVELD ? streepje : ""), WIT, 23);
	y += 164.0;
	doek.tekst(X + 8, y + 14, "Wind uit het " + windstreek(ontwerp.wind_van), WIT, 26);
	klein(doek, K_WIND_MIN, X + B - 132.0, y, 60.0, "<");
	klein(doek, K_WIND_PLUS, X + B - 60.0, y, 60.0, ">");
	y += 74.0;
	klein(doek, K_STERREN, X, y, B, ontwerp.ster_vanzelf ? "Sterrentijden: vanzelf" : "Sterrentijden: zelf kiezen");
	y += 70.0;
	const Ontwerp::Tijden nu = ontwerp.tijden();
	const double tijd[] = {0.0, nu.een, nu.twee, nu.drie};
	for (int s = 3; s >= 1; s--) {
		const std::string tekst_ = tijd_tekst(tijd[s]);
		sterren_rij(doek, X + 24, y + 20, 13, s);
		doek.tekst(X + 150, y + 6, "tot " + tekst_.substr(0, tekst_.size() - 2), WIT, 26);
		if (!ontwerp.ster_vanzelf) {
			klein(doek, K_TIJD_MIN + s, X + B - 132.0, y, 60.0, "-", false, 42.0);
			klein(doek, K_TIJD_PLUS + s, X + B - 60.0, y, 60.0, "+", false, 42.0);
		}
		y += 48.0;
	}
	return y + 8.0;
}

/// Hoe ver je bent en wat er nog mis is; tot aan de knoppen onderaan.
void BouwScherm::teken_stand(Doek& doek, double y) {
	constexpr double ONDER = 800.0;
	std::vector<std::pair<std::string, uint32_t>> regels;
	if (!melding.empty()) regels.push_back({melding, melding_goed ? 0x7DFFB0FF : 0xFF9D8FFF});
	const auto erbij = [&](const std::string& zin, uint32_t k) {      // de twee boeien van een poortje geven dezelfde zin
		if (std::none_of(regels.begin(), regels.end(), [&](const auto& r) { return r.first == zin; })) regels.push_back({zin, k});
	};
	for (const std::string& f : baan.fouten) erbij(f, 0xFF9D8FFF);
	for (const std::string& f : baan.let_op) erbij(f, GEEL);
	const size_t n = ontwerp.punten.size();
	if (klopt()) erbij(std::to_string(n) + (n == 1 ? " punt, " : " punten, ") + "ongeveer " + std::to_string(std::lround(baan.lengte() / 10.0) * 10) + " meter varen" + (veranderd ? ". Nog niet opgeslagen." : "."), DIM);
	for (const auto& [zin, k] : regels) {
		const double hoog = static_cast<double>(regels_van(zin, 23, B - 16.0).size()) * 23.0 * REGEL_HOOG;
		if (y + hoog > ONDER) break;
		y += doek.blok(X + 8, y, B - 16.0, zin, k, 23) + 4.0;
	}
}

}  // namespace vletspel
