// De zeiltips: ze komen als er iets aan de hand is, en blijven weg als je gewoon goed zeilt.
#include <cmath>
#include <cstdio>

#include "meterbeeld.h"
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
	m.zeiltip = ZeilTip::KLEM;
	const bool strijk = staat_er("Je ligt klem. Strijk de zeilen om af te duwen: 7 en 8");
	m.wrikt = true;
	meld(strijk && staat_er("Je ligt klem. Houd S vast om af te duwen"), "in beeld als je klem ligt", strijk, 1.0);
	m.zeiltip = ZeilTip::HELLING;
	v.les = true;
	meld(!staat_er("Je helt te veel. Grootschoot vieren: S"), "in een les zegt de les het", 0.0, 0.0);
	s.zet_windkracht(wind);
	return mis;
}
