// Hoe de knoppen van de controller heten: anders op een PlayStation- of Nintendo-controller dan op die van Xbox (scripts/input/pad.gd).
#pragma once
#include <string>

namespace vletspel {

/// De knoppen van de controller. De eerste zijn echte knoppen, daarna komen dingen die alleen een naam nodig hebben.
enum PadKnop { PAD_A, PAD_B, PAD_X, PAD_Y, PAD_LB, PAD_RB, PAD_L3, PAD_R3, PAD_VIEW, PAD_MENU, PAD_OP, PAD_NEER, PAD_LINKS, PAD_RECHTS, PAD_KNOPPEN,
	PAD_LT = PAD_KNOPPEN, PAD_RT, PAD_PIJLTJES, PAD_STICK_L, PAD_STICK_R, PAD_NAMEN };

/// Naam van het apparaat zoals Windows hem geeft; geldt voor alle teksten daarna.
void zet_pad_soort(const std::string& apparaat);
std::string pad_naam(PadKnop k);
/// Namen van Xbox-knoppen met twee spaties ertussen ("RT  RB"), omgezet naar die van deze controller. Andere woorden blijven staan.
std::string pad_tekst(const std::string& xbox);

}  // namespace vletspel
