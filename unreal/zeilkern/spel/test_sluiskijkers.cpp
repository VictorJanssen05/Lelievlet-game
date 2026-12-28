// De wandelaars bij de sluizen: ze staan op de brug en de kade, kijken naar jou, zwaaien, en lopen bij de Bergsluis met je mee.
#include <array>
#include <cmath>
#include <cstdio>

#include "../wal/loopkaart.h"
#include "lees_los.h"
#include "meterbeeld.h"
#include "sluiskijkers.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_sluiskijkers(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) mis++;
		std::printf("%s sluiskijkers, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	route::Sluizen kaart;
	kaart.lees(zeil::Variant::lees_json(lees_los(spel, "route.json"))["sluizen"]);
	Loopkaart grond;
	grond.lees(lees_los(spel, "loopkaart.bin"));
	VletSpel s;
	s.laad([&](const char* n) { return lees_los(spel, n); });
	s.verder(1.0 / 60.0, {});
	const Lijf& model = *s.opvarenden()[1].lijf;
	for (int nr = 0; nr < 2; nr++) {
		const route::Sluis& sl = kaart.lijst[nr];
		SluisKijkers k;
		std::vector<AndereLoper> l;
		double hoog = 0.0, schok = 0.0, stap = 0.0, dicht = 9.0, hand[2] = {-9.0, -9.0}, weg_van = 0.0;
		bool muur = false, was_er = false;
		std::array<double, 3> was[2]{};
		zeil::Vector2 plek[2];
		// de boot vaart met 1 m/s van buiten de kolk in, ligt een halve minuut stil en vaart er aan de andere kant uit
		double boot = -40.0;
		const auto beeld = [&](double t) {
			const zeil::Vector2 ik = sl.a + sl.r * boot;
			l.clear();
			k.stap(1.0 / 60.0, kaart, ik, t, model, l);
			if (l.size() != 2) return;
			for (int i = 0; i < 2; i++) {
				const zeil::Vector2 p(l[i].plek.x, l[i].plek.z);
				hoog = std::fmax(hoog, std::fabs(grond.op(p.x, p.y).hoogte - l[i].plek.y));
				muur = muur || grond.houdt_tegen(p.x, p.y);
				const std::array<double, 3> h = l[i].lijf->palm_in(l[i].lijf->stand_nu(), 1);
				hand[i] = std::fmax(hand[i], h[1] - l[i].lijf->hoofd_in(l[i].lijf->stand_nu())[1]);
				if (was_er) {
					schok = std::fmax(schok, std::hypot(h[0] - was[i][0], h[1] - was[i][1], h[2] - was[i][2]));
					stap = std::fmax(stap, zeil::getal(p.distance_to(plek[i])));
				}
				was[i] = h;
				plek[i] = p;
			}
			dicht = std::fmin(dicht, zeil::getal(plek[0].distance_to(plek[1])));
			was_er = true;
		};
		double t = 0.0;
		for (; boot < sl.lang * 0.6; t += 1.0 / 60.0) {
			beeld(t);
			boot += 1.0 / 60.0;
		}
		for (int i = 0; i < 60 * 30; i++, t += 1.0 / 60.0) beeld(t);
		for (int i = 0; i < 2; i++) weg_van = std::fmax(weg_van, std::fabs(zeil::getal((plek[i] - sl.a).dot(sl.r)) - boot));
		double kijkt = 0.0;      // rad dat ze van de kolk af staan
		for (int i = 0; i < 2; i++) {
			const zeil::Vector2 naar = sl.a + sl.r * boot - plek[i];
			kijkt = std::fmax(kijkt, std::fabs(std::remainder(l[i].koers - std::atan2(naar.x, -zeil::getal(naar.y)), 6.283185307)));
		}
		for (; boot < sl.lang + 60.0; t += 1.0 / 60.0) {
			beeld(t);
			boot += 1.0 / 60.0;
		}
		boot = sl.lang + 200.0;
		beeld(t);
		meld(was_er && hoog < 0.08 && !muur, sl.naam + ", ze staan op de grond en niet in een muur (m)", hoog, muur);
		meld(hand[0] > 0.05 && hand[1] > 0.05 && hand[0] < 0.5 && hand[1] < 0.5, sl.naam + ", ze zwaaien allebei (m hand boven hun hoofd)", hand[0], hand[1]);
		meld(schok < 0.12 && stap < 0.03, sl.naam + ", zonder schok (m in een beeld: hand, voeten)", schok, stap);
		meld(dicht > 0.7, sl.naam + ", niet door elkaar heen (m)", dicht, 0.0);
		meld(kijkt < 1.0 && (nr == 0 || weg_van < 7.0), sl.naam + ", ze kijken naar je en lopen bij de Bergsluis mee (rad, m langs de kolk)", kijkt, weg_van);
		meld(l.empty(), sl.naam + ", ver weg zijn ze er niet", static_cast<double>(l.size()), 0.0);
	}
	return mis;
}
