// In het echte spel: de pijltjes voor het gewicht laten de bemanning ook echt verzitten, in de vlet en de schouw.
#include <cmath>
#include <cstdio>
#include <string>

#include "lees_los.h"
#include "test_bemanning.h"
#include "vlet_spel.h"

using namespace vletspel;

/// 0 tot en met 5: vlet en schouw met twee, drie en vier man nagemeten; 6: in het spel.
int test_gewicht(const std::string& spel, int welke) {
	int mis = 0;
	if (welke < 6) {
		AanBoord houding;
		Lijf mal;
		if (!houding.lees(lees_los(spel, "aan_boord.json"), lees_los(spel, "aan_boord.bin")).empty() || !mal.lees(lees_los(spel, "te_voet.json"), lees_los(spel, "te_voet.bin")).empty() || !mal.lees_gebaren(lees_los(spel, "gebaren.json"), lees_los(spel, "gebaren.bin")).empty()) return 1;
		return toets_zitplaatsen(houding, mal, welke);
	}
	for (const bool schouw : {false, true}) {
		const auto meld = [&](bool goed, const char* wat, double a, double b) {
			if (!goed) mis++;
			std::printf("%s gewicht, %s: %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", schouw ? "schouw" : "vlet", wat, a, b);
		};
		VletSpel s;
		if (!s.laad([&](const char* n) { return lees_los(spel, n); }).empty()) return 1;
		s.zet_boot(schouw ? 6 : 3);
		s.zet_windkracht(3.0);
		s.zet_start(-283.0, -351.0, 80.0);
		Invoer vaar;
		vaar.automaat = true;
		vaar.koers_doel = 80.0;
		const auto tik = [&](double sec, double voor, double opzij) {
			Invoer in = vaar;
			in.bemanning_voor = voor, in.uitzitten = opzij;
			for (int i = 0; i < static_cast<int>(sec * 60.0); i++) s.verder(1.0 / 60.0, in);
		};
		const auto midden = [&](int as) {
			double som = 0.0;
			for (size_t i = 1; i < 3; i++) som += s.opvarenden()[i].lijf->heup_in(s.opvarenden()[i].lijf->stand_nu())[static_cast<size_t>(as)] / 2.0;
return som;
		};
		tik(6.0, 0.0, 0.0);
		const double thuis = midden(0), loef = midden(2);
		tik(2.5, 1.0, 0.0);
		tik(9.0, 0.0, 0.0);
		meld(midden(0) > thuis + 0.6, "naar voren", thuis, midden(0));
		tik(5.0, -1.0, 0.0);
		tik(14.0, 0.0, 0.0);
		meld(midden(0) < thuis - 0.6, "naar achteren", thuis, midden(0));
		tik(1.3, 1.0, 0.0);
		tik(10.0, 0.0, 0.0);
		const double terug = midden(0);
		meld(std::fabs(terug - thuis) < 0.15, "weer op hun plaats", thuis, terug);
		const double naar = loef > 0.0 ? -1.0 : 1.0;
		tik(3.5, 0.0, naar);
		tik(4.0, 0.0, 0.0);
		meld(midden(2) * naar > 0.25, "naar de andere kant", loef, midden(2));
	}
	return mis;
}
