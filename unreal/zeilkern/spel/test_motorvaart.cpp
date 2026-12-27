// De motorboten in het spel: vanuit het water instappen, het haventje uit varen, planeren, een bocht, en weer aan wal.
#include <array>
#include <cmath>
#include <cstdio>

#include "../boten/motorboten.h"
#include "vlet_spel.h"

using namespace vletspel;

/// Vol gas dwars tegen een afgemeerde boot: hoe diep zit de punt van de RIB erin (m)?
static double rib_tegen_een_boot() {
	const boten::Insteek water;
	boten::RibBoot rib(water);
	zeil::EnvState env;
	const zeil::Variant boot = zeil::Variant::lijst({zeil::Variant::boek({{"a", zeil::Vector2(-1.85, 0.0)}, {"b", zeil::Vector2(1.85, 0.0)}, {"r", 0.9}})});
	rib.leg(0.0, 25.0, 0.0);      // boeg naar het noorden
	env.wind_speed = 1.0;
	rib.vast = false;
	boten::MotorInvoer in;
	in.gas = 1.0;
	double diepst = 0.0;
	for (int i = 0; i < 60 * 12; i++) {
		in.stuur = -3.0 * (rib.koers() + rib.plek().x * 0.1);      // recht vooruit
		rib.stap(in, true, 0.0, env, nullptr, boot);
		const zeil::Vector3 punt = rib.plek() + rib.houding().kolom(0) * 1.69;
		if (std::fabs(punt.x) < 1.8) diepst = std::fmax(diepst, 0.9 - punt.z);
		if (rib.botsingen() > 0) in.gas = 0.0;
	}
	return rib.botsingen() > 0 ? diepst : 99.0;
}

int test_motorvaart(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	const auto tik = [&](const Invoer& in) { s.verder(1.0 / 60.0, in); };
	Invoer niets, vast, strijk, wissel;
	vast.vastmaken = true;
	strijk.hijs_groot = strijk.hijs_fok = true;
	wissel.in_uit = true;
	const auto naar = [&](double x, double z, double t) {
		double ver = 9.0;
		for (int i = 0; i < static_cast<int>(t * 60.0) && ver > 0.4; i++) {
			const Punt p = s.loper();
			ver = std::hypot(x - p.x, z - p.z);
			Invoer in;
			in.lopen.vooruit = 1.0;
			in.lopen.rennen = true;
			in.lopen.kijk = std::atan2(z - p.z, -(x - p.x));
			tik(in);
		}
		return ver;
	};
	s.zet_start(-541.3, -73.7, 138.4);
	tik(strijk);
	for (int i = 0; i < 1200 && (s.meters().vaart_kn > 0.9 || s.meters().kan_vast == 0); i++) tik(niets);
	tik(vast);
	for (int i = 0; i < 120; i++) tik(niets);
	tik(wissel);
	const Punt lig = s.motorboten()[0].boot.plek;
	double ver = 0.0;
	for (const auto& p : {std::array<double, 2>{-526.0, -62.0}, {-527.0, -34.0}, {-572.4, -48.5}, {-577.2, -50.2}}) ver = std::fmax(ver, naar(p[0], p[1], 90.0));
	meld(ver < 0.5 && s.meters().kan_motorboot == "RIB", "RIB ernaartoe zwemmen (m ernaast)", ver, 0.0);
	tik(wissel);
	meld(s.aan_stuur() == 0 && !s.te_voet() && s.motorboten()[0].bemand && std::fabs(lig.y) < 0.4, "RIB instappen (hoogte)", s.motorboten()[0].boot.plek.y, lig.y);

	Invoer gas;
	gas.gas = 0.5;
	for (int i = 0; i < 150; i++) tik(gas);
	const Punt uit = s.motorboten()[0].boot.plek;
	meld(std::hypot(uit.x - lig.x, uit.z - lig.z) > 6.0, "RIB het haventje uit (m gevaren, km per uur)", std::hypot(uit.x - lig.x, uit.z - lig.z), s.meters().vaart_ms * 3.6);
	double snel = 0.0, klap = 0.0, sprong = 0.0;
	bool plan = false;
	Punt was = uit;
	for (int i = 0; i < 60 * 14; i++) {      // vol gas naar open water, en een bocht
		Invoer in;
		in.gas = 1.0;
		in.roer = i > 420 && i < 600 ? 1.0 : 0.0;
		tik(in);
		const Punt p = s.vaartuig().plek;
		snel = std::fmax(snel, s.meters().vaart_ms * 3.6);
		klap = std::fmax(klap, s.meters().klap_ms);
		plan = plan || s.meters().planeert;
		sprong = std::fmax(sprong, std::hypot(p.x - was.x, p.z - was.z));
		was = p;
	}
	meld(plan && snel > 35.0 && snel < 70.0, "RIB planeren (hoogste km per uur, klap)", snel, klap);
	meld(sprong < 0.4 && s.meters().toeren > 3000.0, "RIB vloeiend (m per beeld, toeren)", sprong, s.meters().toeren);
	tik(wissel);
	meld(s.aan_stuur() == 0, "RIB op volle vaart kun je niet uitstappen", 0.0, 0.0);
	Hekgolf& h = s.hekgolf();
	h.begin();
	for (int i = 0; i < Hekgolf::BLOKKEN; i++) h.blok(i);
	h.klaar();
	double golf = 0.0;
	for (size_t i = 0; i < h.veld().size(); i += 4) golf = std::fmax(golf, std::fabs(h.veld()[i]));
	meld(golf > 0.03 && golf < 1.0, "RIB de hekgolf (m)", golf, 0.0);
	Invoer terug = niets;
	terug.opnieuw = true;
	tik(terug);
	for (int i = 0; i < 60; i++) tik(niets);
	const Punt weer = s.motorboten()[0].boot.plek;
	meld(s.aan_stuur() == 0 && std::hypot(weer.x - lig.x, weer.z - lig.z) < 0.6, "RIB opnieuw: terug in het haventje (m ernaast)", std::hypot(weer.x - lig.x, weer.z - lig.z), 0.0);
	const bool kon = s.meters().kan_uit;
	tik(wissel);
	meld(kon && s.te_voet() && !s.meters().zwemt, "RIB uitstappen op de kade (hoogte)", s.loper().y, 0.0);
	// de Baldur ligt aan de kade, de Thor met zijn kont aan de steiger
	const auto rondje = [&](int nr, const std::vector<std::array<double, 2>>& weg, double min_kmh, double max_kmh) {
		const std::string naam = s.motorboten()[nr].naam;
		const Punt box = s.motorboten()[nr].boot.plek;
		double er = 0.0;
		for (const auto& p : weg) er = naar(p[0], p[1], 60.0);
		meld(s.meters().kan_motorboot == naam, (naam + " bij de boot (m ernaast)").c_str(), er, 0.0);
		tik(wissel);
		meld(s.aan_stuur() == nr, (naam + " instappen").c_str(), s.motorboten()[nr].boot.plek.y, 0.0);
		for (int i = 0; i < 120; i++) tik(niets);
		const Punt stil = s.vaartuig().plek;
		meld(std::hypot(stil.x - box.x, stil.z - box.z) < 0.05 && s.meters().motor_vast, (naam + " ligt vast tot je gas geeft (m)").c_str(), std::hypot(stil.x - box.x, stil.z - box.z), 0.0);
		double top = 0.0, stoot = 0.0;
		for (int i = 0; i < 60 * 30; i++) {
			Invoer in;
			in.gas = 1.0;
			in.roer = i > 300 && i < 420 ? 0.5 : 0.0;
			tik(in);
			top = std::fmax(top, s.meters().vaart_ms * 3.6);
			stoot = std::fmax(stoot, s.meters().klap_ms);
		}
		meld(top > min_kmh && top < max_kmh, (naam + " vol gas (hoogste km per uur, klap)").c_str(), top, stoot);
		tik(terug);
		const Punt thuis = s.vaartuig().plek;
		meld(std::hypot(thuis.x - box.x, thuis.z - box.z) < 0.1, (naam + " terug op zijn plek (m)").c_str(), std::hypot(thuis.x - box.x, thuis.z - box.z), 0.0);
		tik(wissel);
		meld(s.te_voet() && s.meters().op_dek == (naam == "Thor"), (naam + " uitstappen (hoogte)").c_str(), s.loper().y, 0.0);
	};
	rondje(1, {{-575.0, -44.0}}, 30.0, 50.0);
	rondje(2, {{-572.5, -57.9}, {-558.26, -51.44}}, 9.0, 16.0);      // over de steiger, langs de Avontuur
	s.zet_start(-283.0, -351.0, 73.0);
	Invoer roep;
	roep.roep_motorboot = true;
	tik(roep);
	const Punt a = s.boot().plek, c = s.motorboten()[0].boot.plek;
	const bool erin = s.aan_stuur() == 0;
	tik(roep);
	meld(erin && s.aan_stuur() < 0 && std::hypot(a.x - c.x, a.z - c.z) < 9.0, "RIB oproepen op de plas, en terug in de vlet (m ernaast)", std::hypot(a.x - c.x, a.z - c.z), 0.0);
	// op volle vaart recht op een smalle steiger af: hij stuit, en zakt er niet diep in
	s.zet_start(-419.0, -199.0, 292.6);
	tik(roep);
	double voor = 99.0, top = 0.0;
	for (int i = 0; i < 60 * 8; i++) {
		Invoer in;
		in.gas = 1.0;
		tik(in);
		const Punt p = s.vaartuig().plek;
		voor = std::fmin(voor, 0.923 * (p.x + 444.46) + 0.385 * (p.z + 254.06));
		top = std::fmax(top, s.meters().vaart_ms * 3.6);
	}
	tik(roep);
	meld(voor > 0.9 && voor < 3.0 && top > 40.0, "RIB stuit op een smalle steiger (m ervoor, km per uur)", voor, top);
	s.zet_start(-283.0, -351.0, 73.0);
	meld(!s.te_voet() && s.aan_stuur() < 0, "RIB opnieuw beginnen is aan boord van de vlet", 0.0, 0.0);
	const double diep = rib_tegen_een_boot();
	meld(diep < 0.15, "RIB vol gas tegen een boot: hij schuift er niet in (m)", diep, 0.0);
	return mis;
}
