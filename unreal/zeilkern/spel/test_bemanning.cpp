// De mensen in de boot: handen die niet loslaten, geen schokken, om zich heen kijken, en in elke boot andere mensen.
#include <cmath>
#include <cstdio>
#include <set>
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
/// Het midden van zijn hand (0 links, 1 rechts) in deze houding.
std::array<double, 3> palm(const Lijf& mal, const std::vector<float>& stand, int hand) {
	const std::array<double, 3> p = mal.handpalm(hand);
	const float* m = &stand[(hand == 1 ? 22u : 12u) * 12u];
	std::array<double, 3> uit{};
	for (size_t k = 0; k < 3; k++) uit[k] = m[k] * p[0] + m[3 + k] * p[1] + m[6 + k] * p[2] + m[9 + k];
	return uit;
}
double ver(const double* a, const double* b) { return std::hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]); }
}

int toets_bemanning(const std::string& json, const std::string& bin, const std::string& voet_json, const std::string& voet_bin) {
	fouten = 0;
	AanBoord houding;
	Lijf mal;
	kijk(houding.lees(json, bin).empty() && mal.lees(voet_json, voet_bin).empty(), "de houdingen zijn te lezen");
	kijk(houding.motor.size() == 6 && !AanBoord().lees(json, bin.substr(4)).empty(), "zes motorboten, en een half bestand wordt afgekeurd");
	for (int soort = 0; soort < 2; soort++) for (int kant = 0; kant < 2; kant++) {
		Bemanning m;
		double sprong = 0.0, los = 0.0, laagst = 9.0, hoogst = -9.0, draai = 0.0;
		int wissels = 0, hand = -1;
		std::vector<float> was[4];
		for (int i = 0; i <= 3600; i++) {
			const double t = i / 60.0;
			const Gevoel g{0.3 * std::sin(t * 0.7), 0.08 * std::sin(t * 2.1), 0.2 * std::sin(t * 0.4)};
			m.volg(1.0 / 60.0, houding, mal, soort == 1, 0.6 * std::sin(t * 6.283185307 / 10.0), kant, 4, g, 3);
			for (size_t w = 0; w < 4; w++) {
				const std::vector<float>& p = m.wie[w].lijf->punten();
				if (!was[w].empty()) for (size_t k = 0; k < p.size(); k++) sprong = std::fmax(sprong, std::fabs(p[k] - was[w][k]));
				was[w] = p;
			}
			// de hand aan de helmstok staat waar de stuurman hem wil hebben, wat zijn romp ook doet
			const std::vector<float>&wil = m.stuurman.stand(), &nu = m.wie[0].lijf->stand_nu();
			los = std::fmax(los, ver(palm(mal, wil, m.stuurman.hand()).data(), palm(mal, nu, m.stuurman.hand()).data()));
			const auto voor = m.wie[1].lijf->gezicht();
			const double hoek = std::atan2(voor[2], voor[0]);
			laagst = std::fmin(laagst, hoek);
			hoogst = std::fmax(hoogst, hoek);
			if (i > 0 && m.stuurman.hand() != hand) wissels++;
			hand = m.stuurman.hand();
			draai = std::fmax(draai, std::fabs(voor[1]));
		}
		kijk(sprong < 0.09, "niemand schokt, grootste stap per beeld in m", sprong);
		kijk(wissels == 12, "de stuurman wisselt van hand, twee keer per slag van tien tellen", wissels);
		kijk(los < 0.04, "zijn hand blijft aan de helmstok, hooguit zoveel m ernaast", los);
		kijk(hoogst - laagst > 0.6 && draai < 0.75, "de fokkenmaat kijkt om zich heen", hoogst - laagst, draai);
	}
	bool anders = true;
	for (int boot = 0; boot < 12; boot++) {
		std::set<int> wie;
		for (int i = 0; i < 4; i++) wie.insert(eigen::iemand(boot * 4 + i).wie);
		anders = anders && wie.size() == 4;
	}
	Bemanning b;
	b.volg(0.1, houding, mal, false, 0.0, 0, 4, {}, 3);
	for (int ik = 0; ik < eigen::MENSEN; ik++) {
		eigen::Zeiler z;
		z.wie = ik;
		z.gekozen = true;
		b.kleed(z);
		std::set<int> wie;
		for (const Opvarende& o : b.wie) wie.insert(o.kleren.wie);
		anders = anders && wie.size() == 4;
	}
	kijk(anders, "vier verschillende mensen in elke boot");
	return fouten;
}

}  // namespace vletspel
