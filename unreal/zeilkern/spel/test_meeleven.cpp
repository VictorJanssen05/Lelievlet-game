// De bemanning juicht als een les gehaald is, met de handen die vrij zijn en ieder anders, en veert mee met een klap. Zonder schok, en daarna zit iedereen weer.
#include <algorithm>
#include <cmath>
#include <cstdio>

#include "bemanning.h"
#include "test_bemanning.h"

namespace vletspel {

int toets_meeleven(const AanBoord& houding, const Lijf& mal) {
	int fouten = 0;
	const auto kijk = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) fouten++;
		std::printf("%s meeleven: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	constexpr double DT = 1.0 / 60.0;
	for (int soort = 0; soort < 2; soort++) {
		Bemanning m;
		Gevoel g;
		g.om.roer = {soort == 0 ? -2.56 : -2.9715, soort == 0 ? 0.319 : 0.286, 0.0};
		g.om.roer_as = {soort == 0 ? -0.5969 : -0.3077, soort == 0 ? 0.8023 : 0.9515, 0.0};
		double schok = 0.0, hoogst[4] = {-9.0, -9.0, -9.0, -9.0}, na[4] = {}, laag = 9.0, hoog = -9.0, voor = 0.0, begin[4] = {}, gelijk = 9.0;
		std::array<double, 3> hoofd{};
		std::vector<float> was[4];
		for (int i = 0; i < 60 * 24; i++) {
			const double t = i * DT;
			g.beleefd.gehaald = t > 5.0 ? 1 : 0;
			g.beleefd.klap = i == 60 * 16 ? 1.0 : 0.0;
			m.volg(DT, houding, mal, soort == 1, 0.05, 1, 4, g, 3);
			for (size_t w = 0; w < 4; w++) {
				const std::vector<float>&p = m.wie[w].lijf->punten(), &s = m.wie[w].lijf->stand_nu();
				if (!was[w].empty()) for (size_t k = 0; k < p.size(); k++) schok = std::fmax(schok, std::fabs(p[k] - was[w][k]));
				was[w] = p;
				const double op = std::fmax(mal.palm_in(s, 0)[1], mal.palm_in(s, 1)[1]) - mal.hoofd_in(s)[1];
				if (t > 5.0 && t < 12.0) hoogst[w] = std::fmax(hoogst[w], op);
				if (t > 12.0) na[w] += op / (60.0 * 12.0);      // gemiddeld, want af en toe krabt er iemand op zijn hoofd
				if (w == 0 && t > 4.0 && t < 12.0) laag = std::fmin(laag, mal.palm_in(s, 0)[1]), hoog = std::fmax(hoog, mal.palm_in(s, 0)[1]);
				if (begin[w] == 0.0 && t > 5.0 && op > -0.35) begin[w] = t;
			}
			const std::vector<float>& s = m.wie[1].lijf->stand_nu();
			if (i == 60 * 16) hoofd = mal.hoofd_in(s);
			if (i > 60 * 16 && i < 60 * 17) voor = std::fmax(voor, mal.hoofd_in(s)[0] - hoofd[0]);
		}
		for (int a = 1; a < 4; a++) for (int b = 1; b < a; b++) gelijk = std::fmin(gelijk, std::fabs(begin[a] - begin[b]));
		const double minst = std::min({hoogst[1], hoogst[2], hoogst[3]});
		kijk(minst > -0.30, "de maten juichen, laagste hand op zijn hoogst boven het hoofd in m", minst);
		kijk(std::max({na[1], na[2], na[3]}) < -0.35, "en daarna zitten ze weer gewoon", std::max({na[1], na[2], na[3]}));
		kijk(hoog - laag < 0.02, "de stuurman laat de helmstok niet los, m", hoog - laag);
		kijk(gelijk > 0.0, "ze beginnen niet tegelijk, s", gelijk);
		kijk(schok < 0.16, "niemand schokt, grootste stap per beeld in m", schok);
		kijk(voor > 0.03 && voor < 0.25, "bij een klap schiet zijn hoofd naar voren, m", voor);
	}
	return fouten;
}

}  // namespace vletspel
