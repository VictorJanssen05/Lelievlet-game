// Het scherm van de zeillessen: een les kiezen, uitleg lezen, vragen, uitslag, diploma en pauze. Hoe het eruitziet tijdens
// het varen staat in les_balk.cpp.
#pragma once
#include "les_spel.h"
#include "knoppen.h"
#include "toetsen.h"

namespace vletspel {

class LesScherm {
public:
	explicit LesScherm(LesSpel& s) : spel(s) {}
	enum Wat { VAART, LIJST, UITLEG, VRAAG, ANTWOORD, UITSLAG, DIPLOMA, PAUZE };
	Wat wat = VAART;

	void open_lijst(int niveau = 0);           // 0 = waar je mee bezig bent
	bool begin(const std::string& id, bool voordoen);      // meteen varen
	void pauze() { naar(PAUZE, VAREN); }
	/// De uitleg van een les; nee als hij er niet is.
	bool open(const std::string& id);
	std::function<std::string(const std::string&)> baan_hierna;      // welk parkoers bij deze les past (oefenweg.cpp)
	std::string naar_baan;                     // de speler wil dit parkoers op; VletSpel::scherm opent het
	const std::vector<MeterDing>& beeld(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z);

private:
	enum Knop { TERUG = 0, VERDER, VAREN, KIJK, VRAGEN, OPNIEUW, VOLGENDE, LESSEN, UITLEG_KNOP, VRAAG_VERDER, PARKOERS, NIVEAU = 100, OPTIE = 200, LES = 300 };
	LesSpel& spel;
	Knoppen knoppen;
	Doek doek;
	zeil::Variant les;
	int niveau = 1, kaart = 0, fouten = 0, sterren = 0;
	bool gehaald = false, goed = false, pad = false;
	double t = 0.0, midden = 960.0;
	std::vector<zeil::Variant> rij;            // vragen die nog moeten
	zeil::Variant vraag;
	std::vector<int> volgorde;                 // van de antwoorden, anders staat het goede steeds op dezelfde plek
	std::string tekst_uitslag;
	uint32_t toeval = 12345;

	void naar(Wat w, int eerste_knop);
	void kies(const zeil::Variant& l);
	void doe(int id);
	void volgende_vraag();
	void antwoord(int nr);
	void toon_uitslag();
	void vragen_klaar();
	zeil::Variant hierna() const;              // de les hierna, als die open is
	void teken();
	void teken_lijst();
	void teken_kaart();
	void teken_uitslag();
	void teken_pauze();
	void vaar_knoppen(double x, double y);
	// les_balk.cpp
	void balk(double breed, double kijk_x, double kijk_z);
};

}  // namespace vletspel
