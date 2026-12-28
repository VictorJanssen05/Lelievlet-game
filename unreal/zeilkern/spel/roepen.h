// Roepen naar de anderen bij samen zeilen: vaste zinnen, zodat niemand iets lelijks kan typen. Met de toets blader je en even wachten is roepen,
// in het actiewiel kies je meteen. Het doorgeven staat in samen_roepen.cpp.
#pragma once
#include <iterator>
#include <string>

#include "tekenlijst.h"
#include "vlet_spel.h"

namespace vletspel {

/// Komt er een zin bij, zet hem dan achteraan: over het netwerk gaat alleen het nummer. Hooguit net::ROEPEN_MEEST.
struct Roep { const char* icoon; const char* zin; };
constexpr Roep ROEPEN_LIJST[] = {{"roep_hoi", "Hoi!"}, {"roep_wacht", "Wacht op mij!"}, {"roep_kom", "Kom mee!"}, {"roep_pas_op", "Pas op!"},
		{"roep_help", "Help, ik zit vast!"}, {"roep_goed", "Goed gedaan!"}, {"roep_ja", "Ja!"}, {"roep_nee", "Nee"}};
constexpr int ROEP_ZINNEN = static_cast<int>(std::size(ROEPEN_LIJST));

/// Wat er op het bordje boven een ander staat: zijn naam, en wat hij net riep.
std::string bordnaam(const std::string& naam, const std::string& roept);

/// Bladeren met een toets.
class RoepKeuze {
public:
	/// Een beeld verder. Geeft de zin die geroepen wordt, of -1.
	int volg(double dt, bool toets);
	void dicht() { keus = -1; }
	int nu() const { return keus; }      // -1: dicht; ROEP_ZINNEN: toch niets
private:
	int keus = -1;
	double t = 0.0;
};

/// De lijst in beeld, als Meters::roept niet -1 is.
void roep_lijst(Doek& d, const Meters& m, double breed, bool controller);

}  // namespace vletspel
