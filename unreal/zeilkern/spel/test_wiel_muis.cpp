// Het actiewiel met toetsenbord en muis: Tab vasthouden, aanwijzen, klikken, scrollen en loslaten.
#include <cmath>
#include <cstdio>

#include "pad.h"
#include "toetsen.h"
#include "voorkeuren.h"

using namespace vletspel;

int test_wiel_muis(VletSpel& s) {
	int mis = 0;
	const auto kijk = [&](bool goed, const std::string& wat) {
		if (!goed) mis++;
		std::printf("%s wiel met de muis: %s\n", goed ? "[GOED]" : "[FOUT]", wat.c_str());
	};
	Pad pad;
	PadUit uit;
	Invoer in;
	const auto muis = [&](WielMuis w, double seconden = 1.0 / 60.0) {
		for (int i = 0; i < std::lround(seconden * 60.0); i++) {
			in = Invoer();
			uit = PadUit();
			pad.met_toets(1.0 / 60.0, w, s.meters(), "volgen", in, uit);
			pad.volg(1.0 / 60.0, PadStand(), s.meters(), "volgen", in, uit);
			s.verder(1.0 / 60.0, in);
			w.klik = false;
			w.blad = 0;
			w.dx = w.dy = 0.0;
		}
	};
	/// Wijst deze knop aan op het blad dat voor ligt.
	const auto naar = [&](const std::string& naam, bool wijzer) {
		for (int b = 0; b < static_cast<int>(pad.bladen().size()); b++) {
			const auto& k = pad.bladen()[static_cast<size_t>(pad.blad())].knoppen;
			for (size_t i = 0; i < k.size(); i++) {
				if (k[i].naam != naam) continue;
				const double h = 6.283185307179586 * static_cast<double>(i) / static_cast<double>(k.size());
				WielMuis w;
				w.neer = true;
				w.wijzer = wijzer;
				w.x = 960.0 + 300.0 * std::sin(h);
				w.y = 540.0 - 300.0 * std::cos(h);
				w.dx = 400.0 * std::sin(h);
				w.dy = -400.0 * std::cos(h);
				muis(w);
				return pad.gekozen() == static_cast<int>(i);
			}
			WielMuis w;
			w.neer = true;
			w.blad = 1;
			muis(w);
		}
		return false;
	};
	WielMuis tab, los;
	tab.neer = true;
	const double kaartje_was = wil(KAARTJE);
	muis(tab, 0.1);
	const bool niet_open = !pad.wiel_open();
	muis(los);
	kijk(niet_open && in.kaart && !pad.wiel_open(), "Tab kort drukken is het kaartje");
	zet_voorkeur(KAARTJE, kaartje_was);

	muis(tab, 0.3);
	const bool open = pad.wiel_open() && pad.gekozen() == -1;
	muis(los);
	kijk(open && !pad.wiel_open() && !in.kaart && wil(KAARTJE) == kaartje_was, "Tab vasthouden opent het wiel, en niets kiezen doet niets");

	const bool op = s.meters().grootzeil_op;
	muis(tab, 0.3);
	const bool wees = naar(op ? "Grootzeil strijken" : "Grootzeil hijsen", false);
	muis(los);
	kijk(wees && s.meters().grootzeil_op != op, "aanwijzen met de muis en loslaten");
	muis(tab, 0.3);
	pad.beeld(1920.0, 960.0, 540.0, s.meters());
	const bool wees2 = naar(op ? "Grootzeil hijsen" : "Grootzeil strijken", true);
	muis(los);
	kijk(wees2 && s.meters().grootzeil_op == op, "en ook als de muis te zien is");

	const double kracht = s.meters().windkracht;
	muis(tab, 0.3);
	const bool blad = naar("Meer wind", false) && pad.blad() > 0;
	WielMuis klik = tab;
	klik.klik = klik.links = true;
	muis(klik);
	muis(tab);
	muis(klik);
	const bool bleef = pad.wiel_open();
	muis(los);
	muis(los, 0.2);
	kijk(blad && bleef && std::fabs(s.meters().windkracht - kracht - 2.0) < 0.01, "scrollen naar een ander blad, en twee keer klikken met het wiel open");
	s.zet_windkracht(kracht);

	const double val = s.meters().piekeval;
	muis(tab, 0.3);
	const bool trim = naar("Piekeval", false);
	WielMuis vast = tab;
	(val > 0.5 ? vast.rechts : vast.links) = true;
	muis(vast, 0.5);
	muis(los);
	kijk(trim && std::fabs(std::fabs(s.meters().piekeval - val) - 0.25) < 0.02, "trimmen met de muisknoppen");

	muis(tab, 0.3);
	pad.los(PadStand());
	muis(tab, 0.5);
	kijk(!pad.wiel_open(), "na het menu opent hij niet vanzelf weer");
	muis(los);

	zet_toets(KAART_TOETS, "Insert");
	muis(tab, 0.1);
	muis(los);
	const bool apart = !in.kaart;
	lees_toetsen("hozen=Tab kaart=L");
	const bool oud = toets_van(WIEL_TOETS).empty() && toets_van(HOZEN) == "Tab";
	herstel_toetsen();
	kijk(apart && oud && toets_van(WIEL_TOETS) == "Tab" && toets_van(KAART_TOETS) == "Tab", "een andere toets voor het kaartje of het wiel");
	return mis;
}
