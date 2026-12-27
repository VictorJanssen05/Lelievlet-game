// Hoe iedereen in de boten zit, als stand van 27 botten (Bron/aan_boord.json en aan_boord.bin, uit gereedschap/mensen/aan_boord.py).
#pragma once
#include <array>
#include <map>
#include <string>
#include <vector>

namespace vletspel {

struct AanBoord {
	using Stand = std::vector<float>;      // per bot twaalf getallen, in de assen van de boot (wal/lijf.h)
	struct Kant {
		std::vector<double> roer;                      // oplopend van -1 tot 1; op de plek waar hij van hand wisselt staan er twee vlak na elkaar
		std::vector<int> hand;                         // 0 links, 1 rechts aan de helmstok
		std::vector<Stand> stand;
		std::vector<std::array<double, 3>> vrij;       // waar hij met zijn vrije hand de schoot vasthoudt
	};
	struct Boot {
		Kant kant[2];                                  // de stuurman: bakboord, stuurboord
		Stand maat[3][2];                              // fokkenmaat, derde en vierde; bakboord, stuurboord
	};
	Boot boot[2];                                      // vlet, schouw
	std::map<std::string, Stand> motor;                // rib, baldur, thor, avontuur, whaly, animal

	/// Leeg als het lukte, anders welk bestand niet klopt.
	std::string lees(const std::string& json, const std::string& bin);
};

}  // namespace vletspel
