// De mensen in de boot: handen die niet loslaten, geen schokken, om zich heen kijken, en in elke boot andere mensen.
#include <cmath>
#include <cstdio>
#include <string>

#include "../eigen/zeiler.h"
#include "bemanning.h"
#include "test_bemanning.h"

namespace vletspel {

namespace {
int fouten = 0;
void kijk(bool goed, const char* wat, double a = 0.0, double b = 0.0) {
	if (!goed) fouten++;
	std::printf("%s bemanning: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
}
}

int toets_bemanning(const std::string& json, const std::string& bin, const std::string& voet_json, const std::string& voet_bin, const std::string& gebaren_json, const std::string& gebaren_bin) {
	fouten = 0;
	AanBoord houding;
	Lijf mal;
	kijk(houding.lees(json, bin).empty() && mal.lees(voet_json, voet_bin).empty(), "de houdingen zijn te lezen");
	kijk(!mal.lees_gebaren(gebaren_json, gebaren_bin.substr(2)).empty() && mal.lees_gebaren(gebaren_json, gebaren_bin).empty(), "de opnames van echte mensen zijn te lezen");
	kijk(houding.motor.size() == 6 && !AanBoord().lees(json, bin.substr(4)).empty(), "zes motorboten, en een half bestand wordt afgekeurd");
	for (int soort = 0; soort < 2; soort++) for (int kant = 0; kant < 2; kant++) {
		Bemanning m;
		double sprong = 0.0, laagst = 9.0, hoogst = -9.0, draai = 0.0;
		int wissels = 0, hand = -1;
		std::vector<float> was[4];
		for (int i = 0; i <= 3600; i++) {
			const double t = i / 60.0;
			Gevoel g{0.3 * std::sin(t * 0.7), 0.08 * std::sin(t * 2.1), 0.2 * std::sin(t * 0.4)};
			const double roer = 0.6 * std::sin(t * 6.283185307 / 10.0);
			g.om.roer = {soort == 0 ? -2.56 : -2.9715, soort == 0 ? 0.319 : 0.286, 0.0};
			g.om.roer_as = {soort == 0 ? -0.5969 : -0.3077, soort == 0 ? 0.8023 : 0.9515, 0.0};
			g.om.roer_hoek = roer * 1.4835;
			m.volg(1.0 / 60.0, houding, mal, soort == 1, roer, kant, 4, g, 3);
			for (size_t w = 0; w < 4; w++) {
				const std::vector<float>& p = m.wie[w].lijf->punten();
				if (!was[w].empty()) for (size_t k = 0; k < p.size(); k++) sprong = std::fmax(sprong, std::fabs(p[k] - was[w][k]));
				was[w] = p;
			}
			const auto voor = m.wie[1].lijf->gezicht();
			const double hoek = std::atan2(voor[2], voor[0]);
			laagst = std::fmin(laagst, hoek);
			hoogst = std::fmax(hoogst, hoek);
			if (i > 0 && m.aan_roer().hand() != hand) wissels++;
			hand = m.aan_roer().hand();
			draai = std::fmax(draai, std::fabs(voor[1]));
		}
		kijk(sprong < 0.16, "niemand schokt, grootste stap per beeld in m", sprong);
		kijk(wissels == 12, "de stuurman wisselt van hand, twee keer per slag van tien tellen", wissels);
		kijk(hoogst - laagst > 0.6 && draai < 0.75, "de fokkenmaat kijkt om zich heen", hoogst - laagst, draai);
	}
	bool anders = true;
	for (int boot = 0; boot < 12; boot++) for (int i = 0; i < 4; i++) for (int k = 0; k < i; k++) anders = anders && eigen::iemand(boot * 4 + i) != eigen::iemand(boot * 4 + k);
	kijk(anders, "niemand in een boot heeft dezelfde kleren als een ander");
	return fouten + toets_gebaren(mal) + toets_overstap(houding, mal) + toets_hijs(houding, mal) + toets_reven(houding, mal) + toets_groet(houding, mal) + toets_meeleven(houding, mal);
}

}  // namespace vletspel
