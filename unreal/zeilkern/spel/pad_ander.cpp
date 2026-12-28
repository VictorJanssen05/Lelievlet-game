// Berichten van PlayStation- en Switch-controllers lezen. De indeling is vergeleken met SDL 2.32 (src/joystick/hidapi).
#include "pad_ander.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
double as(double w, double midden, double breed) {
	const double x = std::clamp((w - midden) / breed, -1.0, 1.0);
	return std::fabs(x) < 0.03 ? 0.0 : x;      // een stick in rust staat nooit precies in het midden
}

void pijltjes(int h, PadStand& s) {      // 0 is omhoog, dan met de klok mee; 8 of hoger is los
	s.knop[PAD_OP] = h == 7 || h == 0 || h == 1;
	s.knop[PAD_RECHTS] = h >= 1 && h <= 3;
	s.knop[PAD_NEER] = h >= 3 && h <= 5;
	s.knop[PAD_LINKS] = h >= 5 && h <= 7;
}

/// sticks: vier bytes. knoppen: twee bytes. triggers: twee bytes.
void sony(const uint8_t* sticks, const uint8_t* knoppen, const uint8_t* triggers, PadStand& s) {
	s.lx = as(sticks[0], 127.5, 127.5);
	s.ly = -as(sticks[1], 127.5, 127.5);
	s.rx = as(sticks[2], 127.5, 127.5);
	s.ry = -as(sticks[3], 127.5, 127.5);
	pijltjes(knoppen[0] & 15, s);
	s.knop[PAD_X] = knoppen[0] & 0x10;
	s.knop[PAD_A] = knoppen[0] & 0x20;
	s.knop[PAD_B] = knoppen[0] & 0x40;
	s.knop[PAD_Y] = knoppen[0] & 0x80;
	s.knop[PAD_LB] = knoppen[1] & 0x01;
	s.knop[PAD_RB] = knoppen[1] & 0x02;
	s.knop[PAD_VIEW] = knoppen[1] & 0x10;
	s.knop[PAD_MENU] = knoppen[1] & 0x20;
	s.knop[PAD_L3] = knoppen[1] & 0x40;
	s.knop[PAD_R3] = knoppen[1] & 0x80;
	// sommige namaakcontrollers geven de triggers alleen als knop
	s.lt = triggers[0] == 0 && (knoppen[1] & 0x04) ? 1.0 : triggers[0] / 255.0;
	s.rt = triggers[1] == 0 && (knoppen[1] & 0x08) ? 1.0 : triggers[1] / 255.0;
}

bool lees_switch(const uint8_t* b, size_t n, PadStand& s) {
	if (b[0] == 0x3F && n >= 12) {      // zoals hij via bluetooth begint
		const auto stick = [&](int i) { return as(b[i] | b[i + 1] << 8, 32768.0, 32767.0); };
		s.knop[PAD_A] = b[1] & 0x01;      // de onderste, die bij Nintendo B heet
		s.knop[PAD_B] = b[1] & 0x02;
		s.knop[PAD_X] = b[1] & 0x04;
		s.knop[PAD_Y] = b[1] & 0x08;
		s.knop[PAD_LB] = b[1] & 0x10;
		s.knop[PAD_RB] = b[1] & 0x20;
		s.lt = b[1] & 0x40 ? 1.0 : 0.0;
		s.rt = b[1] & 0x80 ? 1.0 : 0.0;
		s.knop[PAD_VIEW] = b[2] & 0x01;
		s.knop[PAD_MENU] = b[2] & 0x02;
		s.knop[PAD_L3] = b[2] & 0x04;
		s.knop[PAD_R3] = b[2] & 0x08;
		pijltjes(b[3], s);
		s.lx = stick(4);
		s.ly = -stick(6);
		s.rx = stick(8);
		s.ry = -stick(10);
		return true;
	}
	if (b[0] == 0x30 && n >= 12) {      // als een ander programma (Steam) hem omgezet heeft
		const auto stick = [](int w) { return as(w, 2048.0, 1400.0); };
		s.knop[PAD_X] = b[3] & 0x01;
		s.knop[PAD_Y] = b[3] & 0x02;
		s.knop[PAD_A] = b[3] & 0x04;
		s.knop[PAD_B] = b[3] & 0x08;
		s.knop[PAD_RB] = b[3] & 0x40;
		s.rt = b[3] & 0x80 ? 1.0 : 0.0;
		s.knop[PAD_VIEW] = b[4] & 0x01;
		s.knop[PAD_MENU] = b[4] & 0x02;
		s.knop[PAD_R3] = b[4] & 0x04;
		s.knop[PAD_L3] = b[4] & 0x08;
		s.knop[PAD_NEER] = b[5] & 0x01;
		s.knop[PAD_OP] = b[5] & 0x02;
		s.knop[PAD_RECHTS] = b[5] & 0x04;
		s.knop[PAD_LINKS] = b[5] & 0x08;
		s.knop[PAD_LB] = b[5] & 0x40;
		s.lt = b[5] & 0x80 ? 1.0 : 0.0;
		s.lx = stick(b[6] | (b[7] & 15) << 8);
		s.ly = stick(b[7] >> 4 | b[8] << 4);
		s.rx = stick(b[9] | (b[10] & 15) << 8);
		s.ry = stick(b[10] >> 4 | b[11] << 4);
		return true;
	}
	return false;
}
}  // namespace

PadMerk pad_merk(unsigned maker, unsigned soort) {
	if (maker == 0x054C) {      // Sony
		if (soort == 0x05C4 || soort == 0x09CC || soort == 0x0BA0) return PadMerk::PS4;
		if (soort == 0x0CE6 || soort == 0x0DF2) return PadMerk::PS5;
	}
	return maker == 0x057E && soort == 0x2009 ? PadMerk::SWITCH : PadMerk::GEEN;
}

const char* pad_merk_naam(PadMerk merk) {
	return merk == PadMerk::PS4 ? "DualShock 4" : merk == PadMerk::PS5 ? "DualSense" : merk == PadMerk::SWITCH ? "Nintendo Switch Pro" : "";
}

bool lees_pad_bericht(PadMerk merk, const uint8_t* b, size_t n, PadStand& uit) {
	if (n < 10) return false;
	if (merk == PadMerk::SWITCH) return lees_switch(b, n, uit);
	if (merk == PadMerk::GEEN) return false;
	if (b[0] == 0x01) {
		if (merk == PadMerk::PS5 && n == 64) sony(b + 1, b + 8, b + 5, uit);      // met een kabel
		else sony(b + 1, b + 5, b + 8, uit);      // PS4, en de PS5 zoals hij via bluetooth begint
		return true;
	}
	// uitgebreide berichten via bluetooth: die komen zodra een ander programma (Steam) erom gevraagd heeft
	if (merk == PadMerk::PS5 && b[0] == 0x31 && n >= 12) {
		sony(b + 2, b + 9, b + 6, uit);
		return true;
	}
	if (merk == PadMerk::PS4 && b[0] >= 0x11 && b[0] <= 0x19 && n >= 12 && (b[1] & 0x80)) {
		sony(b + 3, b + 7, b + 10, uit);
		return true;
	}
	return false;
}

std::vector<PadDruk> PadDrukker::volg(double dt, const PadStand& nu) {
	bool is[PAD_TOETSEN] = {};
	std::copy(nu.knop, nu.knop + PAD_KNOPPEN, is);
	const auto half = [&](int t, double w) { is[t] = w > (was[t] ? 0.35 : 0.5); };
	half(PT_LT, nu.lt);
	half(PT_RT, nu.rt);
	half(PT_L_OP, nu.ly);
	half(PT_L_NEER, -nu.ly);
	half(PT_L_LINKS, -nu.lx);
	half(PT_L_RECHTS, nu.lx);
	half(PT_R_OP, nu.ry);
	half(PT_R_NEER, -nu.ry);
	half(PT_R_LINKS, -nu.rx);
	half(PT_R_RECHTS, nu.rx);
	std::vector<PadDruk> uit;
	for (int t = 0; t < PAD_TOETSEN; t++) {
		if (is[t] != was[t]) {
			uit.push_back({t, is[t], false});
			wacht[t] = 0.3;
		} else if (is[t] && (wacht[t] -= dt) <= 0.0) {
			uit.push_back({t, true, true});
			wacht[t] = 0.12;
		}
		was[t] = is[t];
	}
	return uit;
}

}  // namespace vletspel
