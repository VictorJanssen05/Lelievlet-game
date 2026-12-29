// De zeiltips: ze komen als er iets aan de hand is, en blijven weg als je gewoon goed zeilt.
#include <cmath>
#include <cstdio>

#include "meterbeeld.h"
#include "toetsen.h"
#include "voorkeuren.h"
#include "zeil_tips.h"

using namespace vletspel;

int test_tips(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s tips, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	// elke tip apart: hij komt niet bij een korte beweging, wel als het zo blijft, en gaat weer weg
	const auto proef = [&](const std::string& naam, ZeilTip wil, const zeil::BoatPhysics& boot) {
		ZeilTips t;
		const zeil::BoatPhysics recht;
		for (int i = 0; i < 15; i++) t.stap(boot, true, 1.0, 1.0 / 60.0);
		const bool rustig = t.nu() == ZeilTip::GEEN;
		for (int i = 0; i < 600; i++) t.stap(boot, true, 1.0, 1.0 / 60.0);
		const bool er = t.nu() == wil;
		for (int i = 0; i < 600; i++) t.stap(recht, true, 1.0, 1.0 / 60.0);
		meld(rustig && er && t.nu() == ZeilTip::GEEN, naam, rustig, er);
	};
	zeil::BoatPhysics b;
	b.phi = -0.6;
	proef("veel helling", ZeilTip::HELLING, b);
	b.boom_in_water = true;
	proef("de giek in het water gaat voor", ZeilTip::GIEK, b);
	b = zeil::BoatPhysics();
	b.pitch = -0.05;
	proef("de boeg te diep", ZeilTip::BOEG_DIEP, b);
	b.pitch = 0.05;
	proef("de spiegel te diep", ZeilTip::SPIEGEL_DIEP, b);
	b = zeil::BoatPhysics();
	b.board_load = 1.4;
	b.u = 0.6;
	proef("opzij wegdrijven", ZeilTip::DRIJFT_AF, b);
	ZeilTips w;
	w.stap(b, true, 1.2, 1.0 / 60.0);
	const bool vlaag = w.vlaag();
	w.stap(b, true, 1.1, 1.0 / 60.0);
	const bool nog = w.vlaag();
	w.stap(b, true, 1.0, 1.0 / 60.0);
	meld(vlaag && nog && !w.vlaag(), "een vlaag", vlaag, nog);

	// klem: stil tegen iets aan komt de tip na vijf tellen, in een parkoers niet, en hij gaat weg als je loskomt
	b = zeil::BoatPhysics();
	b.afduw_t = 1.0;
	ZeilTips k, p;
	for (int i = 0; i < 4 * 60; i++) k.stap(b, true, 1.0, 1.0 / 60.0, true);
	const bool nog_niet = k.nu() == ZeilTip::GEEN;
	for (int i = 0; i < 2 * 60; i++) k.stap(b, true, 1.0, 1.0 / 60.0, true), p.stap(b, true, 1.0, 1.0 / 60.0, false);
	const bool klem = k.nu() == ZeilTip::KLEM;
	b.afduw_t = 0.0;
	for (int i = 0; i < 4 * 60; i++) k.stap(b, true, 1.0, 1.0 / 60.0, true);
	meld(nog_niet && klem && p.nu() == ZeilTip::GEEN && k.nu() == ZeilTip::GEEN, "klem tegen een steiger", nog_niet, klem);

	// vrij zeilen: stil in de wind, en een schoot die lang verkeerd staat
	const auto koers_proef = [&](const std::string& naam, ZeilTip wil, double vaart, ZeilKoers kk) {
		ZeilTips t, les, kade;
		zeil::BoatPhysics boot;
		boot.u = vaart;
		kk.er = true;
		for (int i = 0; i < 4 * 60; i++) t.stap(boot, true, 1.0, 1.0 / 60.0, true, kk);
		const bool wacht = t.nu() == ZeilTip::GEEN;
		for (int i = 0; i < 8 * 60; i++) t.stap(boot, true, 1.0, 1.0 / 60.0, true, kk);
		const bool er = t.nu() == wil;
		kk.er = false;
		for (int i = 0; i < 12 * 60; i++) t.stap(boot, true, 1.0, 1.0 / 60.0, false, kk), les.stap(boot, true, 1.0, 1.0 / 60.0, false, kk);
		kk.er = true;
		kk.ruimte = false;
		for (int i = 0; i < 12 * 60; i++) kade.stap(boot, true, 1.0, 1.0 / 60.0, true, kk);
		const bool schoot = wil == ZeilTip::TE_LOS || wil == ZeilTip::TE_STRAK;
		meld(wacht && er && t.nu() == ZeilTip::GEEN && les.nu() == ZeilTip::GEEN && (kade.nu() == ZeilTip::GEEN) == schoot, naam, wacht, er);
	};
	koers_proef("stil in de wind, boeg links ervan", ZeilTip::IN_WIND_LINKS, 0.1, {true, -15.0, 0.2});
	koers_proef("stil in de wind, boeg rechts ervan", ZeilTip::IN_WIND_RECHTS, 0.1, {true, 15.0, 0.2});
	koers_proef("schoot te los", ZeilTip::TE_LOS, 0.6, {true, -60.0, 0.9});
	koers_proef("schoot te strak", ZeilTip::TE_STRAK, 0.6, {true, 150.0, 0.1});

	// zonder zeilen staat er hoe je verder komt, met een zeil erop niet
	Meters neer;
	neer.zwaard = 1.0;
	neer.grootzeil_op = neer.fok_op = false;
	MeterVraag toets, pad;
	pad.controller = true;
	const std::string met_toets = zeilstand_tekst(neer, toets), met_pad = zeilstand_tekst(neer, pad);
	neer.kan_roeien = true;
	const std::string met_riemen = zeilstand_tekst(neer, toets);
	neer.roeit = true;
	meld(met_riemen == "Zeilen neer. Wrikken: W. Hijsen: 7 en 8. Roeien: ;" && zeilstand_tekst(neer, toets).empty(), "zeilen neer: ook roeien, en weg als je roeit", met_riemen.size(), 0.0);
	neer.roeit = false;
	neer.fok_op = true;
	meld(met_toets == "Zeilen neer. Wrikken: W. Hijsen: 7 en 8" && met_pad.find("RT") != std::string::npos && zeilstand_tekst(neer, toets) == "Grootzeil neer", "zeilen neer: hoe je ze hijst", met_toets.size(), met_pad.size());

	// en in het spel zelf: wie doet wat de tip zegt, komt weg
	for (const double bft : {3.0, 5.0}) {
		for (const double naast : {-12.0, 12.0}) {
			s.zet_windkracht(bft);
			s.zet_start(0.0, 0.0, std::fmod(s.meters().wind_uit + naast + 360.0, 360.0));
			Invoer in;
			in.zet = {{Zet::GROOT, 0.3}, {Zet::FOK, 0.3}};
			double tip_na = -1.0, weg_na = -1.0;
			for (int i = 0; i < 90 * 60 && weg_na < 0.0; i++) {
				const ZeilTip t = s.meters().zeiltip;
				if (tip_na < 0.0 && (t == ZeilTip::IN_WIND_LINKS || t == ZeilTip::IN_WIND_RECHTS)) tip_na = i / 60.0;
				const bool in_wind = t == ZeilTip::IN_WIND_LINKS || t == ZeilTip::IN_WIND_RECHTS;
				in.fok_over = in_wind != s.meters().fok_bak;      // bak zolang de tip er staat, en daarna weer terug
				in.roer = t == ZeilTip::IN_WIND_LINKS ? -1.0 : t == ZeilTip::IN_WIND_RECHTS ? 1.0 : 0.0;
				s.verder(1.0 / 60.0, in);
				in.zet.clear();
				if (i > 600 && std::fabs(s.meters().wind_hoek) > 45.0 && s.meters().vaart_kn > 0.9) weg_na = i / 60.0;
			}
			meld(weg_na > 0.0 && weg_na < (tip_na < 0.0 ? 40.0 : tip_na + 35.0), "uit de wind komen bij windkracht " + std::to_string(static_cast<int>(bft)) + " (tip na, weg na)", tip_na, weg_na);
		}
	}

	{      // wrikken tegen harde wind in: na een halve minuut zegt hij dat zeilen sneller gaat; voor de wind, met vaart of bij een sluis niet
		zeil::BoatPhysics boot;
		const auto na = [&](double vaart, double rel, bool wrikt, int tellen) {
			ZeilTips t;
			ZeilKoers kk;
			kk.wrikt = wrikt, kk.rel = rel, boot.u = vaart;
			for (int i = 0; i < tellen * 60; i++) t.stap(boot, true, 1.0, 1.0 / 60.0, true, kk);
			return t.nu() == ZeilTip::WRIKT_TEGEN;
		};
		const bool er = na(0.3, 20.0, true, 30) && na(0.3, -20.0, true, 30);
		meld(er && !na(0.3, 20.0, true, 20) && !na(0.9, 20.0, true, 40) && !na(0.3, 150.0, true, 40) && !na(0.3, 20.0, false, 40), "wrikken tegen de wind in", er, 1.0);
	}

	// midden op de plas met de schoten goed: geen tip
	const double wind = s.meters().windkracht;
	for (const double bft : {3.0, 4.0}) {
		for (const double hoek : {55.0, 90.0, 135.0}) {
			s.zet_start(0.0, 0.0, std::fmod(s.meters().wind_uit + hoek, 360.0));
			s.zet_windkracht(bft);
			const double los = hoek < 60.0 ? 0.08 : hoek < 100.0 ? 0.3 : 0.7;
			Invoer in;
			in.automaat = true;
			in.koers_doel = std::fmod(s.meters().wind_uit + hoek, 360.0);
			in.zet = {{Zet::GROOT, los}, {Zet::FOK, los}};
			int met = 0;
			for (int i = 0; i < 60 * 60; i++) {
				s.verder(1.0 / 60.0, in);
				in.zet.clear();
				if (i > 600 && s.meters().zeiltip != ZeilTip::GEEN) met++;
			}
			meld(met < 150, "gewoon zeilen, " + std::to_string(static_cast<int>(hoek)) + " graden bij windkracht " + std::to_string(static_cast<int>(bft)) + " (tellen met een tip, knopen)", met / 60.0, s.meters().vaart_kn);
		}
	}
	// Victor wil bij gewoon varen niets in beeld dan de meters: de tips staan alleen aan als je ze kiest
	zet_voorkeur(MELDINGEN, 1.0);
	// in beeld: de tip met de toets, en wat er anders staat dan gewoon
	Meters m;
	MeterVraag v;
	m.zeiltip = ZeilTip::HELLING;
	m.zwaard = 0.0;
	m.rif = 1;
	const auto staat_er = [&](const std::string& t) {
		for (const MeterDing& d : meterbeeld(m, v)) if (d.tekst == t) return true;
		return false;
	};
	meld(staat_er("Je helt te veel. Grootschoot vieren: S") && staat_er("Zwaard omhoog, rif 1"), "in beeld", 1.0, 1.0);
	m.zeiltip = ZeilTip::IN_WIND_LINKS;
	const bool eerst = staat_er("Je ligt stil in de wind. Fok bak: F, en stuur naar links: A");
	m.fok_bak = true;
	meld(eerst && staat_er("Je ligt stil in de wind. Stuur naar links: A") && !staat_er("De fok staat aan de verkeerde kant. Fok over: F"), "in beeld als je in de wind ligt", eerst, 1.0);
	m.fok_bak = false;
	m.zeiltip = ZeilTip::KLEM;
	const bool strijk = staat_er("Je ligt klem. Strijk de zeilen om af te duwen: 7 en 8");
	m.wrikt = true;
	meld(strijk && staat_er("Je ligt klem. Houd S vast om af te duwen"), "in beeld als je klem ligt", strijk, 1.0);
	m.zeiltip = ZeilTip::WRIKT_TEGEN;
	meld(staat_er("Tegen de wind in wrik je langzaam. Zeilen hijsen en kruisen: 7 en 8"), "in beeld als je tegen de wind in wrikt", 1.0, 1.0);
	m.brug = "Mast plat. Wrik onder de brug door";
	meld(staat_er("Tegen deze wind in wrik je niet onder de brug door. Minder wind: " + toets_naam(WIND_MINDER)), "in beeld als dat bij een lage brug is", 1.0, 1.0);
	m.brug.clear();
	m.zeiltip = ZeilTip::HELLING;
	v.les = true;
	meld(!staat_er("Je helt te veel. Grootschoot vieren: S"), "in een les zegt de les het", 0.0, 0.0);
	{      // standaard uit: alleen de meters, wat er ook aan de hand is; wel dat je volgelopen bent, en een les houdt zijn tekst
		zet_voorkeur(MELDINGEN, voorkeur(MELDINGEN).vast);
		MeterVraag w;
		w.bericht = "Windkracht 3";
		Meters vol;
		vol.zeiltip = ZeilTip::HELLING;
		vol.zwaard = 0.0;
		vol.fok_bak = true;
		vol.water_kg = 40.0;
		vol.vast = 1;
		vol.voorrang = "Jij moet wijken";
		vol.sluis = "Sluis openen";
		vol.brug = "Mast plat";
		vol.ponton = "ponton 1";
		vol.kan_uit = true;
		Meters leeg;
		leeg.zwaard = 1.0;
		const auto teksten = [&](const Meters& q) {
			std::string uit;
			for (const MeterDing& d : meterbeeld(q, w)) uit += d.tekst + "|";
			return uit;
		};
		meld(teksten(vol) == teksten(leeg), "standaard niets dan de meters", 0.0, 0.0);
		vol.vol = true;
		meld(teksten(vol).find("Volgelopen! Druk op ") != std::string::npos && teksten(vol).find("Windkracht 3") == std::string::npos, "wel dat je volgelopen bent", 0.0, 0.0);
		vol.vol = false;
		w.les = true;
		meld(teksten(vol).find("Je ligt vast") != std::string::npos, "een les houdt zijn tekst", 0.0, 0.0);
		w.les = false;
		Meters rib;
		rib.motorboot = "RIB";
		rib.motor_soort = "rib";
		const std::string kaal = teksten(rib);
		rib.kan_uit = rib.kan_haken = rib.gas_hoe = true;
		rib.motor_klem = 1;
		meld(teksten(rib) == kaal && kaal.find("km per uur") != std::string::npos, "ook in een motorboot", 0.0, 0.0);
		Meters wal;
		wal.te_voet = wal.kan_in = true;
		meld(teksten(wal).empty(), "en aan wal", 0.0, 0.0);
		wal.knoppen = {{"Trekken", GEBRUIKEN, "RB"}};
		meld(teksten(wal).find("Trekken") != std::string::npos, "bij de helling wel wat de toetsen doen", 0.0, 0.0);
	}
	s.zet_windkracht(wind);
	return mis;
}
