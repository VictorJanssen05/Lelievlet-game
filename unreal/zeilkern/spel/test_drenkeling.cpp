// Wie overboord ligt, terwijl de les wordt voorgedaan: een mens die drijft, naar de boot draait, zwaait, niet schokt en niet in de romp komt.
#include <cmath>
#include <cstdio>

#include "../bron/gd.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_drenkeling(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s drenkeling, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	Invoer in;
	const auto pop = [&]() -> const AndereLoper* {
		int versie = 0;
		for (const Voorwerp& v : s.voorwerpen(versie)) if (v.soort == Voorwerp::DRENKELING)
			for (const AndereLoper& l : s.klussers()) if (l.lijf && l.lijf->doet() == LijfStand::ZWEM && std::hypot(l.plek.x - v.plek.x, l.plek.z - v.plek.z) < 3.0) return &l;
		return nullptr;
	};
	for (int i = 0; i < 60; i++) s.verder(1.0 / 60.0, in);
	meld(!pop(), "niemand in het water zonder les", 0.0, 0.0);
	s.begin_les("W4-06", true);
	double er = 0.0, diep = 0.0, draait = 0.0, sprong = 0.0, romp = 9.0, dichtst = 99.0, scheef = 0.0, hoog = 0.0, was_k = 0.0;
	std::array<double, 3> was_kop{};
	bool was = false;
	Punt was_p;
	int zwaait = 0;
	bool op_was = false, gered = false;
	constexpr double DT = 1.0 / 60.0;
	for (int i = 0; i < 60 * 200; i++) {
		s.verder(DT, in);
		s.scherm(1920, DT, {}, false, 1, 0);
		int versie = 0;
		bool ligt = false;
		for (const Voorwerp& v : s.voorwerpen(versie)) ligt = ligt || v.soort == Voorwerp::DRENKELING;
		if (!ligt && er > 1.0) {
			gered = true;
			break;
		}
		const AndereLoper* const l = pop();
		if (!l) {
			was = false;
			continue;
		}
		er += DT;
		const Houding b = s.boot();
		const double dx = l->plek.x - b.plek.x, dz = l->plek.z - b.plek.z, ver = std::hypot(dx, dz), lengte = std::hypot(b.x.x, b.x.z);
		const double langs = (dx * b.x.x + dz * b.x.z) / lengte, dwars = std::fabs(-dx * b.x.z + dz * b.x.x) / lengte;
		if (er > 3.0 && std::fabs(langs) < 2.5) romp = std::fmin(romp, dwars);
		dichtst = std::fmin(dichtst, ver);
		diep = std::fmax(diep, std::fabs(l->plek.y - s.waterhoogte(l->plek.x, l->plek.z) + 0.3));
		const std::array<double, 3> kop = l->lijf->hoofd_in(l->lijf->stand_nu());
		if (er > 1.0) hoog = std::fmax(hoog, std::fabs(kop[1] - 0.6));
		const auto g = l->lijf->gezicht();
		const double heen = std::atan2(-dx, dz);      // van hem naar de boot, kompas
		if (er > 8.0 && ver > 8.0) scheef = std::fmax(scheef, std::fabs(std::remainder(l->koers - heen, zeil::GD_TAU)));
		if (was && er > 1.0) {
			draait = std::fmax(draait, std::fabs(std::remainder(l->koers - was_k, zeil::GD_TAU)) / DT);
			sprong = std::fmax(sprong, std::sqrt(std::pow(kop[0] - was_kop[0], 2) + std::pow(kop[1] - was_kop[1], 2) + std::pow(kop[2] - was_kop[2], 2)) + std::hypot(l->plek.x - was_p.x, l->plek.z - was_p.z));
		}
		const double hand = std::fmax(l->lijf->palm_in(l->lijf->stand_nu(), 0)[1], l->lijf->palm_in(l->lijf->stand_nu(), 1)[1]);
		const bool op = hand > kop[1];
		if (op && !op_was) zwaait++;
		op_was = op;
		was = true;
		was_k = l->koers;
		was_kop = kop;
		was_p = l->plek;
	}
	meld(er > 20.0, "s dat er een mens in het water ligt, m dat de boot dichtst bij was", er, dichtst);
	meld(gered, "en de boot haalt hem op", er, 0.0);
	meld(diep < 0.02, "hij drijft mee op de golven", diep, 0.0);
	meld(hoog < 0.1, "zijn hoofd steekt boven het water (m van 0,3)", hoog, 0.0);
	meld(draait < 1.0 && scheef < 0.8, "hij draait rustig mee met de boot (rad/s, rad)", draait, scheef);
	meld(sprong < 0.05, "zijn hoofd schokt niet (m per beeld)", sprong, 0.0);
	meld(zwaait >= 2, "keren gezwaaid", zwaait, er);
	meld(romp > 1.1, "m naast het midden van de boot", romp, 0.0);

	// en dan klimt hij aan boord: eerst in het water, dan als vierde in de boot, zonder ergens te verspringen
	double klimt = 0.0, schok = 0.0, derde = 0.0, boven = 0.0;
	const auto op_kaart = [&](const std::array<double, 3>& p, const Houding& h) {
		return zeil::Vector3(h.plek.x + h.x.x * p[0] + h.y.x * p[1] + h.z.x * p[2], h.plek.y + h.x.y * p[0] + h.y.y * p[1] + h.z.y * p[2], h.plek.z + h.x.z * p[0] + h.y.z * p[1] + h.z.z * p[2]);
	};
	zeil::Vector3 waar, waar3;
	bool vorige = false, zat = false;
	for (int i = 0; i < 60 * 12; i++) {
		s.verder(DT, in);
		s.scherm(1920, DT, {}, false, 1, 0);
		const Houding b = s.boot();
		const Opvarende &v = s.opvarenden()[3], &d = s.opvarenden()[2];
		zeil::Vector3 nu;
		bool zie = false;
		if (v.zichtbaar) nu = op_kaart(v.lijf->hoofd_in(v.lijf->stand_nu()), b), zie = true;
		else for (const AndereLoper& l : s.klussers()) if (l.lijf && (l.lijf->doet() == LijfStand::ZWEM || l.lijf->doet() == LijfStand::CRAWL_NR)) {
			const std::array<double, 3> k = l.lijf->hoofd_in(l.lijf->stand_nu());
			const double c = std::cos(zeil::GD_PI * 0.5 - l.koers), z = std::sin(zeil::GD_PI * 0.5 - l.koers);
			nu = zeil::Vector3(l.plek.x + c * k[0] + z * k[2], l.plek.y + k[1], l.plek.z - z * k[0] + c * k[2]);
			zie = true;
		}
		const zeil::Vector3 drie = op_kaart(d.lijf->hoofd_in(d.lijf->stand_nu()), b);
		if (vorige && zie) {
			schok = std::fmax(schok, (nu - waar).length());
			if (i < 600) derde = std::fmax(derde, (drie - waar3).length());
		}
		if (vorige && !zie) schok = 9.0;      // ineens weg
		if (!v.zichtbaar && zie) klimt += DT;
		zat = v.zichtbaar;
		boven = nu.y - s.waterhoogte(nu.x, nu.z);
		vorige = zie;
		waar = nu;
		waar3 = drie;
	}
	meld(zat && klimt > 0.2 && klimt < 9.0, "s dat hij naar de boot zwemt, en dan zit hij erin; m zijn hoofd boven het water", klimt, boven);
	meld(schok < 0.1, "bij het erin klimmen verspringt hij niet (m per beeld), en wie opschuift ook niet", schok, derde);
	meld(derde < 0.04, "wie opschuift", derde, 0.0);
	return mis;
}
