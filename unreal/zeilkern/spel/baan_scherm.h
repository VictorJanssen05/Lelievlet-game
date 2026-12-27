// Het scherm van de parkoersen: kiezen, uitleg met kaartje, uitslag en pauze. Tijdens het varen: baan_balk.cpp.
#pragma once
#include "baan_spel.h"
#include "knoppen.h"

namespace vletspel {

class BaanScherm {
public:
	explicit BaanScherm(BaanSpel& s) : spel(s) {}
	enum Wat { VAART, LIJST, UITLEG, UITSLAG, PAUZE };
	Wat wat = VAART;

	void open_lijst();
	bool begin(const std::string& id, bool voordoen);      // meteen varen
	void pauze() { naar(PAUZE, VAREN); }
	const std::vector<MeterDing>& beeld(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z);

private:
	enum Knop { TERUG = 0, VAREN, KIJK, OPNIEUW, VOLGENDE, KIEZEN, UITLEG_KNOP, BOTEN, GROEP = 100, BAAN = 300 };
	BaanSpel& spel;
	Knoppen knoppen;
	Doek doek;
	int nr = 0, groep = 1;
	bool pad = false, record = false;
	double t = 0.0, midden = 960.0;

	void naar(Wat w, int eerste_knop);
	void doe(int id);
	void kies(int i);
	const wedstrijd::Baan& baan() const { return spel.samen ? spel.baan() : spel.banen[static_cast<size_t>(nr)]; }
	bool kan_voordoen() const { return groep == 1; }      // aanleggen gaat de computer niet elke keer goed af
	int hierna() const { return nr + 1 < static_cast<int>(spel.banen.size()) ? nr + 1 : -1; }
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
	void race_uitleg(double x, double y);
	void race_uitslag(double y, double b);
};

}  // namespace vletspel
