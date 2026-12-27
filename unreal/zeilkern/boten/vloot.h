// De zes lelievletten waaruit je kiest: naam, zeilnummer en kleur van het beslag (scripts/core/vloot.gd, zelfde volgorde).
#pragma once
#include <cstdint>

namespace boten {

struct ClubBoot {
	const char *naam, *nummer;
	uint32_t beslag;        // RGB zoals op het scherm: het stalen beslag op mast en giek
	uint32_t scherm;        // RGBA: dezelfde kleur, maar goed te zien op een donker vak
};

constexpr int VLETTEN = 6, DRAAK = 3;
constexpr ClubBoot VLOOT[VLETTEN] = {
	{"Cassiopeia", "483", 0x1D7A3A, 0x55C073FF},
	{"Andromeda", "1571", 0x141414, 0xB4BFC7FF},
	{"Gemini", "1572", 0x6B3E1F, 0xC08A5AFF},
	{"Draak", "95", 0xC8102E, 0xEE5A4CFF},
	{"Hercules", "1528", 0xF0BE00, 0xF5C93AFF},
	{"Orion", "94", 0x1F4FA8, 0x5E97EAFF},
};

/// De boot van tegenstander n (0, 1, ...): nooit de boot waar je zelf in vaart.
constexpr int tegenstander(int eigen, int n) { return (eigen + 1 + n % (VLETTEN - 1)) % VLETTEN; }

}  // namespace boten
