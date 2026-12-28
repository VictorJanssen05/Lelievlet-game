// De Avontuur door het Kralingseverlaat: van de plas naar de Boezem en terug, zonder wind en met harde wind opzij, zonder te botsen.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <vector>

#include "../route/sluizen.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;
using zeil::Vector2;

namespace {
constexpr int NR = 3;
constexpr double LANG = 23.47, BREED = 3.89, KRUIP = 0.7, VAART = 1.1;      // m, en m/s in en voor de sluis
struct Reis { bool klaar = false; double klap = 0.0, klap_uit = 0.0, tijd = 0.0; int geschut = 0; std::string zei; };

/// Een rustige schipper: van punt naar punt (langs en dwars in de assen van de sluis), en midden in de kolk stil tot het groen is.
Reis vaar(VletSpel& s, const route::Sluis& sl, bool heen, bool eruit = false) {      // eruit: hij ligt al in de kolk en de deuren zijn open
	const double midden = 12.5, op = heen ? -1.0 : 1.0;      // vrij van de deuren aan de plas, die naar binnen draaien
	std::vector<Vector2> pad{{112.0, 17.5}, {95.0, 13.0}, {84.0, 9.2}, {74.0, 5.6}, {66.0, 3.0}, {59.0, 1.3}, {52.0, 0.3}, {45.0, 0.0}, {30.0, 0.0}, {midden, 0.0}, {0.0, 0.0}, {-16.0, 0.0}, {-28.0, -0.6}, {-40.0, -2.4}, {-54.0, -5.6}, {-70.0, -10.0}};
	if (!heen) {
		for (Vector2& q : pad) if (q.x > 46.0 && q.x < 80.0) q.y += 1.1 * std::sin((q.x - 46.0) / 34.0 * 3.14159265);      // zodra de kont vrij is opzij: recht vooruit ligt een steiger
		pad = std::vector<Vector2>(pad.rbegin(), pad.rend());
	}
	if (eruit) pad.erase(pad.begin(), std::find_if(pad.begin(), pad.end(), [&](const Vector2& q) { return std::fabs(q.x - midden) < 0.1; }));
	const auto plek = [&](const Vector2& p) { return sl.a + sl.r * p.x + sl.q * p.y; };
	const auto graden = [](const Vector2& r) { return std::atan2(zeil::getal(r.x), -zeil::getal(r.y)) * 180.0 / 3.14159265; };
	s.leg_motorboot(NR, plek(pad[0]).x, plek(pad[0]).y, graden(plek(pad[1]) - plek(pad[0])));
	for (int i = 0; i < 3; i++) s.verder(1.0 / 60.0, Invoer());      // dan pas staat hij daar ook in beeld
	Reis uit;
	size_t k = 1;
	double rust = 0.0, weggeduwd = 0.0, vorig_koers = graden(plek(pad[1]) - plek(pad[0]));
	Vector2 vorig = plek(pad[0]);
	for (int i = 0; i < 60 * 900; i++) {
		const Houding& h = s.motorboten()[NR].boot;
		const Vector2 p(h.plek.x, h.plek.z), voor(h.x.x, h.x.z);
		const double langs = (p - sl.a).dot(sl.r), v = (p - vorig).dot(voor) * 60.0, koers = graden(voor);
		const double draai = std::remainder(koers - vorig_koers, 360.0) * 60.0;
		vorig = p;
		vorig_koers = koers;
		if ((langs - pad.back().x) * op > -1.0) {
			uit.klaar = true;
			uit.tijd = i / 60.0;
			break;
		}
		while (k + 1 < pad.size() && (langs - pad[k].x) * op > -11.0) k++;
		const Vector2 a = pad[k - 1], b = pad[k];
		const double over = std::fmin(1.0, std::fmax(0.0, (langs + op * 11.0 - a.x) / (b.x - a.x)));
		// naast de lijn geduwd door de wind: daar steeds meer tegenin
		const double nu = a.y + (b.y - a.y) * std::fmin(1.0, std::fmax(0.0, (langs - a.x) / (b.x - a.x))), naast = (p - sl.a).dot(sl.q) - nu;
		weggeduwd = std::fmin(1.5, std::fmax(-1.5, weggeduwd + naast * (std::fabs(naast) < 1.0 ? 0.06 : 0.0) / 60.0));
		const double fout = std::remainder(graden(plek(a + (b - a) * over - Vector2(0.0, weggeduwd)) - p) - koers, 360.0);
		const bool groen = s.sluisdeuren()[heen ? 0 : 1].groen;
		const double tot = (midden - langs) * op;      // m tot het midden van de kolk
		const double hard = (groen || tot < -3.0) && std::fabs(tot) < 70.0 ? KRUIP : groen || tot < -3.0 ? VAART : std::fmin(tot > 70.0 ? VAART : KRUIP, std::fmax(-0.3, tot * 0.06));
		Invoer in;
		in.roer = std::fmin(1.0, std::fmax(-1.0, (std::fmin(35.0, std::fmax(-35.0, 3.0 * fout - 9.0 * draai)) - s.meters().motor_roer) * 0.15));
		const double wil = std::fmin(0.8, std::fmax(-0.8, (hard - v) * 1.6 + hard * 0.12));
		in.gas = std::fmin(1.0, std::fmax(-1.0, (wil - s.meters().gas) * 8.0));
		if (std::fabs(wil) < 0.06) in.motortrim = -1.0;
		rust = std::fabs(v) < 0.1 && std::fabs(tot) < 1.0 ? rust + 1.0 / 60.0 : 0.0;
		if (!groen && rust > 2.0) {
			in.sluis = true;
			rust = -60.0;
			uit.geschut++;
		}
		s.verder(1.0 / 60.0, in);
		if (in.sluis) uit.zei = s.meters().bericht;
		if (s.meters().klap_ms > uit.klap && std::getenv("ZEG")) std::printf("klap %.2f langs %.1f dwars %.2f\n", s.meters().klap_ms, langs, (p - sl.a).dot(sl.q));
		uit.klap = std::fmax(uit.klap, s.meters().klap_ms);
		if ((eruit || uit.geschut > 0) && (langs < -LANG * 0.5 || langs > sl.lang + LANG * 0.5)) uit.klap_uit = std::fmax(uit.klap_uit, s.meters().klap_ms);
		if (std::getenv("ZEG") && i % 600 == 0) std::printf("t %.0f langs %.1f dwars %.2f v %.2f roer %.0f hendel %.2f fout %.1f groen %d %s\n", i / 60.0, langs, (p - sl.a).dot(sl.q), v, s.meters().motor_roer, s.meters().gas, fout, groen, s.meters().sluis.c_str());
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
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(spel, "route.json"))["sluizen"]);
	const route::Sluis& sl = kaart.lijst[0];
	const double vrij = sl.lang - sl.half / std::cos(0.32);      // de deuren aan de plas draaien naar binnen
	meld(std::fabs(vrij - 25.0) < 0.05 && std::fabs(sl.half * 2.0 - 4.0) < 0.01, "de kolk is op ware grootte (m lang, m breed)", vrij, sl.half * 2.0);
	meld(vrij > LANG + 1.0 && sl.half * 2.0 > BREED + 0.1 && sl.half * 2.0 < BREED + 0.2, "het schip past er precies in (m over in de lengte, m aan elke kant)", vrij - LANG, sl.half - BREED * 0.5);
	for (const bool heen : {true, false}) {      // de hele weg, en de sluis staat daarna open aan de kant waar hij eruit ging
		const std::string kant = heen ? "naar de Boezem" : "naar de plas";
		s.zet_windkracht(2.0);
		const Reis r = vaar(s, sl, heen);
		meld(r.klaar && r.geschut >= 1, kant + ", heel door de sluis (s, keer geschut) " + r.zei, r.tijd, r.geschut);
		meld(r.klap < 0.7, kant + ": hooguit zacht tegen de kant (m per s)", r.klap, 0.0);
		for (const double wind : {2.0, 4.0, 5.0}) {
			s.zet_windkracht(wind);
			const Reis q = vaar(s, sl, heen, true);
			const std::string wat = kant + " eruit, wind " + std::to_string(static_cast<int>(wind));
			meld(q.klaar && q.tijd > 20.0, wat + " (s)", q.tijd, 0.0);
			// op de plas ligt recht voor de sluis de kop van een steiger, daar mag hij zacht langs
			meld(q.klap_uit < (heen ? 0.05 : 0.8), wat + (heen ? ": raakt buiten de sluis niets (m per s)" : ": hooguit zacht langs de steiger op de plas (m per s)"), q.klap_uit, 0.0);
		}
	}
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
