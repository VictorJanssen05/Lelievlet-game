// Het scherm van de parkoersen: kiezen, uitleg met kaartje, uitslag en pauze. Tijdens het varen: baan_balk.cpp.
#pragma once
#include "baan_spel.h"
#include "bouw_scherm.h"
#include "knoppen.h"

namespace vletspel {

class BaanScherm {
	BaanSpel& spel;                                        // eerst: bouw gebruikt hem
public:
	explicit BaanScherm(BaanSpel& s) : spel(s) {}
	enum Wat { VAART, LIJST, UITLEG, UITSLAG, PAUZE, BOUWEN };
	Wat wat = VAART;
	BouwScherm bouw{spel};                                 // zelf een parkoers maken

	void open_lijst();
	bool begin(const std::string& id, bool voordoen);      // meteen varen
	void open_bouwen(const std::string& van);             // verder waar je was, of een kopie van dit parkoers
	bool typt() const { return wat == BOUWEN && bouw.typt(); }
	void pauze() { naar(PAUZE, VAREN); }
	/// De uitleg van een parkoers; nee als het er niet is.
	bool open(const std::string& id);
	std::function<std::string(const std::string&, int)> les_eerst;      // parkoers en groep: welke les hierbij helpt (oefenweg.cpp)
	std::string naar_les;                                  // de speler wil eerst deze les; VletSpel::scherm opent hem
	const std::vector<MeterDing>& beeld(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z);

private:
	static constexpr int PER_BLAD = 6;                     // eigen parkoersen onder elkaar
	enum Knop { TERUG = 0, VAREN, KIJK, OPNIEUW, VOLGENDE, KIEZEN, UITLEG_KNOP, BOTEN, BOUW, AANPASSEN, WEGGOOIEN, MEER, VRIJ, EERST_LES, VOORSPRONG, GROEP = 100, BAAN = 300 };
	Knoppen knoppen;
	Doek doek;
	int nr = 0, groep = 1, eerste = 0;
	bool pad = false, record = false, zeker = false;      // zeker: bij de volgende klik op Weggooien gaat het echt weg
	double t = 0.0, midden = 960.0;

	void naar(Wat w, int eerste_knop);
	void doe(int id);
	void kies(int i);
	const wedstrijd::Baan& baan() const { return spel.samen || spel.proef ? spel.baan() : spel.banen[static_cast<size_t>(nr)]; }
	bool kan_voordoen() const { return groep == 1 || groep == 2; }      // dat dit elke keer lukt, kijkt test.sh na
	int hierna() const;
	void open_eigen();
	void gooi_weg();
	void teken_lijst();
	void teken_uitleg();
	void teken_uitslag();
	void teken_pauze();
	void tijden(double x, double y);
	// baan_balk.cpp
	void balk(double breed, double kijk_x, double kijk_z);
	/// Kaartje van het parkoers, noorden boven; tijdens het varen met de boot erop.
	void kaartje(double x, double y, double b, double h, bool boot);
	// race_beeld.cpp
	void race_balk(double x, double y, double b);
	void race_stand();
	void race_tussen();
	void race_aftellen();
	void race_uitleg(double x, double y);
	void race_uitslag(double y, double b);
};

}  // namespace vletspel
