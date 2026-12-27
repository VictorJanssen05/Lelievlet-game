// Bewegen als echte mensen: niemand doet hetzelfde als een ander, niets schokt, voeten blijven op de grond en niemand zakt door de bank.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <string>
#include <vector>

#include "../eigen/zeiler.h"
#include "../wal/lijf.h"
#include "test_bemanning.h"

namespace vletspel {

int toets_gebaren(const Lijf& mal) {
	int fouten = 0;
	const auto kijk = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) fouten++;
		std::printf("%s gebaren: %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	constexpr int MENSEN = 12, BEELDEN = 60 * 120;
	const struct { LijfStand stand; const char* wat; } DOET[] = {{{LijfStand::GANG, 0.0, 0.0}, "staan"}, {{LijfStand::GANG, 0.0, 0.0, true}, "praten"}, {{LijfStand::ZIT, 0.0, 0.0}, "zitten"}, {{LijfStand::ZWAAI, 0.0, 0.0}, "zwaaien"}, {{LijfStand::JUICH, 0.0, 0.0}, "juichen"}};
	for (const auto& d : DOET) {
		std::vector<Lijf> wie(MENSEN, mal);
		std::vector<std::vector<float>> was(MENSEN);
		double schok = 0.0, laag = 9.0, hoog = -9.0, minst = 9.0, stil = 9.0;
		std::vector<double> bewoog(MENSEN, 0.0);
		for (int i = 0; i < MENSEN; i++) wie[static_cast<size_t>(i)].word(static_cast<uint32_t>(i + 1));
		for (int b = 0; b < BEELDEN; b++) {
			const bool meet = b % 60 < 2;
			for (size_t i = 0; i < MENSEN; i++) {
				wie[i].volg(1.0 / 60.0, d.stand);
				if (!meet) continue;
				const std::vector<float>& p = wie[i].punten();
				if (b % 60 == 1) {
					double ver = 0.0;
					for (size_t k = 0; k < p.size(); k++) ver = std::fmax(ver, std::fabs(p[k] - was[i][k]));
					schok = std::fmax(schok, ver);
					bewoog[i] += ver;
				}
				was[i] = p;
				if (b % 60 == 1) {
					double onder = 9.0;
					for (size_t k = 1; k < p.size(); k += 3) onder = std::fmin(onder, p[k]);
					laag = std::fmin(laag, onder);
					hoog = std::fmax(hoog, onder);
				}
			}
			if (b % 60 != 1 || b < 60) continue;      // in het begin komen ze allemaal nog uit dezelfde houding
			for (size_t i = 0; i < MENSEN; i++) for (size_t j = i + 1; j < MENSEN; j++) {      // het verste punt waarin twee mensen verschillen
				double ver = 0.0;
				for (size_t k = 0; k < was[i].size(); k++) ver = std::fmax(ver, std::fabs(was[i][k] - was[j][k]));
				minst = std::fmin(minst, ver);
			}
		}
		for (const double v : bewoog) stil = std::fmin(stil, v);
		std::printf("  %s\n", d.wat);
		kijk(schok < 0.12, "niemand schokt, grootste stap per beeld in m", schok);
		kijk(laag > -0.06 && hoog < 0.05, "de voeten zijn op de grond, laagste punt van en tot in m", laag, hoog);
		kijk(minst > 0.01, "geen twee mensen staan of zitten ooit hetzelfde, kleinste verschil in m", minst);
		kijk(stil > 0.02, "en niemand staat stil, in m over 120 beelden", stil);
	}
	// van lopen naar staan en zitten, zonder schok
	Lijf l = mal;
	l.word(5);
	std::vector<float> was;
	double schok = 0.0;
	for (int b = 0; b < 1200; b++) {
		const int stuk = b / 200;
		l.volg(1.0 / 60.0, {stuk == 3 ? LijfStand::ZWAAI : LijfStand::GANG, stuk % 2 == 0 ? 1.2 : 0.0, 0.0});
		const std::vector<float>& p = l.punten();
		if (!was.empty()) for (size_t k = 0; k < p.size(); k++) schok = std::fmax(schok, std::fabs(p[k] - was[k]));
		was = p;
	}
	kijk(schok < 0.12, "van lopen naar stilstaan en terug gaat vloeiend, grootste stap per beeld in m", schok);
	return fouten;
}

}  // namespace vletspel
