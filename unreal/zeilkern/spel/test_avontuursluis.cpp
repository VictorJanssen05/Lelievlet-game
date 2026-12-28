// De Avontuur door het Kralingseverlaat: van de plas naar de Boezem en terug, zonder wind en met harde wind opzij, zonder te botsen.
#include <cmath>
#include <cstdio>
#include <cstdlib>

#include "../route/sluizen.h"
#include "lees_los.h"
#include "sluisschipper.h"

using namespace vletspel;
using zeil::Vector2;

namespace {
constexpr int NR = SluisSchipper::NR;
constexpr double LANG = SluisSchipper::LANG, BREED = SluisSchipper::BREED;
struct Reis { bool klaar = false; double klap = 0.0, klap_uit = 0.0, tijd = 0.0; int geschut = 0; std::string zei; SluisSchipper::Fase ver = SluisSchipper::ERIN; };

Reis vaar(VletSpel& s, const std::string& route, bool heen, bool eruit = false, bool lijnen = false, double dt = 1.0 / 60.0) {
	SluisSchipper schipper(route, heen, eruit, lijnen);
	const route::Sluis& sl = schipper.sluis();
	schipper.begin(s);
	for (int i = 0; i < 3; i++) s.verder(1.0 / 60.0, Invoer());      // dan pas staat hij daar ook in beeld
	Reis uit;
	for (int i = 0; i < 900.0 / dt; i++) {
		const Invoer in = schipper.stap(s, dt);
		uit.tijd = i * dt;
		uit.geschut = schipper.geschut;
		uit.ver = schipper.fase;
		uit.klaar = schipper.fase == SluisSchipper::KLAAR;
		if (uit.klaar) break;
		s.verder(dt, in);
		if (in.sluis) uit.zei = s.meters().bericht;
		const double langs = schipper.langs;
		if (std::getenv("ZEG") && (s.meters().klap_ms > uit.klap || i % 600 == 0)) std::printf("t %.0f fase %d langs %.1f dwars %.2f klap %.2f roer %.0f hendel %.2f %s\n", uit.tijd, schipper.fase, langs, schipper.dwars, s.meters().klap_ms, s.meters().motor_roer, s.meters().gas, s.meters().sluis.c_str());
		uit.klap = std::fmax(uit.klap, s.meters().klap_ms);
		if ((eruit || uit.geschut > 0) && (langs < -LANG * 0.5 || langs > sl.lang + LANG * 0.5)) uit.klap_uit = std::fmax(uit.klap_uit, s.meters().klap_ms);
	}
	return uit;
}
}

int test_avontuursluis(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s Avontuur in de sluis, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); });
	if (!fout.empty()) {
		std::printf("[FOUT] Avontuur in de sluis, laden: %s\n", fout.c_str());
		return 1;
	}
	const std::string route = lees_los(spel, "route.json");
	const SluisSchipper maat(route, true);
	const route::Sluis& sl = maat.sluis();
	const double vrij = sl.lang - sl.half / std::cos(0.32);      // de deuren aan de plas draaien naar binnen
	meld(std::fabs(vrij - 25.0) < 0.05 && std::fabs(sl.half * 2.0 - 4.0) < 0.01, "de kolk is op ware grootte (m lang, m breed)", vrij, sl.half * 2.0);
	meld(vrij > LANG + 1.0 && sl.half * 2.0 > BREED + 0.1 && sl.half * 2.0 < BREED + 0.2, "het schip past er precies in (m over in de lengte, m aan elke kant)", vrij - LANG, sl.half - BREED * 0.5);
	for (const bool heen : {true, false}) {      // de hele weg, en de sluis staat daarna open aan de kant waar hij eruit ging
		const std::string kant = heen ? "naar de Boezem" : "naar de plas";
		s.zet_windkracht(2.0);
		const Reis r = vaar(s, route, heen);
		meld(r.klaar && r.geschut >= 1, kant + ", heel door de sluis (s, keer geschut) " + r.zei, r.tijd, r.geschut);
		meld(r.klap < 0.7, kant + ": hooguit zacht tegen de kant (m per s)", r.klap, 0.0);
		for (const double wind : {2.0, 4.0, 5.0}) {
			s.zet_windkracht(wind);
			const Reis q = vaar(s, route, heen, true);
			const std::string wat = kant + " eruit, wind " + std::to_string(static_cast<int>(wind));
			meld(q.klaar && q.tijd > 20.0, wat + " (s)", q.tijd, 0.0);
			// op de plas ligt recht voor de sluis de kop van een steiger, daar mag hij zacht langs
			meld(q.klap_uit < (heen ? 0.05 : 0.8), wat + (heen ? ": raakt buiten de sluis niets (m per s)" : ": hooguit zacht langs de steiger op de plas (m per s)"), q.klap_uit, 0.0);
		}
	}
	// zoals op de foto's: vastmaken, schutten, losmaken en eruit, ook als de pc 30 beelden per seconde haalt
	s.zet_windkracht(2.0);
	const Reis foto = vaar(s, route, true, false, true, 1.0 / 30.0);
	meld(foto.klaar && foto.geschut == 1 && foto.klap < 0.7, "met vastmaken onderweg (s, m per s tegen de kant)", foto.tijd, foto.klap);
	// midden in de kolk aan twee lijnen om de bolders: omhoog en weer omlaag, met harde wind
	s.zet_windkracht(5.0);
	const Vector2 stil = sl.a + sl.r * 12.5;
	s.leg_motorboot(NR, stil.x, stil.y, std::atan2(-zeil::getal(sl.r.x), zeil::getal(sl.r.y)) * 180.0 / 3.14159265);
	const auto wacht = [&](double tijd) { for (int i = 0; i < 60 * tijd; i++) s.verder(1.0 / 60.0, Invoer()); };
	wacht(0.1);
	Invoer vast, knop;
	vast.vastmaken = knop.sluis = true;
	meld(s.meters().kan_vast == 1, "de knop om vast te maken staat er: " + s.meters().sluis, s.meters().kan_vast, 0.0);
	s.verder(1.0 / 60.0, vast);
	int om = 0;
	for (const Houding& q : s.motorboten()[NR].touwen) om += q.zichtbaar && q.plek.y > 0.0 ? 1 : 0;
	meld(s.meters().landvast_vast[0] && s.meters().landvast_vast[3] && !s.meters().landvast_vast[1] && om > 20, "vast met koplijn en achterlandvast: " + s.meters().bericht + " (stukjes touw)", om, 0.0);
	for (int keer = 0; keer < 2; keer++) {
		const Punt van = s.motorboten()[NR].boot.plek;
		s.verder(1.0 / 60.0, knop);
		double weg = 0.0, klap = 0.0;
		for (int i = 0; i < 60 * 44; i++) {
			s.verder(1.0 / 60.0, Invoer());
			const Punt nu = s.motorboten()[NR].boot.plek;
			weg = std::fmax(weg, std::hypot(nu.x - van.x, nu.z - van.z));
			klap = std::fmax(klap, s.meters().klap_ms);
		}
		meld(std::fabs(std::fabs(s.motorboten()[NR].boot.plek.y - van.y) - 1.35) < 0.1 && weg < 0.6 && klap < 0.3, "geschut aan zijn lijnen (m verschoven, m per s tegen de muur)", weg, klap);
	}
	s.verder(1.0 / 60.0, vast);
	wacht(0.1);
	meld(!s.meters().landvast_vast[0] && !s.meters().landvast_vast[3], "weer los: " + s.meters().bericht, 0.0, 0.0);
	return mis;
}
