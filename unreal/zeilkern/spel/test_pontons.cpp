// De oefenpontons: liggen ze goed bij elke wind, bots je ertegen, kun je erop staan, en vaart de robot elke oefening uit in het echte
// spel (tests/test_pontons.gd in Godot)?   test_spel <spel> <map> pontons [oefening]
#include <cmath>
#include <cstdio>
#include <string>

#include "../lessen/pontons.h"
#include "gebied.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;
using lessen::Pontons;

namespace {

int mis = 0;
void meld(bool goed, const std::string& wat, double a = 0.0, double b = 0.0) {
	if (!goed) mis++;
	std::printf("%s Pontons, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
}

void tik(VletSpel& s, const Invoer& in = {}, int keer = 1) { for (int i = 0; i < keer; i++) s.verder(1.0 / 60.0, in); }

/// Zet de boot in het veld van ponton nr (x naar rechts, y de wind in) met deze koers van de wind.
void zet(VletSpel& s, int nr, double x, double y, double rel) {
	const double wind = zeil::deg_to_rad(s.meters().wind_uit);
	const zeil::Vector2 p = lessen::Oefenveld(Pontons::LIJST[nr].plek(), wind, 100.0).naar_wereld(zeil::Vector2(x, y));
	s.zet_start(p.x, p.y, s.meters().wind_uit + rel);
}

/// De robot vaart de oefening; geeft de seconden, of -1 als het niet lukt.
double vaar(VletSpel& s, int nr, const std::string& id, int draai) {
	zet(s, nr, 30.0, -55.0, -70.0);      // daar kwam je toevallig aanvaren
	Invoer wind;
	wind.wind_draai = 1;
	tik(s, wind, draai);
	if (draai > 0) {      // zet_start zet de wind terug, dus nu varen we vanaf waar we liggen
		const zeil::Vector2 p = Pontons::LIJST[nr].plek();
		if (std::hypot(s.boot().plek.x - p.x, s.boot().plek.z - p.y) > 75.0) return -1.0;
	}
	s.zet_voortgang("");
	if (!s.begin_oefening(nr, id, true)) return -1.0;
	for (int i = 0; i < 60 * 480; i++) {
		tik(s);
		s.scherm(1920, 1.0 / 60.0, {}, false, 1, 0);
		if (!s.oefent()) return -1.0;
		if (s.voortgang().find("ponton-" + id) != std::string::npos) return i / 60.0;
	}
	return -1.0;
}

}  // namespace

int test_pontons(const std::string& spel, const std::string& alleen) {
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }, 1);
	if (!fout.empty()) {
		std::printf("[FOUT] Pontons: %s niet gelezen\n", fout.c_str());
		return 1;
	}
	bool goed = false;
	const zeil::Variant lijst = zeil::Variant::lees_json(lees_los(spel, "ponton.json"), &goed)["oefeningen"];
	if (alleen == "plek") {
		meld(s.pontons().size() == 3, "ze liggen er", static_cast<double>(s.pontons().size()));
		for (int draai = 0; draai < 3; draai++) {
			const double wind = zeil::deg_to_rad(s.meters().wind_uit);
			for (int nr = 0; nr < Pontons::AANTAL; nr++) {
				const lessen::Ponton& p = Pontons::LIJST[nr];
				const zeil::Vector2 l = Pontons::langs(wind), op(std::sin(wind), -std::cos(wind));
				bool dek = true;
				for (const double x : {-0.49, 0.0, 0.49}) {
					const zeil::Vector2 in = p.plek() + l * (x * p.lang) + op * (p.breed * 0.5 - 0.05), uit = in + op * 0.1;
					dek = dek && std::fabs(s.grondhoogte(in.x, in.y) - p.dek) < 1e-6 && s.grondhoogte(uit.x, uit.y) < 0.0;
				}
				const Houding& h = s.pontons()[static_cast<size_t>(nr)];
				meld(dek && std::hypot(h.x.x - l.x, h.x.z - l.y) < 1e-3, std::string(p.naam) + " ligt dwars op de wind, met een dek", s.meters().wind_uit, h.plek.y);
			}
			Invoer in;
			in.wind_draai = 1;
			tik(s, in);
		}
		// botsen: met de wind mee recht ertegenaan
		zet(s, 0, 0.0, 9.0, 180.0);      // zet de wind terug, daarna klopt de plek pas
		zet(s, 0, 0.0, 9.0, 180.0);
		double klap = 0.0;
		for (int i = 0; i < 60 * 12; i++) {
			tik(s);
			klap = std::fmax(klap, s.meters().klap_ms);
		}
		const double wind = zeil::deg_to_rad(s.meters().wind_uit);
		const double boven = lessen::Oefenveld(Pontons::LIJST[0].plek(), wind, 100.0).van_wereld(zeil::Vector2(s.boot().plek.x, s.boot().plek.z)).y;
		meld(klap > 0.1 && boven > Pontons::LIJST[0].breed * 0.5, "je botst ertegen en vaart er niet doorheen (m/s, m)", klap, boven);
		// een oefening kiezen op het scherm
		zet(s, 1, 40.0, -30.0, -90.0);
		tik(s);
		meld(s.meters().ponton == "het bandenponton", "in de buurt kun je kiezen");
		Invoer kies;
		kies.oefenen = true;
		tik(s, kies);
		meld(s.scherm_open(), "de spatie opent het scherm");
		SchermInvoer ok;
		ok.ok = true;
		s.scherm(1920, 0.02, ok, false, 1, 0);
		tik(s);
		meld(!s.scherm_open() && s.oefent() && s.meters().oefent && !s.in_les(), "en Enter begint de eerste oefening");
		int versie = 0;
		meld(s.voorwerpen(versie).size() == 1, "er ligt een startboei");
		Invoer r;
		r.opnieuw = true;
		const Punt was = s.boot().plek;
		tik(s, r);
		meld(s.oefent() && std::hypot(s.boot().plek.x - was.x, s.boot().plek.z - was.z) < 1.0, "opnieuw: de boot blijft waar hij is");
		s.zet_start(STARTPLEKKEN[PLEK_HARDERHAVEN].x, STARTPLEKKEN[PLEK_HARDERHAVEN].z, 73.0);
		tik(s);
		meld(!s.oefent() && s.voorwerpen(versie).empty(), "een nieuwe start stopt de oefening");
	}
	s.zet_windkracht(3.3);
	int k = 0;
	for (const zeil::Variant& o : lijst) {
		const std::string id = zeil::tekst(o["id"]);
		if (alleen == id) {
			for (const int draai : {0, 3}) {
				if (draai > 0 && id == "lagerwal") continue;      // zonder zeil kan de robot niet bijsturen als hij ernaast drijft
				const double t = vaar(s, k % 3, id, draai);
				const std::string v = s.voortgang();
				const size_t i = v.find("ponton-" + id + "=");
				meld(t > 0.0, id + " bij " + Pontons::LIJST[k % 3].naam + (draai ? ", andere wind" : "") + " (s, sterren)", t, i == std::string::npos ? 0.0 : v[i + 8 + id.size()] - '0');
			}
		}
		k++;
	}
	return mis;
}
