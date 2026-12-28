// De vlet die met je mee de sluis in gaat: hij wacht, vaart erin, gaat mee omhoog of omlaag en vaart weer weg, zonder iets te raken.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <functional>
#include <string>

#include "../route/sluizen.h"
#include "lees_los.h"
#include "uiterlijk.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
constexpr double DT = 1.0 / 60.0;
/// Waar hij is in de assen van de sluis: m langs en m dwars.
zeil::Vector2 in_sluis(const route::Sluis& l, const Punt& p) {
	const zeil::Vector2 d = zeil::Vector2(p.x, p.z) - l.a;
	return zeil::Vector2(d.dot(l.r), d.dot(l.q));
}
}

int test_sluisgast(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s sluisgast, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(spel, "route.json"))["sluizen"]);
	// jij ligt achter hem te wachten: de sluis, de kant, en je plek langs en dwars (m)
	struct { int nr, kant; double l, d; } proef[] = {{0, 0, -26.0, -12.0}, {0, 1, 78.0, 9.0}, {1, 0, -26.0, 9.0}, {1, 1, 113.0, -5.0}};
	for (const auto& w : proef) {
		VletSpel s;      // telkens een nieuwe middag: de sluizen staan weer zoals ze begonnen
		s.laad([&](const char* n) { return lees_los(spel, n); });
		s.zet_windkracht(2.0);
		const route::Sluis& sl = kaart.lijst[static_cast<size_t>(w.nr)];
		const std::string naam = sl.naam + (w.kant == 0 ? " vanaf deur a" : " vanaf deur b");
		const zeil::Vector2 p = sl.a + sl.r * w.l + sl.q * w.d, r = sl.r * (w.kant == 0 ? 1.0 : -1.0);
		const double koers = std::atan2(r.x, -zeil::getal(r.y)) * 180.0 / 3.14159265;
		s.zet_start(p.x, p.y, koers);
		const OeverPlaat oever = s.oeverplaat();
		const auto wal = [&](const zeil::Vector2& q) {      // m tot de oever, op het water boven 0
			const double u = (q.x - oever.x0) / oever.cel - 0.5, v = (q.y - oever.z0) / oever.cel - 0.5;
			const int i = static_cast<int>(u), j = static_cast<int>(v);
			if (i < 0 || j < 0 || i + 1 >= oever.breed || j + 1 >= oever.hoog) return 99.0;
			const auto punt = [&](int a, int b) { return 32.0 - oever.punten[static_cast<size_t>(b * oever.breed + a)] / 255.0 * 64.0; };
			return std::lerp(std::lerp(punt(i, j), punt(i + 1, j), u - i), std::lerp(punt(i, j + 1), punt(i + 1, j + 1), u - i), v - j);
		};
		s.laat_rondvaren(true);
		Invoer strijk, knop;
		strijk.hijs_groot = strijk.hijs_fok = true;
		knop.sluis = true;
		s.verder(DT, strijk);
		const size_t n = s.anderen().size();
		meld(n == 4, naam + ", hij ligt er als je aankomt", static_cast<double>(n), 0.0);
		if (n != 4) continue;
		const auto gast = [&]() -> const AndereBoot& { return s.anderen().back(); };
		double kant = 1e9, sprong = 0.0, hoogte = 0.0, muur = 1e9, deur = 1e9;
		Punt was = gast().boot.plek;
		const auto kijk = [&](const Invoer& in) {
			s.verder(DT, in);
			if (s.anderen().size() != 4) return;
			const Houding& h = gast().boot;
			sprong = std::max(sprong, std::hypot(h.plek.x - was.x, h.plek.z - was.z));
			was = h.plek;
			for (const double l : {-2.6, 0.0, 2.6}) {      // zijn hek, midden en boeg tot de wal en tot de deuren
				const zeil::Vector2 q(h.plek.x + h.x.x * l, h.plek.z + h.x.z * l), ld = in_sluis(sl, {static_cast<double>(q.x), 0.0, static_cast<double>(q.y)});
				if (ld.x > -1.0 && ld.x < sl.lang + 1.0) muur = std::min(muur, sl.half - std::fabs(zeil::getal(ld.y)));
				else if (ld.x < -12.0 || ld.x > sl.lang + 25.0) kant = std::min(kant, wal(q));
				for (const SluisKant& k : s.sluisdeuren()) {
					if (k.sluis != w.nr) continue;
					for (int i = 0; i < 2; i++) {
						const zeil::Vector2 a(k.scharnier[i].x, k.scharnier[i].z), c = a + zeil::Vector2(std::cos(k.draai[i]), -std::sin(k.draai[i])) * (sl.half * 1.05);
						const zeil::Vector2 d = c - a;
						const double t = std::clamp(zeil::getal((q - a).dot(d) / d.dot(d)), 0.0, 1.0);
						deur = std::min(deur, zeil::getal(q.distance_to(a + d * t)));
					}
				}
			}
			hoogte = h.plek.y;
		};
		const auto wacht = [&](double seconden, const std::function<bool()>& klaar) {
			for (double t = 0.0; t < seconden; t += DT) {
				Invoer in;
				in.opnieuw = std::fmod(t, 20.0) < DT;      // jij blijft waar je bent
				kijk(in);
				if (klaar()) return t;
			}
			return seconden;
		};
		const auto druk = [&] {      // even naar de sluis, op de knop, en terug
			const double terug = w.kant == 0 ? 0.0 : w.l - sl.lang > 30.0 ? w.l - sl.lang - 28.0 : 0.0;
			if (terug > 0.0) s.zet_start(p.x + r.x * terug, p.y + r.y * terug, koers);
			kijk(knop);
			if (terug > 0.0) s.zet_start(p.x, p.y, koers);
		};
		const double begin = in_sluis(sl, gast().boot.plek).x, hoog0 = gast().boot.plek.y;
		// staan de deuren aan zijn kant dicht, dan drukt er iemand op de knop
		if ((w.nr == 0 ? 1 : 0) != w.kant) {
			wacht(6.0, [] { return false; });
			meld(std::fabs(in_sluis(sl, gast().boot.plek).x - begin) < 0.05, naam + ", hij wacht tot de deuren open zijn (m)", in_sluis(sl, gast().boot.plek).x - begin, 0.0);
			druk();
		}
		const auto ligt = [&] { const double l = in_sluis(sl, gast().boot.plek).x; return l > 5.5 && l < sl.lang - 5.5 && gast().sleeplijn.size() == 4; };
		const double erin = wacht(150.0, ligt);
		const auto wil = [&] { return gast().uiterlijk ? gast().uiterlijk->stoot : 0; };
		const int in_kolk = wil();
		meld(erin < 140.0, naam + ", vaart erin en legt vast (s)", erin, in_sluis(sl, gast().boot.plek).x);
		wacht(2.0, [] { return false; });
		druk();
		const double eruit = wacht(260.0, [&] { const double l = in_sluis(sl, gast().boot.plek).x; return w.kant == 0 ? l > sl.lang + 60.0 : l < -60.0; });
		meld(eruit < 250.0, naam + ", vaart er aan de andere kant uit (s, m hoger)", eruit, hoogte - hoog0);
		meld(in_kolk == 1 && wil() == 2, naam + ", stootwillen buiten in de sluis en binnen erna", in_kolk, wil());
		meld(muur > 0.6 && kant > 0.7 && sprong < 0.05, naam + ", raakt de muur en de wal niet (m vanaf de kiel)", muur, kant);
		meld(deur > 0.55, naam + ", raakt de deuren niet (m)", deur, sprong);
	}
	// jij ligt voor de open deuren van de Bergsluis: hij blijft achter je, en de sluis werkt niet als hij tussen de deuren ligt
	VletSpel s;
	s.laad([&](const char* n) { return lees_los(spel, n); });
	s.zet_windkracht(1.0);
	const route::Sluis& sl = kaart.lijst[1];
	const auto leg = [&](double l, double d) {
		const zeil::Vector2 p = sl.a + sl.r * l + sl.q * d;
		s.zet_start(p.x, p.y, std::atan2(sl.r.x, -zeil::getal(sl.r.y)) * 180.0 / 3.14159265);
	};
	leg(-14.0, -1.2);
	s.laat_rondvaren(true);
	double dichtst = 1e9;
	Invoer in;
	for (int i = 0; i < 60 * 60; i++) {
		in.opnieuw = i % 300 == 0;
		in.hijs_groot = in.hijs_fok = i == 1;
		s.verder(DT, in);
		const Houding& h = s.anderen().back().boot;
		for (const double a : {-1.85, 0.0, 1.85})
			for (const double b : {-1.85, 0.0, 1.85}) dichtst = std::min(dichtst, std::hypot(h.plek.x + h.x.x * a - s.boot().plek.x - s.boot().x.x * b, h.plek.z + h.x.z * a - s.boot().plek.z - s.boot().x.z * b));
	}
	const double achter = in_sluis(sl, s.anderen().back().boot.plek).x;
	meld(dichtst > 1.9 && dichtst < 12.0 && achter < -9.0, "hij vaart niet tegen je aan (m tussen de kielen, m langs)", dichtst, achter);
	leg(12.0, 1.9);
	bool geweigerd = false;
	for (int i = 0; i < 60 * 60 && !geweigerd; i++) {
		in = Invoer();
		in.opnieuw = i % 300 == 0;
		s.verder(DT, in);
		if (std::fabs(in_sluis(sl, s.anderen().back().boot.plek).x) > 1.0) continue;
		in.sluis = true;
		s.verder(DT, in);
		geweigerd = s.meters().bericht.find("tussen de deuren") != std::string::npos;
	}
	meld(geweigerd, "met hem tussen de deuren werkt de sluis niet", geweigerd, 0.0);

	// jij ligt met de RIB midden in de korte kolk: achter je past hij er niet bij. Hij gaat weer naar buiten, en dan werkt de sluis
	const route::Sluis& kort = kaart.lijst[0];
	const auto leg_kort = [&](double l, double d) {
		const zeil::Vector2 p = kort.a + kort.r * l + kort.q * d;
		s.leg_motorboot(0, p.x, p.y, std::atan2(kort.r.x, -zeil::getal(kort.r.y)) * 180.0 / 3.14159265);
	};
	const auto vaar = [&](double seconden, bool druk) {
		for (int i = 0; i < seconden * 60; i++) {
			in = Invoer();
			in.sluis = druk && i == 0;
			s.verder(DT, in);
		}
	};
	s.zet_start(-541.3, -73.7, 138.4);
	vaar(1.0, false);
	leg_kort(-9.3, -3.3);
	vaar(5.0, false);
	vaar(47.0, true);      // de deuren naar jullie toe open
	leg_kort(12.4, -0.6);
	double in_deur = 0.0, eruit = -1.0;
	for (int i = 0; i < 180 && eruit < 0.0; i++) {
		vaar(1.0, false);
		const double l = in_sluis(kort, s.anderen().back().boot.plek).x;
		if (std::fabs(l) < 5.9) in_deur += 1.0;
		else if (in_deur > 0.0) eruit = i;
	}
	Invoer knop;
	knop.sluis = true;
	s.verder(DT, knop);
	meld(in_deur > 4.0 && eruit > 0.0 && s.meters().bericht.empty(), "geen plek achter jou: hij gaat weer naar buiten en de sluis werkt (s tussen de deuren, s tot eruit)", in_deur, eruit);
	vaar(40.0, false);
	const double wacht = in_sluis(kort, s.anderen().back().boot.plek).x;
	meld(std::fabs(wacht + 19.0) < 0.3, "daarna wacht hij weer aan de steiger (m langs)", wacht, 0.0);
	return mis;
}
