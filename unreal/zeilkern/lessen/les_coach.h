// De stem van de instructeur: één korte zin over wat je nu het beste kunt doen. Hoeveel hij zegt hangt af van het niveau:
// 3 = alles (WSA 1), 2 = zonder de weg te wijzen, 1 = alleen als het misgaat, 0 = niets (WSA 4).
// In de zinnen staan toetsen als {schoot_aan}; het scherm maakt daar de echte toets of knop van.
#pragma once
#include "les_opdracht.h"
#include "zeil_hulp.h"

namespace lessen {

class LesCoach {
public:
	void reset();
	/// af = meters tot de steiger. Hij verandert niet elke tel van gedachte: een zin blijft een paar seconden staan.
	const std::string& stap(const LesOpdracht& o, const LesStand& s, const ZeilHulp& h, double af, int niveau, double dt);

private:
	std::string zin, kandidaat;
	double t = 0.0, k_t = 0.0;
	bool draait = false;      // bezig met de overstag
	std::string kies(const LesOpdracht& o, const LesStand& s, const ZeilHulp& h, double af, int niveau);
	std::string bij(const LesOpdracht& o, const LesStand& s, const ZeilHulp& h, double af, int niveau);
};

}  // namespace lessen
