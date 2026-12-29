// De zeilboten waaruit je kiest: naam, zeilnummer en kleur (scripts/core/vloot.gd). Op de plas de zes lelievletten van Maasgroep 18, in
// Harderhaven de negen Bootjes van de zeilschool; daarna de drie lelieschouwen.
#pragma once
#include <cstdint>

namespace boten {

struct ClubBoot {
	const char *naam, *nummer;
	uint32_t beslag;        // RGB zoals op het scherm: het stalen beslag op mast en giek
	uint32_t scherm;        // RGBA: dezelfde kleur, maar goed te zien op een donker vak
	const char* bord;       // model met de naam op de boeg
	bool schouw = false;
	uint32_t romp = 0;      // RGB: een Bootje van de zeilschool in deze kleur, met een zwarte onderkant en witte zeilen; 0 = gewoon rood
};

constexpr int VLETTEN = 6, DRAAK = 3, RESERVE = 9;      // RESERVE: staat in de botenloods en zit niet in de keuze (spel/loods.h)
constexpr int GAST = 10, GASTEN = 4;      // vletten van een andere groep, zonder naam en nummer: die varen rond als de club aan de steiger ligt
constexpr ClubBoot VLOOT[] = {
	{"Cassiopeia", "483", 0x1D7A3A, 0x55C073FF, "naam_0"},
	{"Andromeda", "1571", 0x141414, 0xB4BFC7FF, "naam_1"},
	{"Gemini", "1572", 0x6B3E1F, 0xC08A5AFF, "naam_2"},
	{"Draak", "95", 0xC8102E, 0xEE5A4CFF, "naam_3"},
	{"Hercules", "1528", 0xF0BE00, 0xF5C93AFF, "naam_4"},
	{"Orion", "94", 0x1F4FA8, 0x5E97EAFF, "naam_5"},
	{"Poseidon", "72", 0x9AA0A6, 0xD5DADEFF, "schouw_naam_0", true},
	{"Neptunes", "71", 0x9AA0A6, 0xD5DADEFF, "schouw_naam_1", true},
	{"Njord", "95", 0x9AA0A6, 0xD5DADEFF, "schouw_naam_2", true},
	{"reservevlet", "", 0xE8700A, 0xFF9A3CFF, ""},
	{"gast 1", "", 0x1F4FA8, 0x5E97EAFF, ""}, {"gast 2", "", 0x1F4FA8, 0x5E97EAFF, ""}, {"gast 3", "", 0x1F4FA8, 0x5E97EAFF, ""}, {"gast 4", "", 0x1F4FA8, 0x5E97EAFF, ""},
};
constexpr ClubBoot BOOTJES[] = {
	{"Bootje Groen", "1405", 0x57A03F, 0x7CC865FF, "bootje_naam_0", false, 0x57A03F},
	{"Bootje Zwart", "1395", 0x1B1B1D, 0xB4BFC7FF, "bootje_naam_1", false, 0x1B1B1D},
	{"Bootje Bruin", "1635", 0x6A4226, 0xC08A5AFF, "bootje_naam_2", false, 0x6A4226},
	{"Bootje Rood", "1444", 0xB01E28, 0xEE5A4CFF, "bootje_naam_3", false, 0xB01E28},
	{"Bootje Geel", "1813", 0xDC9A14, 0xF5C93AFF, "bootje_naam_4", false, 0xDC9A14},
	{"Bootje Blauw", "1460", 0x2F9DC4, 0x5EC1E4FF, "bootje_naam_5", false, 0x2F9DC4},
	{"Bootje Roze", "1720", 0xBB3F6C, 0xF07FA6FF, "bootje_naam_6", false, 0xBB3F6C},
	{"Bootje Paars", "1782", 0x5B3788, 0xB08BE0FF, "bootje_naam_7", false, 0x5B3788},
	{"Bootje Oranje", "1533", 0xDD6414, 0xF78F47FF, "bootje_naam_8", false, 0xDD6414},
	VLOOT[VLETTEN], VLOOT[VLETTEN + 1], VLOOT[VLETTEN + 2],
};

/// De boten van een vaargebied waaruit je kiest. De lessen en wedstrijden zijn altijd op de plas, dus met VLOOT. DE_PLAS heeft overal hetzelfde adres (inline).
struct Vloot {
	const ClubBoot* boten;
	int aantal, eerste;      // eerste: waarmee je begint
	const ClubBoot& operator[](int i) const { return boten[i]; }
};
inline constexpr Vloot DE_PLAS{VLOOT, 9, DRAAK}, DE_ZEILSCHOOL{BOOTJES, 12, 3};

/// De boot van tegenstander n (0, 1, ...): altijd een vlet, nooit de boot waar je zelf in vaart.
constexpr int tegenstander(int eigen, int n) { return (eigen + 1 + n % (VLETTEN - 1)) % VLETTEN; }

}  // namespace boten
