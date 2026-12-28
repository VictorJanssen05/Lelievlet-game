// PlayStation- en Switch-controllers: nagemaakte berichten, en of ingedrukt houden goed herhaalt.
#include <cstdio>
#include <string>

#include "pad_ander.h"

using namespace vletspel;

int test_pad_ander() {
	int mis = 0;
	const auto kijk = [&](bool goed, const std::string& wat) {
		if (!goed) mis++;
		std::printf("%s andere controller: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
	};
	// stick links helemaal omhoog en rechts, stick rechts los, kruisje, pijltje rechts, L1, Options, R2 half
	const auto sony = [&](PadMerk m, size_t lengte, uint8_t id, int sticks, int knoppen, int triggers) {
		std::vector<uint8_t> b(lengte);
		b[0] = id;
		if (sticks == 3) b[1] = 0xC0;
		b[sticks] = 255;
		b[sticks + 1] = 0;
		b[sticks + 2] = 128;
		b[sticks + 3] = 127;
		b[knoppen] = 0x20 | 2;
		b[knoppen + 1] = 0x01 | 0x20 | 0x08;
		b[triggers + 1] = 128;
		PadStand s;
		if (!lees_pad_bericht(m, b.data(), b.size(), s)) return false;
		int aantal = 0;
		for (const bool k : s.knop) aantal += k;
		return s.lx == 1.0 && s.ly == 1.0 && s.rx == 0.0 && s.ry == 0.0 && s.lt == 0.0 && s.rt > 0.49 && s.rt < 0.51 && aantal == 4 && s.knop[PAD_A] && s.knop[PAD_RECHTS] && s.knop[PAD_LB] && s.knop[PAD_MENU];
	};
	kijk(sony(PadMerk::PS4, 64, 0x01, 1, 5, 8), "PlayStation 4 met kabel");
	kijk(sony(PadMerk::PS4, 547, 0x01, 1, 5, 8) && sony(PadMerk::PS4, 547, 0x11, 3, 7, 10), "PlayStation 4 via bluetooth, gewoon en uitgebreid");
	kijk(sony(PadMerk::PS5, 64, 0x01, 1, 8, 5), "PlayStation 5 met kabel");
	kijk(sony(PadMerk::PS5, 78, 0x01, 1, 5, 8) && sony(PadMerk::PS5, 10, 0x01, 1, 5, 8) && sony(PadMerk::PS5, 78, 0x31, 2, 9, 6), "PlayStation 5 via bluetooth, gewoon en uitgebreid");
	{
		const uint8_t gewoon[12] = {0x3F, 0x01 | 0x80, 0x02, 6, 0xFF, 0xFF, 0, 0, 0, 0x80, 0, 0x80};
		const uint8_t vol[12] = {0x30, 0, 0, 0x04 | 0x80, 0x02, 0x08, 0xFF, 0xFF, 0xFF, 0x00, 0x08, 0x80};
		PadStand a, b;
		const bool lukt = lees_pad_bericht(PadMerk::SWITCH, gewoon, 12, a) && lees_pad_bericht(PadMerk::SWITCH, vol, 12, b);
		const auto goed = [](const PadStand& s) { return s.knop[PAD_A] && s.rt == 1.0 && s.lt == 0.0 && s.knop[PAD_MENU] && s.knop[PAD_LINKS] && !s.knop[PAD_OP] && s.lx == 1.0 && s.ly == 1.0 && s.rx == 0.0 && s.ry == 0.0; };
		kijk(lukt && goed(a) && goed(b), "Switch Pro via bluetooth, gewoon en uitgebreid");
	}
	{
		PadStand s;
		s.knop[PAD_A] = true;
		const uint8_t vreemd[20] = {0x05, 255, 255};
		kijk(!lees_pad_bericht(PadMerk::PS5, vreemd, 20, s) && !lees_pad_bericht(PadMerk::PS4, vreemd, 3, s) && !lees_pad_bericht(PadMerk::GEEN, vreemd, 20, s) && s.knop[PAD_A], "een ander bericht verandert niets");
	}
	kijk(pad_merk(0x054C, 0x0CE6) == PadMerk::PS5 && pad_merk(0x054C, 0x09CC) == PadMerk::PS4 && pad_merk(0x057E, 0x2009) == PadMerk::SWITCH && pad_merk(0x045E, 0x0B13) == PadMerk::GEEN, "een Xbox-controller laat hij aan Unreal over");
	{
		bool namen = true;
		const auto heet = [&](PadMerk m, const char* a) { zet_pad_soort(pad_merk_naam(m)); namen = namen && pad_naam(PAD_A) == a; };
		heet(PadMerk::PS4, "Kruisje");
		heet(PadMerk::PS5, "Kruisje");
		heet(PadMerk::SWITCH, "B");
		zet_pad_soort("XInputController");
		kijk(namen, "de namen van de knoppen kloppen erbij");
	}
	{
		PadDrukker d;
		PadStand s;
		s.knop[PAD_A] = true;
		s.ly = -0.8;
		const auto eerst = d.volg(0.016, s);
		int herhaald = 0;
		for (int i = 0; i < 60; i++) for (const PadDruk& p : d.volg(1.0 / 60.0, s)) herhaald += p.toets == PT_L_NEER && p.neer && p.herhaling;
		s.knop[PAD_A] = false;
		s.ly = -0.4;      // nog niet los: anders trilt hij rond de helft
		const auto dan = d.volg(0.016, s);
		s.ly = 0.0;
		const auto los = d.volg(0.016, s);
		kijk(eerst.size() == 2 && eerst[0].toets == PAD_A && eerst[1].toets == PT_L_NEER && !eerst[1].herhaling && herhaald >= 5 && herhaald <= 7 && dan.size() == 1 && !dan[0].neer && los.size() == 1 && los[0].toets == PT_L_NEER && !los[0].neer && d.volg(1.0, s).empty(),
				"ingedrukt houden herhaalt, en alles komt weer los");
	}
	return mis;
}
