// Wrikken in de vlet en de schouw: de riem gaat door het wrikgat, zijn twee handen blijven eraan, zijn voeten blijven staan en niets schokt.
#include <array>
#include <cmath>
#include <cstdio>

#include "bemanning.h"
#include "lees_los.h"
#include "stand3.h"
#include "vlet_spel.h"

using namespace vletspel;

int test_wrikken(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const std::string& wat, double a) {
		if (!goed) mis++;
		std::printf("%s wrikken: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a);
	};
	for (const int boot : {0, 6}) {
		VletSpel s;
		const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); }, 0);
		if (!fout.empty()) {
			meld(false, "bestand " + fout, 0.0);
			return mis;
		}
		s.zet_boot(boot);
		const std::string naam = s.schouw() ? "schouw, " : "vlet, ";
		meld(s.schouw() == (boot == 6), naam + "de goede boot", boot);
		const Vector3 gat = s.schouw() ? Vector3(-2.970, 0.720, 0.300) : Vector3(-2.730, 0.640, 0.290);
		const auto tik = [&](const Invoer& in, int n = 1) { for (int i = 0; i < n; i++) s.verder(1.0 / 60.0, in); };
		tik({}, 60);
		const Vector3 rust = vec(s.deel(RIEM).plek);
		meld(rust.x > 1.0 && s.deel(RIEM).x.x > 0.999, naam + "zeilend ligt de riem op de banken", rust.x);
		Invoer knop;
		knop.wrikken = true;
		tik(knop);
		double schok = 0.0, naast = 0.0, door = 0.0, schuift = 0.0, links = 0.0, rechts = 0.0, hoofd = 9.0;
		std::array<Vector3, 5> was;
		std::array<Vector3, 2> voet;
		for (int i = 0; i < 60 * 18; i++) {
			Invoer in;
			in.groot_trigger = i > 360 ? 1.0 : 0.0;
			tik(in);
			const Lijf& l = *s.opvarenden()[0].lijf;
			const std::vector<float>& h = l.stand_nu();
			const auto p = [](const std::array<double, 3>& a) { return Vector3(a[0], a[1], a[2]); };
			const std::array<Vector3, 5> nu = {p(l.palm_in(h, 0)), p(l.palm_in(h, 1)), p(l.enkel_in(h, 0)), p(l.enkel_in(h, 1)), p(l.hoofd_in(h))};
			if (i > 0) for (size_t k = 0; k < 5; k++) schok = maxf(schok, nu[k].distance_to(was[k]));
			was = nu;
			const Stand3 riem = stand(s.deel(RIEM));
			if (i == 360) voet = {nu[2], nu[3]};
			if (i <= 360) continue;
			for (size_t k = 0; k < 2; k++) {
				const Vector3 los = riem.basis.transposed() * (nu[k] - riem.plek);
				naast = maxf(naast, std::hypot(los.y, los.z));
				schuift = maxf(schuift, nu[2 + k].distance_to(voet[k]));
			}
			const Vector3 bij = riem.basis.transposed() * (gat - riem.plek);
			door = maxf(door, std::hypot(bij.y, bij.z));
			links = minf(links, riem.plek.z - gat.z);
			rechts = maxf(rechts, riem.plek.z - gat.z);
			hoofd = minf(hoofd, nu[4].y);
		}
		meld(schok < 0.06, naam + "niets schokt, grootste stap per beeld in m", schok);
		meld(naast < 0.04, naam + "allebei zijn handen zitten aan de riem, verste afstand in m", naast);
		meld(door < 0.01, naam + "de riem gaat door het wrikgat, afstand in m", door);
		meld(schuift < 0.03, naam + "zijn voeten blijven staan, verste stap in m", schuift);
		meld(links < -0.1 && rechts > 0.1 && rechts - links > 0.5, naam + "het handvat gaat naar twee kanten, in m", rechts - links);
		meld(hoofd > 1.4, naam + "hij staat, laagste hoogte van zijn hoofd in m", hoofd);
		tik(knop);
		tik({}, 60 * 6);
		const Lijf& l = *s.opvarenden()[0].lijf;
		meld(vec(s.deel(RIEM).plek).distance_to(rust) < 1e-6 && l.hoofd_in(l.stand_nu())[1] < 1.4, naam + "daarna ligt de riem weer binnen en zit hij", l.hoofd_in(l.stand_nu())[1]);
	}
	return mis;
}
