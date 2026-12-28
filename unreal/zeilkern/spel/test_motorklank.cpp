// Klinkt elke motorboot naar zijn eigen motor: starten, stationair, gas geven, van een afstand en onder een brug? Hoort bij test_spel ... klank
#include <cmath>
#include <cstdio>
#include <map>
#include <string>

#include "../route/bruggen.h"
#include "../route/sluizen.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_motorklank(VletSpel& s, const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s motor, %s: %.3f, %.3f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	std::map<std::string, int> keer;
	double aanloop = 1.0;
	const auto hoor = [&](double t, const Invoer& in, const Punt* oor = nullptr) {
		for (int i = 0; i < static_cast<int>(t * 60.0); i++) {
			s.verder(1.0 / 60.0, in);
			const Punt p = s.vaartuig().plek;
			const Klanken& k = s.klanken(oor ? *oor : Punt{p.x - 6.0, p.y + 3.0, p.z}, 0);
			aanloop = std::fmin(aanloop, k.aanloop());
			for (const EenKlank& e : k.los()) keer[e.naam]++;
		}
	};
	s.zet_windkracht(3.0);
	s.zet_start(-250.0, -300.0, 53.0);
	hoor(1.0, {});
	Invoer gas, eruit;
	gas.gas = 1.0;
	eruit.in_uit = true;
	const std::map<Klank, const char*> naam{{Klank::BUITENBOORD, "buitenboord"}, {Klank::DIESEL, "diesel"}, {Klank::SCHIP, "schip"}, {Klank::VIERTAKT, "buitenboord"}};
	std::map<std::string, bool> gehad;
	for (int nr = 0; nr < static_cast<int>(s.motorboten().size()); nr++) {
		const std::string sleutel = s.motorboten()[nr].sleutel;
		if (gehad[sleutel]) continue;
		gehad[sleutel] = true;
		const Klank klank = motorklank(sleutel);
		keer.clear();
		aanloop = 1.0;
		s.neem_motorboot(nr);
		hoor(6.0, {});
		const int start = keer[std::string("start_") + naam.at(klank)];
		meld(start == 1 && aanloop < 0.05 && s.klanken(s.vaartuig().plek, 0).aanloop() > 0.99, sleutel + " start een keer, en dan pas loopt hij", start, aanloop);
		const double stil = s.meters().toeren;
		const MotorMix rust = motormix(stil, 0.0, klank);
		double top = 0.0;
		for (int i = 0; i < 480; i++) {
			s.verder(1.0 / 60.0, gas);
			top = std::fmax(top, s.meters().toeren);
		}
		const MotorMix vol = motormix(top, 1.0, klank);
		std::printf("       %s: %.0f toeren laag %.2f hoog %.2f toon %.2f, vol gas %.0f toeren laag %.2f hoog %.2f toon %.2f\n", sleutel.c_str(), stil, rust.laag, rust.hoog, rust.toon_laag, top, vol.laag, vol.hoog, klank == Klank::DIESEL ? vol.toon_laag : vol.toon_hoog);
		meld(std::hypot(vol.laag, vol.hoog) > 1.2 * std::hypot(rust.laag, rust.hoog) && rust.toon_laag > 0.7 && rust.toon_laag < 1.5 && vol.toon_hoog < 1.6 && vol.toon_laag < 2.01, sleutel + " op toeren harder, en geen opname te ver opgerekt", std::hypot(rust.laag, rust.hoog), std::hypot(vol.laag, vol.hoog));
	}
	// een ander vaart langs: bij stationair de ene lus, op toeren de andere, en verder weg zachter
	Klanken k;
	const auto geen = [](VogelPlek, double, double) { return false; };
	const auto ander = [&](Klank soort, double toeren, double ver) {
		KlankStand st;
		st.motor[static_cast<int>(soort)] = {toeren, toeren > 2000.0 ? 1.0 : 0.0, ver, {ver, 0.5, 0.0}};
		k.vergeet();
		k.verder(st, geen, 1.0 / 60.0);
	};
	ander(Klank::BUITENBOORD, 5500.0, 20.0);
	const double hoog = k.lus(L_BUITENBOORD_HOOG).sterkte;
	meld(hoog > 0.2 && k.lus(L_BUITENBOORD).sterkte < 0.05, "een RIB op volle snelheid klinkt niet als een snelle stationair", hoog, k.lus(L_BUITENBOORD).sterkte);
	ander(Klank::BUITENBOORD, 5500.0, 150.0);
	meld(k.lus(L_BUITENBOORD_HOOG).sterkte < 0.3 * hoog && k.lus(L_BUITENBOORD_HOOG).sterkte > 0.005, "op 150 m veel zachter, nog net te horen", k.lus(L_BUITENBOORD_HOOG).sterkte);
	ander(Klank::VIERTAKT, 850.0, 10.0);
	meld(k.lus(L_VIERTAKT).sterkte > 0.1 && k.lus(L_BUITENBOORD).sterkte == 0.0, "Baldur, Whaly en Animal hebben hun eigen motor", k.lus(L_VIERTAKT).sterkte);
	// onder de breedste brug galmt het en rijden er auto's; ervandaan niet
	route::Bruggen kaart;
	const zeil::Variant route = zeil::Variant::lees_json(lees_los(spel, "route.json"));
	kaart.lees(route["bruggen"]);
	double breedst = 0.0;
	Punt onder;
	for (const zeil::Variant& v : route["bruggen"]) {
		double x = 0.0, z = 0.0, vlak = 0.0;
		const zeil::Variant& r = v["vlak"];
		const int n = static_cast<int>(r.size());
		for (int i = 0; i < n; i++) {
			const zeil::Variant &p = r[i], &q = r[(i + 1) % n];
			x += zeil::getal(p[0]) / n;
			z += zeil::getal(p[1]) / n;
			vlak += (zeil::getal(p[0]) * zeil::getal(q[1]) - zeil::getal(p[1]) * zeil::getal(q[0])) * 0.5;
		}
		if (std::fabs(vlak) <= breedst || !kaart.boven(zeil::Vector2(x, z))) continue;
		breedst = std::fabs(vlak);
		onder = {x, 1.5, z};
	}
	s.zet_start(-250.0, -300.0, 53.0);
	hoor(3.0, {}, &onder);
	const Klanken& hier = s.klanken(onder, 0);
	const double galm = hier.galm(), autos = hier.lus(L_BRUG).sterkte;
	const Punt weg{-250.0, 2.0, -300.0};
	hoor(6.0, {}, &weg);
	meld(galm > 0.8 && autos > 0.3, "onder de breedste brug galm en auto's", galm, autos);
	meld(s.klanken(weg, 0).galm() < 0.01 && s.klanken(weg, 0).lus(L_BRUG).sterkte < 0.01, "op de plas niet", s.klanken(weg, 0).galm());
	return mis;
}
