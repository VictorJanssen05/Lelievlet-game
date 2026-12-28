// De pijl bovenin bij een parkoers: wie hem volgt, komt door elk poortje en om elke boei, en wie ernaast vaart hoort dat.
#include <cmath>
#include <cstdio>

#include "../wedstrijd/baanloop.h"
#include "../wedstrijd/stuurautomaat.h"

using namespace wedstrijd;

/// Een stip die de pijl volgt en niet krapper draait dan een vlet. Geeft de gevaren meters, of -1 als hij er na 600 m nog niet is.
static double volg(const Poort& p, Vector2 plek, double koers, bool& fout) {
	constexpr double STAP = 0.25, DRAAI = 0.05;      // m, en rad per stap: een cirkel van 10 m doorsnee
	Baan baan;
	Poort start;
	start.soort = Poort::START;
	start.midden = plek;
	start.richting = Vector2(std::cos(koers), std::sin(koers));
	start.links = plek + Vector2(start.richting.y, -start.richting.x) * 9.0;
	start.rechts = plek - Vector2(start.richting.y, -start.richting.x) * 9.0;
	baan.poorten = {start, p};
	BaanLoop loop(baan, [&](const std::string& soort, const std::string&) { fout = fout || soort == "let_op" || soort == "hard"; });
	loop.volg(plek - start.richting, start.richting, 0.0);
	loop.volg(plek + start.richting * 0.01, start.richting, 0.1);
	for (int i = 1; i < 2400; i++) {
		const Vector2 heen = Stuurautomaat::wijs(p, plek);
		koers += clampf(wrapf(std::atan2(getal(heen.y), getal(heen.x)) - koers, -GD_PI, GD_PI), -DRAAI, DRAAI);
		const Vector2 boeg(std::cos(koers), std::sin(koers));
		plek = plek + boeg * STAP;
		loop.volg(plek, boeg, 0.1 + i * 0.1);
		if (loop.af()) return i * STAP;
	}
	return -1.0;
}

int test_wijzer() {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat, double a = 0.0) {
		if (!goed) mis++;
		std::printf("%s wijzer: %s (%.0f)\n", goed ? "[GOED]" : "[FOUT]", wat, a);
	};
	Poort p;
	p.midden = Vector2(0.0, 0.0);
	p.richting = Vector2(1.0, 0.0);
	p.links = Vector2(0.0, -9.0);
	p.rechts = Vector2(0.0, 9.0);
	int raak = 0, netjes = 0, van = 0;
	for (int hoek = 0; hoek < 360; hoek += 20) {
		for (const double naast : {-40.0, 0.0, 40.0}) {
			bool fout = false;
			const double r = deg_to_rad(hoek), ver = volg(p, Vector2(60.0 * std::cos(r), 60.0 * std::sin(r)), r + GD_PI + deg_to_rad(naast), fout);
			van++;
			raak += ver > 0.0;
			if (std::cos(r) < -0.3) netjes += !fout;
			else netjes++;      // van de verkeerde kant mag hij onderweg iets horen
		}
	}
	kijk(raak == van, "van alle kanten door het poortje", raak);
	kijk(netjes == van, "van voren zonder fouten", netjes);
	p.soort = Poort::BOEI;
	for (const bool links : {true, false}) {
		p.bakboord = links;
		raak = netjes = van = 0;
		for (int hoek = 0; hoek < 360; hoek += 20) {
			bool fout = false;
			const double r = deg_to_rad(hoek), ver = volg(p, Vector2(80.0 * std::cos(r), 80.0 * std::sin(r)), r + GD_PI, fout);
			van++;
			raak += ver > 0.0;
			netjes += !fout;
		}
		kijk(raak == van && netjes == van, links ? "om de boei, links van je" : "om de boei, rechts van je", raak);
	}
	p.soort = Poort::POORT;
	Baan baan;
	Poort start = p;
	start.soort = Poort::START;
	start.midden = Vector2(-50.0, 0.0);
	baan.poorten = {start, p};
	int ernaast = 0;
	BaanLoop loop(baan, [&](const std::string&, const std::string& zin) { ernaast += zin.rfind("Net ernaast", 0) == 0; });
	const Vector2 boeg(1.0, 0.0);
	double t = 0.0;
	for (const Vector2& w : {Vector2(-51.0, 0.0), Vector2(-49.0, 0.0), Vector2(-1.0, 15.0), Vector2(1.0, 15.0), Vector2(-1.0, 15.0), Vector2(1.0, 15.0)}) loop.volg(w, boeg, t += 1.0);
	kijk(ernaast == 1 && !loop.af(), "naast het poortje: hij zegt het een keer", ernaast);
	loop.volg(Vector2(-1.0, 0.0), boeg, t += 1.0);
	loop.volg(Vector2(1.0, 0.0), boeg, t += 1.0);
	kijk(loop.af(), "en daarna er toch nog doorheen");
	return mis;
}
