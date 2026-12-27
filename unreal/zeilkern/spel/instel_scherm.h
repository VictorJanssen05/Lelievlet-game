// Het scherm Instellingen: toetsen veranderen, rondkijken, geluid en wat er in beeld staat (scripts/ui/instellingen_ui.gd).
#pragma once
#include <string>

#include "knoppen.h"
#include "toetsen.h"
#include "voorkeuren.h"

namespace vletspel {

class InstelScherm {
public:
	enum Wat { DICHT, TOETSEN, KIJKEN, GELUID, BEELD, BEGELEIDER, BLADEN };
	Wat wat = DICHT;

	void open(Wat blad = TOETSEN);
	/// Wacht op de nieuwe toets voor een actie: Unreal geeft die dan door in SchermInvoer::toets.
	bool vraagt_toets() const { return wat == TOETSEN && wacht != ACTIES; }
	const std::vector<MeterDing>& beeld(double breed, const SchermInvoer& in);

private:
	enum Knop { TERUG = 0, STANDAARD, BLAD = 10, GROEPKNOP = 20, MIN = 100, PLUS = 200, KIES = 300, TOETS = 400 };
	Knoppen knoppen;
	Doek doek;
	int groep = GROEP_ZEILEN;
	Actie wacht = ACTIES;
	std::string melding;
	double rechts = 1884.0;                 // tot waar het scherm loopt

	void doe(int id);
	void neem_toets(const SchermInvoer& in);
	void teken();
	void teken_toetsen();
	void teken_voorkeuren(int groep_nr);
	void sleep(const SchermInvoer& in);     // klikken in een schuif
};

}  // namespace vletspel
