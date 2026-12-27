// Zelf een parkoers maken: links de knoppen, rechts een kaart van de plas waar je boeien op zet (scripts/gameplay/course_editor.gd).
// Wat de knoppen en de muis doen staat in bouw_scherm.cpp, de kaart in bouw_kaart.cpp en de knoppen zelf in bouw_paneel.cpp.
#pragma once
#include "eigen_banen.h"
#include "knoppen.h"

namespace vletspel {

class BouwScherm {
public:
	explicit BouwScherm(BaanSpel& s) : eigen(s), spel(s) {}
	enum Klaar { BEZIG, PROEF, TERUG };      // wat BaanScherm nu moet doen
	EigenBanen eigen;

	/// van: dit parkoers veranderen als het van de speler zelf is, anders een kopie. Niets: verder met wat nog niet bewaard is, of een nieuw.
	void open(const wedstrijd::Baan* van);
	Klaar beeld(double breed, double dt, const SchermInvoer& in, Doek& doek);
	const wedstrijd::Baan& parkoers() const { return baan; }
	const std::string& id() const { return ontwerp.id; }
	bool typt() const { return veld != GEEN_VELD; }
	bool onbewaard() const { return veranderd; }

private:
	enum Gereedschap { SLEPEN, STARTLIJN, POORTJE, BOEI, FINISH, STEIGER, DRENKELING, BOOT, GEREEDSCHAPPEN };
	enum Knop { K_TERUG = 1, K_PROEF, K_BEWAAR, K_NIEUW, K_TEKENEN, K_GEGEVENS, K_SMALLER = 10, K_BREDER, K_LINKSOM, K_RECHTSOM, K_RECHT, K_ANDERSOM, K_WEG, K_ALLES_WEG, K_BOOT_LINKSOM, K_BOOT_RECHTSOM,
			K_NAAM = 30, K_UITLEG, K_WIND_MIN, K_WIND_PLUS, K_STERREN, K_TIJD_MIN = 40, K_TIJD_PLUS = 50, K_PAK = 60, K_IN = 80, K_UIT };
	enum Veld { GEEN_VELD, NAAMVELD, UITLEGVELD } veld = GEEN_VELD;
	enum { NIETS_VAST = -1, BOOT_VAST = -2 };
	static constexpr double KOLOM = 614.0;      // de kaart begint hier; links de knoppen

	BaanSpel& spel;
	wedstrijd::Ontwerp ontwerp;
	wedstrijd::Baan baan;                   // het ontwerp zoals het spel hem vaart, met wat er mis is
	Knoppen knoppen;
	int pak = SLEPEN, gekozen = -1, vast = NIETS_VAST;
	bool gegevens = false, veranderd = false, gooi = false;      // het tweede blad; nog niet bewaard; bij de volgende klik op Alles weg gaat het echt weg
	std::string melding;
	bool melding_goed = true;
	double t = 0.0;

	// de kaart
	zeil::Vector2 midden;                   // wat er midden in het hele scherm ligt
	double schaal = 1.6, breed = 1920.0;    // punten per meter
	double muis_x = 0.0, muis_y = 0.0;      // het vorige beeld
	bool wijst = false;                     // met de controller: kruis op de kaart
	double kruis_x = 1260.0, kruis_y = 540.0;

	void nieuw();
	void reken();                           // na elke wijziging
	void anders() { veranderd = true; reken(); }
	void zeg(const std::string& zin, bool goed);
	Klaar doe(int id);
	bool bewaar();
	void typ(const SchermInvoer& in);
	void beweeg_kaart(const SchermInvoer& in, double dt);
	bool op_kaart(const SchermInvoer& in);      // klikken en slepen; ja als dat dit beeld iets deed
	void klik(const zeil::Vector2& p);
	bool klopt() const { return baan.fout.empty(); }
	// bouw_kaart.cpp
	double px(const zeil::Vector2& p) const { return breed * 0.5 + (p.x - midden.x) * schaal; }
	double py(const zeil::Vector2& p) const { return 540.0 + (p.y - midden.y) * schaal; }
	zeil::Vector2 plek_van(double x, double y) const { return zeil::Vector2(midden.x + (x - breed * 0.5) / schaal, midden.y + (y - 540.0) / schaal); }
	void zoom(double stappen, double x, double y);
	void begrens();
	void alles_in_beeld();
	void teken_kaart(Doek& doek);
	void teken_punt(Doek& doek, size_t i);
	void teken_randen(Doek& doek);
	// bouw_paneel.cpp
	void teken_paneel(Doek& doek);
	double teken_tekenen(Doek& doek, double y);
	double teken_gekozen(Doek& doek, double y);
	double teken_gegevens(Doek& doek, double y);
	void teken_stand(Doek& doek, double y);
	void klein(Doek& doek, int id, double x, double y, double b, const std::string& naam, bool aan = false, double h = 58.0);
};

}  // namespace vletspel
