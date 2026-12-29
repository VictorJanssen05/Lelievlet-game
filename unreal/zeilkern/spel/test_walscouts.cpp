// De scouts aan wal: om de beurt praten, naar een boot kijken en zwaaien, op de rand van de kade zitten, en je lijn aanpakken als je aanlegt (helling/thuis.cpp en lijn_aan.cpp).
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <map>

#include "../bron/gd.h"
#include "../helling/terrein.h"
#include "vlet_spel.h"

using namespace vletspel;

namespace {
double hoek(double a) { return std::remainder(a, zeil::GD_TAU); }
/// Waar zijn gezicht heen wijst op de kaart (kompas, rad).
double kijkt(const AndereLoper& l) {
	const auto g = l.lijf->gezicht();
	return l.koers + std::atan2(g[2], g[0]);
}
}

int test_walscouts(VletSpel& s) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s scouts aan wal, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	helling::Terrein t;      // zoals in motorboot_beeld.json
	t.nul[0] = -566.6, t.nul[1] = -68.4;
	t.langs[0] = -0.4132046, t.langs[1] = 0.9106383, t.uit[0] = 0.9106383, t.uit[1] = 0.4132046;
	const auto begin = [&](double a, double d, double da, double dd) {
		double x = 0.0, z = 0.0;
		t.naar_kaart({a, d}, x, z);
		s.zet_start(x, z, zeil::rad_to_deg(t.koers(da, dd)));
	};
	struct Vorig { double koers = 0.0, kijk = 0.0; Punt p; bool er = false, op = false; };
	std::map<const Lijf*, Vorig> was;
	double draait = 0.0, kopt = 0.0, sprong = 0.0;
	int zwaait = 0, tegelijk = 0;
	const auto tik = [&](const Invoer& in) {
		s.verder(1.0 / 60.0, in);
		int nu = 0;
		for (const AndereLoper& l : s.klussers()) {
			if (l.vast == "vlet_stootwil") continue;      // Jos rent, die heeft zijn eigen test (test_buurman.cpp)
			Vorig& v = was[l.lijf];
			const bool op = std::hypot(l.lijf->gezicht()[0], l.lijf->gezicht()[2]) > 0.5;
			if (v.er) {
				draait = std::fmax(draait, std::fabs(hoek(l.koers - v.koers)));
				if (op && v.op) kopt = std::fmax(kopt, std::fabs(hoek(kijkt(l) - v.kijk)));      // niet als hij naar de grond kijkt
				sprong = std::fmax(sprong, std::hypot(l.plek.x - v.p.x, l.plek.y - v.p.y, l.plek.z - v.p.z));
			}
			v = {l.koers, kijkt(l), l.plek, true, op};
			nu += l.lijf->doet() == LijfStand::ZWAAI;
		}
		std::erase_if(was, [&](const auto& q) { return std::none_of(s.klussers().begin(), s.klussers().end(), [&](const AndereLoper& l) { return l.lijf == q.first; }); });      // wie te ver weg is, tekenen we niet
		zwaait += nu > 0;
		tegelijk = std::max(tegelijk, nu);
	};
	Invoer niets, strijk, vast;
	strijk.hijs_groot = strijk.hijs_fok = true;
	vast.vastmaken = true;
	s.zet_windkracht(3.0);

	// een boot die langs de steiger drijft: wie op de rand van de kade zit, kijkt vaker naar hem dan ergens anders heen
	int kijkt_mee = 0, beelden = 0, rand = 0;
	for (int keer = 0; keer < 6; keer++) {
		begin(18.0 + keer, 18.0, 1.0, 0.0);
		was.clear();
		for (int i = 0; i < 60 * 15; i++) {
			tik(niets);
			for (const AndereLoper& l : s.klussers()) {
				const helling::Plek p = t.naar_terrein(l.plek.x, l.plek.z);
				if (l.lijf->doet() != LijfStand::ZIT || p.a < 25.0) continue;
				rand += l.plek.y > 0.2 && l.plek.y < 0.26 && p.d > -0.4 && p.d < 0.0;
				const double boot = std::atan2(s.boot().plek.x - l.plek.x, -(s.boot().plek.z - l.plek.z));
				beelden++;
				kijkt_mee += std::fabs(hoek(kijkt(l) - boot)) < 0.35;
			}
		}
	}
	meld(beelden > 5000 && rand == beelden, "een zit op de rand van de kade, benen over de kant (beelden)", beelden, rand);
	meld(kijkt_mee > beelden * 0.3, "hij kijkt naar de boot die langs komt (deel van de tijd)", kijkt_mee / static_cast<double>(beelden), 0.0);
	meld(zwaait > 100 && zwaait < 2500 && tegelijk < 4, "er wordt gezwaaid, maar niet door iedereen tegelijk (beelden, tegelijk)", zwaait, tegelijk);

	// aanleggen: er komt iemand die hurkt, met zijn handen bij de lijn
	double bij = 9.0, laag = 9.0;
	bool gelegd = false, riep = false, zei = false;
	begin(-60.0, 90.0, 0.22, -1.0);      // eerst een poos ver weg, zodat iedereen weer op zijn plek is
	for (int i = 0; i < 60 * 30; i++) tik(niets);
	begin(9.6, 33.5, 0.22, -1.0);
	was.clear();
	tik(strijk);
	for (int i = 0; i < 60 * 40; i++) {
		const bool kan = s.meters().kan_vast == 1 && s.meters().vast == 0 && s.meters().vaart_kn < 1.1 && !gelegd && i > 60 * 7;
		tik(kan ? vast : niets);
		gelegd = gelegd || s.meters().vast == 1;
		for (const AndereLoper& l : s.klussers()) {
			riep = riep || (!l.naam.empty() && !gelegd);
			zei = zei || (!l.naam.empty() && gelegd);
			const helling::Plek p = t.naar_terrein(l.plek.x, l.plek.z), neus = t.naar_terrein(s.boot().plek.x + s.boot().x.x * 2.8, s.boot().plek.z + s.boot().x.z * 2.8);
			if (l.naam.empty() && !gelegd) continue;
			bij = std::fmin(bij, helling::afstand(p, neus));
			if (gelegd) laag = std::fmin(laag, l.lijf->hand()[1]);
		}
	}
	meld(gelegd && riep && bij < 4.0, "wie aanlegt krijgt hulp: iemand komt naar je boeg (m)", bij, 0.0);
	meld(zei && laag < 0.32, "hij hurkt en legt de lijn vast (hoogte van zijn hand, m)", laag, 0.0);
	int terug = 0;
	for (int i = 0; i < 60 * 40; i++) tik(niets);
	for (const AndereLoper& l : s.klussers()) terug += helling::afstand(t.naar_terrein(l.plek.x, l.plek.z), t.naar_terrein(s.boot().plek.x, s.boot().plek.z)) < 2.5 && l.naam.empty();
	meld(s.meters().vast == 1, "daarna gaat hij weer zijn gang (scouts naast de boot)", terug, 0.0);
	meld(draait < 0.13 && kopt < 0.21 && sprong < 0.08, "niemand draait of verspringt in een keer (rad, rad)", draait, kopt);
	std::printf("       scouts aan wal: grootste stap in een beeld %.3f m\n", sprong);
	tik(vast);
	s.zet_windkracht(4.0);
	return mis;
}
