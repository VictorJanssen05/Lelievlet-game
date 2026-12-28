// Komt er een andere boot langs, dan kijkt de bemanning ernaar en zwaait er iemand, zonder schok. De stuurman houdt zijn handen aan de helmstok.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <vector>

#include "bemanning.h"
#include "test_bemanning.h"

namespace vletspel {

int toets_groet(const AanBoord& houding, const Lijf& mal) {
	int fouten = 0;
	const auto kijk = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) fouten++;
		std::printf("%s groeten: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	constexpr double DT = 1.0 / 60.0;
	int boten = 0, zwaaiers = 0;
	double schok = 0.0, stil = 0.0, mee = 0.0, alleen = 0.0, hoogst = 0.0;
	for (int nummer = 0; nummer < 6; nummer++) for (int kant = 0; kant < 2; kant++) {
		Bemanning m;
		std::array<double, 3> was[4][4]{};      // handen, hoofd en heupen
		bool zwaait[4] = {};
		for (int i = 0; i < 60 * 40; i++) {
			const double x = 40.0 - i * DT * 2.0, zij = 8.0, ver = std::hypot(x, zij);      // hij komt ons aan stuurboord tegemoet
			Gevoel g;
			if (i > 60 * 2) {
				g.ver = ver;
				g.buur = {x / ver, 0.0, zij / ver};
			}
			m.volg(DT, houding, mal, false, 0.0, kant, 3, g, nummer);
			for (size_t w = 0; w < 3; w++) {
				const std::vector<float>& s = m.wie[w].lijf->stand_nu();
				double& erg = i > 60 * 2 ? schok : stil;
				const std::array<double, 3> nu[4] = {mal.palm_in(s, 0), mal.palm_in(s, 1), mal.hoofd_in(s), mal.heup_in(s)};
				for (size_t k = 0; k < 4; k++) {
					if (i > 60) erg = std::fmax(erg, std::hypot(nu[k][0] - was[w][k][0], nu[k][1] - was[w][k][1], nu[k][2] - was[w][k][2]));
					was[w][k] = nu[k];
				}
				const double hoofd = mal.hoofd_in(s)[1], hand = std::fmax(mal.palm_in(s, 0)[1], mal.palm_in(s, 1)[1]);
				if (hand > hoofd + 0.1 && ver < 25.0) zwaait[w] = true;
				hoogst = std::fmax(hoogst, hand - hoofd);
				const auto z = m.wie[w].lijf->gezicht();
				if (i > 60 * 5 && ver < 35.0) {
					alleen += 1.0;
					mee += std::fabs(std::remainder(std::atan2(z[2], z[0]) - std::atan2(zij, x), 6.283185307179586)) < 0.4;
				}
			}
		}
		boten++;
		zwaaiers += zwaait[1] + zwaait[2];
		if (zwaait[0]) zwaaiers += 100;      // de stuurman niet
	}
	kijk(zwaaiers >= boten * 2 / 3 && zwaaiers <= boten, "in de meeste boten zwaait een van de maten (zwaaiers, boten)", zwaaiers, boten);
	kijk(mee / alleen > 0.27, "ze kijken vaak naar die boot (deel van de tijd)", mee / alleen);
	kijk(schok < 0.07, "zonder schok (m in een beeld, en zonder boot in de buurt)", schok, stil);
	kijk(hoogst > 0.0, "zijn hand komt boven zijn hoofd uit (m)", hoogst);
	return fouten;
}

}  // namespace vletspel
