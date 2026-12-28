// Reven: de fokkenmaat staat bij de mast, rolt met zijn handen om de beurt het zeil om de giek, en gaat daarna weer zitten.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <vector>

#include "bemanning.h"
#include "test_bemanning.h"
#include "vlet_delen.h"

namespace vletspel {

int toets_reven(const AanBoord& houding, const Lijf& mal) {
	int fouten = 0;
	const auto kijk = [&](bool goed, const char* wat, double a) {
		if (!goed) fouten++;
		std::printf("%s reven: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, a);
	};
	constexpr double DT = 1.0 / 60.0, ERBIJ = 2.0, ERUIT = 12.0, EINDE = 20.0, SLAG = 0.22;
	double schok = 0.0, ernaast = 0.0, erin = 9.0, glijdt = 0.0, korter = 9.0, zit = 0.0, dichtbij = 9.0, hoog = -9.0, hoofd = 9.0;
	for (int geval = 0; geval < 24; geval++) {
		const int kant = geval % 2, aantal = 2 + geval / 2 % 3;
		const double giek = (kant == 1 ? -1.0 : 1.0) * (0.15 + 0.35 * (geval / 6)), eerst = 0.44 * (geval % 3);
		Bemanning m;
		Gevoel g{0.0, 0.0, 0.0};
		Omgeving& om = g.om;
		om.giek[0] = 0.895;
		om.giek[1] = 1.027;
		om.giek[2] = -giek;
		om.giek[3] = 2.88;
		om.roer = {-2.56, 0.319, 0.0};
		om.roer_as = {-0.5969, 0.8023, 0.0};
		om.schoot[0] = om.schoot[1] = 0.7;
		std::vector<float> was[4];
		std::array<double, 3> stoel{}, palm_was[2]{};
		for (int i = 0; i < static_cast<int>(EINDE / DT); i++) {
			const double t = i * DT, rif_was = om.rif[0];
			om.rif[0] = eerst + SLAG * (std::clamp((t - ERBIJ) / 4.0, 0.0, 1.0) - std::clamp((t - ERUIT) / 4.0, 0.0, 1.0));
			om.rif[1] = rif::dikte(om.rif[0], 0.25);
			m.volg(DT, houding, mal, false, 0.0, kant, aantal, g, 3);
			for (size_t w = 0; w < static_cast<size_t>(aantal); w++) {
				const std::vector<float>& p = m.wie[w].lijf->punten();
				if (!was[w].empty()) for (size_t k = 0; k < p.size(); k++) schok = std::fmax(schok, std::fabs(p[k] - was[w][k]));
				was[w] = p;
			}
			const std::vector<float>& s = m.wie[1].lijf->stand_nu();
			const auto h = mal.heup_in(s);
			if (i == 60) stoel = h;
			for (size_t w = 0; w < static_cast<size_t>(aantal); w++) {
				if (w == 1) continue;
				const auto n = mal.heup_in(m.wie[w].lijf->stand_nu());
				dichtbij = std::fmin(dichtbij, std::hypot(h[0] - n[0], h[2] - n[2]));
			}
			// een punt in de assen van de giek: afstand tot het hart
			const auto tot_giek = [&](const std::array<double, 3>& p, double& rond) {
				const double x = p[0] - om.giek[0], y = p[1] - om.giek[1], z = p[2], dwars = x * std::sin(om.giek[2]) + z * std::cos(om.giek[2]);
				rond = std::atan2(dwars, y);
				return std::hypot(dwars, y);
			};
			const double staat = m.gang(1).bij_mast();
			double best = 9.0, best_glijdt = 9.0;
			for (int hand = 0; hand < 2; hand++) {
				const auto p = mal.palm_in(s, hand);
				double rond = 0.0, rond_was = 0.0;
				const double r = tot_giek(p, rond);
				tot_giek(palm_was[hand], rond_was);
				if (staat >= 1.0) {
					erin = std::fmin(erin, r - om.rif[1]);
					best = std::fmin(best, std::fabs(r - om.rif[1]));
					if (r - om.rif[1] < 0.03) best_glijdt = std::fmin(best_glijdt, std::fabs((rond - rond_was) * om.rif[1] - (om.rif[0] - rif_was)) / DT);
				}
				palm_was[hand] = p;
			}
			if (staat >= 1.0) {
				double rond = 0.0;
				hoofd = std::fmin(hoofd, tot_giek(mal.hoofd_in(s), rond));
				ernaast = std::fmax(ernaast, best);
				for (int voet = 0; voet < 2; voet++) hoog = std::fmax(hoog, mal.enkel_in(s, voet)[1]);
				if (best_glijdt < 9.0 && om.rif[0] != rif_was && m.gang(1).reeft() >= 1.0) glijdt = std::fmax(glijdt, best_glijdt);
			}
			if ((t > ERBIJ + 1.0 && t < ERBIJ + 4.0) || (t > ERUIT + 1.0 && t < ERUIT + 4.0)) korter = std::fmin(korter, staat);
			if ((t > ERBIJ + 7.0 && t < ERUIT) || t > ERUIT + 7.0) zit = std::fmax(zit, std::hypot(h[0] - stoel[0], h[1] - stoel[1], h[2] - stoel[2]));
		}
		std::printf("  kant %d giek %.2f aantal %d: ernaast %.3f erin %.3f schok %.3f glijdt %.3f hoofd %.2f\n", kant, giek, aantal, ernaast, erin, schok, glijdt, hoofd);
	}
	kijk(schok < 0.20, "niemand schokt, grootste stap per beeld in m", schok);
	kijk(korter >= 1.0, "zolang de giek rolt staat hij erbij", korter);
	kijk(ernaast < 0.05, "er is altijd een hand aan het doek, grootste afstand in m", ernaast);
	kijk(erin > -0.03, "zijn handpalmen gaan niet door de giek, m", erin);
	kijk(glijdt < 0.10, "zijn hand gaat met het doek mee, verschil in m/s", glijdt);
	kijk(hoofd > 0.25, "zijn hoofd blijft van de giek af, m", hoofd);
	kijk(hoog < 0.12, "zijn voeten staan op de vloer, hoogste enkel in m", hoog);
	kijk(dichtbij > 0.33, "hij gaat door niemand heen, kleinste afstand tussen twee heupen in m", dichtbij);
	kijk(zit < 0.08, "daarna zit hij weer op zijn plek, verschil in m", zit);
	return fouten;
}

}  // namespace vletspel
