// Je eigen boot slepen met de Thor, de Baldur, de RIB en de Avontuur: aanhaken, wegvaren, een bocht, stoppen en losgooien.
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_sleep(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	const auto vaar = [&](double tijd, double gas, double roer) {
		Invoer in;
		in.gas = gas;
		in.roer = roer;
		for (int i = 0; i < static_cast<int>(tijd * 60.0); i++) s.verder(1.0 / 60.0, in);
	};
	const auto ver = [&] {
		const Punt a = s.boot().plek, b = s.vaartuig().plek;
		return std::hypot(a.x - b.x, a.z - b.z);
	};
	Invoer lijn, wissel;
	lijn.vastmaken = true;
	wissel.in_uit = true;
	for (int nr : {2, 1, 0, 3}) {
		if (nr == 3) s.leg_motorboot(2, 0.0, 60.0, 90.0);      // de Thor lag nog op zijn weg
		s.zet_start(-283.0, -351.0, 73.0);
		Invoer strijk;
		strijk.hijs_groot = strijk.hijs_fok = true;
		s.verder(1.0 / 60.0, strijk);
		vaar(25.0, 0.0, 0.0);
		s.neem_sleper(nr);
		const std::string naam = s.motorboten()[nr].naam;
		if (nr == 3) s.verder(1.0 / 60.0, lijn);      // de Avontuur gooit eerst zijn landvasten los
		vaar(0.4, 1.0, 0.0);      // losvaren
		meld(s.meters().kan_haken && ver() > 4.0, naam + " kan aanhaken (m tussen de boten)", ver(), 0.0);
		s.verder(1.0 / 60.0, lijn);
		meld(s.meters().sleper == naam && !s.meters().kan_haken, naam + " aangehaakt", 0.0, 0.0);
		const Punt begin = s.boot().plek;
		vaar(20.0, 1.0, 0.0);
		double trek = 0.0;      // gemiddeld, want een lijn snokt
		for (int i = 0; i < 50; i++) vaar(0.1, 1.0, 0.0), trek += s.meters().sleep_n / 50.0;
		const Punt weg = s.boot().plek;
		const double af = std::hypot(weg.x - begin.x, weg.z - begin.z);
		meld(af > 25.0 && ver() < (nr == 3 ? 21.0 : 18.0) && trek > 50.0, naam + " sleept, " + std::to_string(ver()) + " m tussen de boten (m gevaren, N in de lijn)", af, trek);
		size_t te_zien = 0;
		for (size_t i = s.lijnen().size() - 10; i < s.lijnen().size(); i++) te_zien += s.lijnen()[i].zichtbaar ? 1 : 0;
		meld(te_zien == 10, naam + " de lijn is te zien (stukjes)", static_cast<double>(te_zien), 0.0);
		vaar(8.0, 0.0, 0.6);
		meld(!s.meters().sleper.empty() && ver() < (nr == 3 ? 19.0 : 18.0), naam + " bocht (m tussen de boten, N)", ver(), s.meters().sleep_n);      // de Avontuur: 17,7 tot 18,1 m, naar de wind van dat moment
		Invoer houd = lijn;      // losgooien: een dikke tel vasthouden
		houd.vast_houd = true;
		s.verder(1.0 / 60.0, houd);
		houd.vastmaken = false;
		for (int i = 0; i < 75; i++) s.verder(1.0 / 60.0, houd);
		const double eerst = ver();
		vaar(10.0, 0.6, 0.0);
		meld(s.meters().sleper.empty() && ver() > eerst + 4.0, naam + " losgegooid en weggevaren (m tussen de boten, eerst)", ver(), eerst);
	}
	// opnieuw beginnen maakt de sleep los
	s.zet_start(-283.0, -351.0, 73.0);
	s.neem_sleper(2);
	vaar(0.4, 1.0, 0.0);
	s.verder(1.0 / 60.0, lijn);
	const bool hing = !s.meters().sleper.empty();
	s.zet_start(-283.0, -351.0, 73.0);
	vaar(0.1, 0.0, 0.0);
	size_t over = 0;
	for (size_t i = s.lijnen().size() - 10; i < s.lijnen().size(); i++) over += s.lijnen()[i].zichtbaar ? 1 : 0;
	meld(s.meters().sleper.empty() && over == 0, "opnieuw beginnen maakt de sleep los (hing hij, stukjes lijn over)", hing ? 1.0 : 0.0, static_cast<double>(over));
	return mis;
}
