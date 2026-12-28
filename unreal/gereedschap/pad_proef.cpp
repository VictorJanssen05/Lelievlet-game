// Los programma om een echte controller te proberen zonder Unreal: laat zien wat het spel zou lezen. Gebouwd door .github/workflows/unreal_controller.yml.
//   pad_proef.exe        een minuut lang kijken wat er ingedrukt wordt
//   pad_proef.exe test   de nagemaakte berichten uit test_pad_ander.cpp
#include <chrono>
#include <cstdio>
#include <string>
#include <thread>

#include "pad_lezer.h"

int test_pad_ander();

int main(int argc, char**) {
	if (argc > 1) {
		const int mis = test_pad_ander();
		vletspel::PadLezer lezer;      // beginnen en stoppen zonder controller mag niet blijven hangen
		std::this_thread::sleep_for(std::chrono::milliseconds(300));
		return mis;
	}
	std::printf("Druk op de knoppen van je controller.\n");
	vletspel::PadLezer lezer;
	std::string vorige = "-";
	for (int i = 0; i < 1200; i++) {
		vletspel::PadStand s;
		const vletspel::PadMerk merk = lezer.stand(s);
		vletspel::zet_pad_soort(vletspel::pad_merk_naam(merk));
		std::string nu = merk == vletspel::PadMerk::GEEN ? "geen PlayStation- of Switch-controller (of hij komt al als Xbox-controller binnen)" : std::string(vletspel::pad_merk_naam(merk)) + ":";
		if (merk != vletspel::PadMerk::GEEN) {
			for (int k = 0; k < vletspel::PAD_KNOPPEN; k++) if (s.knop[k]) nu += " " + vletspel::pad_naam(static_cast<vletspel::PadKnop>(k));
			char assen[80];
			std::snprintf(assen, sizeof assen, "  links %.1f %.1f  rechts %.1f %.1f  L2 %.1f  R2 %.1f", s.lx, s.ly, s.rx, s.ry, s.lt, s.rt);
			nu += assen;
		}
		if (nu != vorige) std::printf("%s\n", nu.c_str());
		std::fflush(stdout);
		vorige = nu;
		std::this_thread::sleep_for(std::chrono::milliseconds(50));
	}
	return 0;
}
