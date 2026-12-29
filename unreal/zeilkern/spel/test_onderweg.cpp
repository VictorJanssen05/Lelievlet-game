// Naar de Coolhaven: de vlet schutten in het Kralingseverlaat, en met de mast plat onder een lage brug.
#include <cmath>
#include <cstdio>

#include "voorkeuren.h"
#include "lees_los.h"
#include "meterbeeld.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_onderweg(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s onderweg, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); });
	if (!fout.empty()) {
		std::printf("[FOUT] onderweg, laden: %s\n", fout.c_str());
		return 1;
	}
	const auto draai = [&](double tijd, Invoer in) {
		for (int i = 0; i < static_cast<int>(tijd * 60.0); i++) {
			s.verder(1.0 / 60.0, in);
			in.sluis = in.hijs_groot = in.hijs_fok = false;
		}
	};
	Invoer strijk, knop, niets;
	strijk.hijs_groot = strijk.hijs_fok = true;
	knop.sluis = true;
	s.zet_start(-827.0, 127.6, 294.0);      // midden in de kolk, boeg naar de Boezem
	meld(s.sluisdeuren().size() == 4, "vier paar deuren", static_cast<double>(s.sluisdeuren().size()), 4.0);
	draai(6.0, strijk);
	const double laag = s.boot().plek.y;
	meld(s.meters().sluis_knop, "hier is een knop", 1.0, 1.0);
	meld(!s.sluisdeuren()[0].groen && s.sluisdeuren()[1].groen, "deuren open aan de plas", 0.0, 1.0);
	draai(1.0, knop);
	meld(!s.meters().sluis_knop, "de sluis werkt", 0.0, 0.0);
	draai(45.0, niets);
	const double hoog = s.boot().plek.y;
	meld(std::fabs(hoog - laag - 1.35) < 0.1, "de vlet gaat omhoog met het water (m)", hoog - laag, 1.35);
	meld(std::fabs(s.waterhoogte(s.boot().plek.x, s.boot().plek.z) - 1.35) < 0.15, "het water in beeld (m)", s.waterhoogte(s.boot().plek.x, s.boot().plek.z), 1.35);
	meld(s.sluisdeuren()[0].groen && !s.sluisdeuren()[1].groen, "deuren open aan de Boezem", 1.0, 0.0);
	// met volle zeilen op een dichte deur af: hij blijft binnen
	s.zet_windkracht(5.0);
	s.zet_start(-827.0, 127.6, 114.0);
	draai(20.0, niets);
	const double langs = (s.boot().plek.x + 838.4) * 0.9112 + (s.boot().plek.z - 122.333) * 0.4120;
	meld(langs > 0.0 && langs < 27.1, "vaart niet door een dichte deur (m in de kolk van 27)", langs, 27.1);
	s.zet_windkracht(3.0);
	// voor de sluis: eerst de stootwillen buiten, en die zeggen niets meer als ze hangen
	zet_voorkeur(MELDINGEN, 1.0);
	const auto pil = [&] {
		for (const MeterDing& d : meterbeeld(s.meters(), MeterVraag())) if (d.tekst.find("stootwillen buiten") != std::string::npos) return true;
		return false;
	};
	Invoer wil;
	wil.stootwillen = true;
	s.zet_start(-1062.0, -95.0, 0.0);      // eerst ver weg: anders kom je uit de kolk en ben je al geschut
	s.verder(1.0 / 60.0, niets);
	s.zet_start(-855.0, 114.0, 114.0);
	draai(6.0, strijk);
	meld(s.meters().wil_tip == 1 && pil(), "voor de sluis: hang je stootwillen buiten", s.meters().wil_tip, 1.0);
	s.verder(1.0 / 60.0, wil);
	meld(s.meters().wil_tip == 0 && s.meters().stootwillen && !pil(), "ze hangen buiten: geen melding meer", s.meters().wil_tip, 0.0);
	s.verder(1.0 / 60.0, wil);
	// wrikken naar de eerste lage brug over de Boezem
	const double koers = std::atan2(-1094.0 + 921.0, 140.0 + 80.0) * 180.0 / 3.14159265;
	s.zet_start(-1062.0, -95.0, koers);
	Invoer wrik;
	wrik.automaat = true;
	wrik.koers_doel = koers;
	s.verder(1.0 / 60.0, wrik);
	meld(s.meters().brug.find("Strijk") != std::string::npos, "waarschuwt voor de lage brug", 1.0, 1.0);
	draai(6.0, strijk);
	wrik.grootschoot = -1.0;
	double plat = 0.0;
	for (int i = 0; i < 60 * 200 && s.boot().plek.z > -205.0; i++) {
		s.verder(1.0 / 60.0, wrik);
		if (s.boot().plek.z < -120.0 && s.boot().plek.z > -132.0) plat = std::fmax(plat, -s.deel(MAST).y.x);
	}
	meld(s.boot().plek.z < -204.0, "wrikt onder twee bruggen door tot z", s.boot().plek.z, -205.0);
	meld(plat > 0.95, "de mast ligt plat onder de brug", plat, 0.99);
	draai(5.0, niets);
	meld(s.deel(MAST).y.y > 0.99 && s.deel(STAGEN).zichtbaar, "erna staat de mast weer", s.deel(MAST).y.y, 1.0);
	// roep hier de RIB: hij ligt op het hoge water van de Boezem, en blijft daar ook als je weer uitstapt
	Invoer roep;
	roep.roep_motorboot = true;
	s.verder(1.0 / 60.0, roep);
	double hoogst = -9.0, laagst = 9.0;
	for (int i = 0; i < 60 * 6; i++) {
		s.verder(1.0 / 60.0, niets);
		hoogst = std::fmax(hoogst, s.vaartuig().plek.y), laagst = std::fmin(laagst, s.vaartuig().plek.y);
	}
	const bool op_peil = s.aan_stuur() >= 0;
	// de RIB vaart de Coolhaven in, en later de plas weer op: het spel zegt dat je er bent. Begin je er, dan zegt het niets
	const auto vaar = [&](double x, double z, double graden, double seconden) {
		std::string uit;
		s.leg_motorboot(0, x, z, graden);
		for (int i = 0; i < seconden * 60; i++) {
			Invoer in;
			in.gas = seconden > 4.0 ? 1.0 : 0.0;
			s.verder(1.0 / 60.0, in);
			if (!s.meters().bericht.empty()) uit += s.meters().bericht + "/";
		}
		return uit;
	};
	const std::string aankomst = vaar(-3815.0, 2918.0, 80.0, 12.0), begin = vaar(-3700.0, 2950.0, 80.0, 3.0);
	meld(aankomst.find("in de Coolhaven") != std::string::npos && begin.find("Coolhaven") == std::string::npos, "in de Coolhaven: je bent er (tekens)", static_cast<double>(aankomst.size()), static_cast<double>(begin.size()));
	meld(op_peil && laagst > 1.2 && hoogst < 1.7, "de RIB komt achter de sluis op het water liggen (m)", laagst, hoogst);
	return mis;
}
