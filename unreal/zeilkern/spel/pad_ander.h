// Controllers die Unreal op Windows niet kent (die leest alleen Xbox-controllers): PlayStation 4 en 5, en de Switch Pro via bluetooth.
// Hier: van de bytes die zo'n controller stuurt naar PadStand, en van PadStand naar losse drukken. pad_lezer.cpp haalt de bytes op, Source/VletAnderPad.cpp geeft de drukken aan Unreal.
#pragma once
#include <cstddef>
#include <cstdint>
#include <vector>

#include "pad.h"

namespace vletspel {

enum class PadMerk { GEEN, PS4, PS5, SWITCH };
PadMerk pad_merk(unsigned maker, unsigned soort);      // de nummers waarmee een apparaat zich bij Windows meldt
/// Naam die zet_pad_soort begrijpt.
const char* pad_merk_naam(PadMerk merk);
/// Eén bericht van de controller. Onwaar als het geen bericht over de knoppen is; dan blijft uit zoals hij was.
bool lees_pad_bericht(PadMerk merk, const uint8_t* b, size_t n, PadStand& uit);

/// Wat Unreal als toets kent naast PadKnop: de triggers en de sticks als knop, daarmee blader je door het menu.
enum PadToets { PT_LT = PAD_KNOPPEN, PT_RT, PT_L_OP, PT_L_NEER, PT_L_LINKS, PT_L_RECHTS, PT_R_OP, PT_R_NEER, PT_R_LINKS, PT_R_RECHTS, PAD_TOETSEN };
struct PadDruk {
	int toets = 0;      // PadKnop of PadToets
	bool neer = false, herhaling = false;
};
/// Onthoudt wat er al ingedrukt was. Ingedrukt houden herhaalt, net als bij een Xbox-controller in Unreal.
class PadDrukker {
public:
	std::vector<PadDruk> volg(double dt, const PadStand& nu);

private:
	bool was[PAD_TOETSEN] = {};
	double wacht[PAD_TOETSEN] = {};
};

}  // namespace vletspel
