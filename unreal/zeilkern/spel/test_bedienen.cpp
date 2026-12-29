// Sturen met de muis, de ontwikkelmodus, grotere tekst en de RIB met turbo.
#include <algorithm>
#include <cmath>
#include <cstdio>

#include "bedien_paneel.h"
#include "hud_maat.h"
#include "meterbeeld.h"
#include "voorkeuren.h"

using namespace vletspel;

int test_bedienen(VletSpel& s) {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat) {
		if (!goed) mis++;
		std::printf("%s bedienen: %s\n", goed ? "[GOED]" : "[FOUT]", wat);
	};
	BedienPaneel p;
	const auto beeld = [&](const BedienPaneel::Muis& m, double roer = 0.0, int keer = 1) {
		for (int i = 0; i < keer; i++) {
			p.werk(1920.0, true, m, s.meters());
			Invoer in;
			in.roer = roer;
			in.zet = p.verschoven();
			in.zwaard = p.drukt(ZWAARD_OP_NEER);
			s.verder(1.0 / 60.0, in);
		}
	};
	/// Waar een tekst van het paneel staat.
	const auto plek = [&](const std::string& begin) {
		BedienPaneel::Muis m;
		for (const MeterDing& d : p.beeld(s.meters())) if (d.soort == MeterDing::TEKST && d.tekst.rfind(begin, 0) == 0) m.x = d.punten[0], m.y = d.punten[1];
		return m;
	};
	const auto sleep = [&](double x, double y) {
		beeld({x, y, true, true});
		beeld({x, y, false, true});
		const bool pakt = p.pakt();
		beeld({x, y, false, false});
		return pakt && !p.pakt();
	};
	lees_instellingen("");
	s.zet_start(-283.0, -351.0, 73.0);
	beeld({});
	kijk(!p.aan() && p.beeld(s.meters()).empty(), "zonder de instelling staat er niets");
	for (const double groot : {0.0, 2.0}) {
		lees_instellingen("");
		s.zet_start(-283.0, -351.0, 73.0);
		zet_voorkeur(MUIS_STUREN, 1.0);
		zet_voorkeur(TEKST_MAAT, groot);
		beeld({});
		const double k = hud_maat(1920.0);
		kijk(p.aan() && k == 1.0 + groot * 0.1, "het paneel gaat open");
		const auto roer = plek("Roer"), grt = plek("Groot"), fok = plek("Fok");
		kijk(sleep(roer.x + 75.0 * k, roer.y + 48.0 * k), "aan het roer slepen");
		beeld({}, 0.0, 90);
		kijk(std::fabs(s.meters().roer - 0.5) < 0.06, "het roer blijft staan waar je het zet");
		beeld({}, -1.0, 60);
		beeld({}, 0.0, 120);
		kijk(std::fabs(s.meters().roer - 0.5) > 0.2, "tot je weer zelf stuurt");
		kijk(sleep(grt.x, grt.y - 12.0 * k - 85.0 * k) && std::fabs(s.meters().grootschoot - 0.5) < 0.03, "de grootschoot half");
		kijk(sleep(fok.x, fok.y - 12.0 * k) && s.meters().fokkenschoot > 0.97, "de fok helemaal los");
		kijk(!sleep(900.0, 400.0) && std::fabs(s.meters().grootschoot - 0.5) < 0.03, "ernaast klikken is rondkijken");
	}
	lees_instellingen("");
	zet_voorkeur(ONTWIKKEL, 1.0);
	zet_voorkeur(MELDINGEN, 1.0);
	for (const double groot : {0.0, 2.0}) {      // lange meldingen staan naast het paneel, niet eroverheen
		zet_voorkeur(TEKST_MAAT, groot);
		Meters m;
		m.water_kg = 30.0;
		m.fok_bak = m.grootzeil_op = m.fok_op = true;
		m.zeiltip = ZeilTip::TE_STRAK;
		MeterVraag v;
		v.breed = 1920.0;
		v.schuiven = true;
		bool vrij = true;
		const double rechts = HUD_RAND + 480.0 * std::fmin(1.15, hud_maat(v.breed));
		for (const MeterDing& d : meterbeeld(m, v))
			if (d.soort == MeterDing::VAK && d.punten[1] > 180.0f && d.punten[1] < 700.0f) vrij = vrij && d.punten[0] > rechts && d.punten[0] + d.punten[2] < v.breed;
		kijk(vrij, "de meldingen staan naast de schuiven");
	}
	zet_voorkeur(TEKST_MAAT, 0.0);
	zet_voorkeur(MELDINGEN, 0.0);
	beeld({});
	const auto zwaard = plek("Zwaard"), piek = plek("Piekeval"), scouts = plek("Aan boord"), uitzit = plek("Uitzitten: ");
	beeld({zwaard.x, zwaard.y + 8.0, true, true});
	beeld({}, 0.0, 240);
	kijk(s.meters().zwaard < 0.1, "de knop haalt het zwaard een keer op");
	kijk(sleep(piek.x + 436.0, piek.y + 34.0) && s.meters().piekeval == 1.0, "het piekeval helemaal strak");
	kijk(sleep(scouts.x + 430.0, scouts.y + 34.0) && s.meters().scouts == 4, "met z'n vieren aan boord");
	kijk(sleep(uitzit.x, uitzit.y + 34.0) && !s.meters().vanzelf_uitzitten, "zelf uitzitten");

	const auto hard = [&](bool turbo) {
		lees_instellingen("");
		if (turbo) zet_voorkeur(ONTWIKKEL, 1.0);
		zet_voorkeur(RIB_TURBO, 1.0);      // zonder ontwikkelmodus telt hij niet
		s.zet_start(-283.0, -351.0, 73.0);
		s.neem_sleper(0);
		double top = 0.0;
		Invoer in;
		in.gas = 1.0;
		for (int i = 0; i < 60 * 14; i++) {
			s.verder(1.0 / 60.0, in);
			top = std::max(top, s.meters().vaart_ms * 3.6);
		}
		return top;
	};
	const double gewoon = hard(false);
	const bool stil = !s.meters().turbo;
	const double turbo = hard(true);
	std::printf("de RIB haalt %.0f km per uur, met turbo %.0f\n", gewoon, turbo);
	kijk(stil && s.meters().turbo && s.meters().motor_soort == "rib" && gewoon < 60.0 && turbo > 100.0, "turbo alleen in de ontwikkelmodus");
	kijk(voorkeur_te_zien(RIB_TURBO), "de turbo staat op het scherm");
	lees_instellingen("");
	kijk(!voorkeur_te_zien(RIB_TURBO), "en anders niet");
	s.zet_start(-283.0, -351.0, 73.0);
	return mis;
}
