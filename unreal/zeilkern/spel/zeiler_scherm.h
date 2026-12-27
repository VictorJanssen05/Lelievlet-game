// Het scherm Jouw zeiler: wie je bent, huidskleur, haar, kleren en je naam (scripts/ui/wardrobe.gd). Elke keuze is meteen te zien; rechts sta jij zelf.
#pragma once
#include <string>
#include <vector>

#include "vlet_scherm.h"

namespace vletspel {

class ZeilerScherm {
public:
	explicit ZeilerScherm(EigenSpel& s) : spel(s) {}
	enum Wat { DICHT, GEZICHT, HAAR, KLEDING, NAAM, BLADEN };
	Wat wat = DICHT;

	void open();
	bool typt() const { return wat == NAAM && typend; }
	const std::vector<MeterDing>& beeld(double breed, double dt, const SchermInvoer& in);
	uint32_t zaad = 95;                                      // voor Willekeurig; gaat vanzelf verder

private:
	enum Knop { KLAAR = 0, WILLEKEURIG, TERUG, NAAMVELD, BLAD = 10, HUIDKLEUR = 100, HAARKLEUR = 200, JAS = 300, BROEK = 400, WIE = 500 };
	EigenSpel& spel;
	Knoppen knoppen;
	Doek doek;
	Tikveld naam;
	bool typend = false;
	std::string fout;
	double t = 0.0;
	std::vector<eigen::Zeiler> eerder;                       // voor Terug, de laatste achteraan

	void doe(int id);
	void zet(const eigen::Zeiler& z);
	void klaar_met_typen();
	void teken();
	double mensen(double y, int gekozen);
	double vakken(int eerste, const std::string& kop, double y, const uint32_t* rgb, int aantal, int gekozen);
};

}  // namespace vletspel
