// Zeilen hijsen en strijken: de fokkenmaat staat bij de mast op de vloer, heeft de val vast, blijft van een ander af en gaat daarna weer zitten.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <vector>

#include "bemanning.h"
#include "test_bemanning.h"

namespace vletspel {

int toets_hijs(const AanBoord& houding, const Lijf& mal) {
	int fouten = 0;
	const auto kijk = [&](bool goed, const char* wat, double a = 0.0) {
		if (!goed) fouten++;
		std::printf("%s hijsen: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, a);
	};
	constexpr double DT = 1.0 / 60.0, BEGIN = 2.0, OMLAAG = 10.0, EINDE = 16.0;
	for (int soort = 0; soort < 2; soort++) {
		const bool schouw = soort == 1;
		std::printf("  %s\n", schouw ? "schouw" : "vlet");
		double schok = 0.0, ernaast = 0.0, dichtbij = 9.0, laag = 9.0, hoog = -9.0, verschil = 0.0, korter = 9.0, zit = 0.0;
		for (int geval = 0; geval < 6; geval++) {
			const int kant = geval % 2, aantal = 2 + geval / 2;
			Bemanning m;
			Omgeving om;
			om.giek[0] = schouw ? 1.116 : 0.895;
			om.giek[1] = schouw ? 0.982 : 1.027;
			om.roer = {schouw ? -2.9715 : -2.56, schouw ? 0.286 : 0.319, 0.0};
			om.roer_as = {schouw ? -0.3077 : -0.5969, schouw ? 0.9515 : 0.8023, 0.0};
			om.schoot[0] = om.schoot[1] = 0.7;
			std::vector<float> was[4];
			std::array<double, 3> stoel{};
			for (int i = 0; i < static_cast<int>(EINDE / DT); i++) {
				const double t = i * DT;
				om.op[0] = om.op[1] = t < OMLAAG ? std::clamp((t - BEGIN) * 0.25, 0.0, 1.0) : std::clamp(1.0 - (t - OMLAAG) * 0.5, 0.0, 1.0);
				om.giek[3] = om.op[0] > 0.5 ? 2.88 : 0.0;
				Gevoel g{0.0, 0.0, 0.0};
				g.om = om;
				m.volg(DT, houding, mal, schouw, 0.0, kant, aantal, g, 3);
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
				const double staat = m.gang(1).bij_mast();
				for (int voet = 0; voet < 2; voet++) {
					const double y = mal.enkel_in(s, voet)[1];
					laag = std::fmin(laag, y);
					if (staat >= 1.0) hoog = std::fmax(hoog, y);
				}
				if (staat >= 1.0) {
					const double zij = kant == 1 ? Overstap::VAL : -Overstap::VAL;
					double best = 9.0, y[2];
					for (int hand = 0; hand < 2; hand++) {
						const auto p = mal.palm_in(s, hand);
						best = std::fmin(best, std::hypot(p[0] - om.giek[0] + Overstap::VAL, p[2] - zij));
						y[hand] = p[1];
					}
					ernaast = std::fmax(ernaast, best);
					verschil = std::fmax(verschil, std::fabs(y[0] - y[1]));
				}
				if ((t > BEGIN + 1.0 && t < BEGIN + 4.0) || (t > OMLAAG + 1.0 && t < OMLAAG + 2.0)) korter = std::fmin(korter, staat);
				if ((t > BEGIN + 7.0 && t < OMLAAG) || t > OMLAAG + 5.0) zit = std::fmax(zit, std::hypot(h[0] - stoel[0], h[1] - stoel[1], h[2] - stoel[2]));
			}
		}
		kijk(schok < 0.20, "niemand schokt, grootste stap per beeld in m", schok);
		kijk(korter >= 1.0, "zolang het zeil omhoog of omlaag gaat staat hij bij de mast", korter);
		kijk(ernaast < 0.06, "er is altijd een hand aan de val, grootste afstand in m", ernaast);
		kijk(verschil > 0.25, "hij pakt hand over hand, grootste hoogteverschil in m", verschil);
		kijk(laag > -0.25 && hoog < 0.12, "zijn voeten staan op de vloer, hoogste enkel in m", hoog);
		kijk(dichtbij > 0.33, "hij gaat door niemand heen, kleinste afstand tussen twee heupen in m", dichtbij);
		kijk(zit < 0.08, "daarna zit hij weer op zijn plek, verschil in m", zit);
	}
	return fouten;
}

}  // namespace vletspel
