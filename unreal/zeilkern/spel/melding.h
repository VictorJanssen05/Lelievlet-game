// De ene kleine melding in beeld: wat er nu het belangrijkst is, met het knopje erbij. Nooit twee onder elkaar, en altijd op dezelfde plek.
#pragma once
#include <string>
#include <vector>

#include "meterbeeld.h"

namespace vletspel {

struct Melding {
	struct Knopje {
		std::string knop, wat;      // de naam van de toets of de knop, en in een paar woorden wat hij doet
	};
	std::string zin;                // zonder knop; leeg = alleen knopjes
	std::vector<Knopje> knopjes;    // hooguit twee, bij de helling en de landvasten meer
	bool leeg() const { return zin.empty() && knopjes.empty(); }
};

Melding kies_melding(const Meters& m, const MeterVraag& v);
/// Boven in het midden; y is de bovenkant.
void teken_melding(Doek& d, const Melding& w, double mx, double y);

}  // namespace vletspel
