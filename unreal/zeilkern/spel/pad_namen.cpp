// De namen van de knoppen per soort controller.
#include "pad_namen.h"

#include <algorithm>
#include <cctype>
#include <initializer_list>

namespace vletspel {

namespace {
enum Soort { XBOX, PS, NINTENDO } soort = XBOX;      // er is maar één speler, dus één controller
const char* const NAMEN[3][PAD_NAMEN] = {
		{"A", "B", "X", "Y", "LB", "RB", "L3", "R3", "View", "Menu", "pijltje omhoog", "pijltje omlaag", "pijltje links", "pijltje rechts", "LT", "RT", "Pijltjes", "Linkerstick", "Rechterstick"},
		{"Kruisje", "Rondje", "Vierkant", "Driehoek", "L1", "R1", "L3", "R3", "Share", "Options", "pijltje omhoog", "pijltje omlaag", "pijltje links", "pijltje rechts", "L2", "R2", "Pijltjes", "Linkerstick", "Rechterstick"},
		{"B", "A", "Y", "X", "L", "R", "L3", "R3", "Min", "Plus", "pijltje omhoog", "pijltje omlaag", "pijltje links", "pijltje rechts", "ZL", "ZR", "Pijltjes", "Linkerstick", "Rechterstick"}};
}

void zet_pad_soort(const std::string& apparaat) {
	std::string n;
	for (const char c : apparaat) n += static_cast<char>(std::tolower(static_cast<unsigned char>(c)));
	const auto er_in = [&](std::initializer_list<const char*> lijst) {
		for (const char* w : lijst) if (n.find(w) != std::string::npos) return true;
		return false;
	};
	soort = er_in({"playstation", "dualsense", "dualshock", "ps3", "ps4", "ps5", "sony"}) ? PS : er_in({"nintendo", "switch", "joy-con", "joycon"}) ? NINTENDO : XBOX;
}

std::string pad_naam(PadKnop k) { return NAMEN[soort][k]; }

std::string pad_tekst(const std::string& xbox) {
	std::string uit;
	for (size_t i = 0; i <= xbox.size();) {
		const size_t eind = std::min(xbox.find("  ", i), xbox.size());
		std::string woord = xbox.substr(i, eind - i);
		for (int k = 0; k < PAD_NAMEN; k++) {
			if (woord != NAMEN[XBOX][k]) continue;
			woord = NAMEN[soort][k];
			break;
		}
		uit += (i > 0 ? "  " : "") + woord;
		i = eind + 2;
	}
	return uit;
}

}  // namespace vletspel
