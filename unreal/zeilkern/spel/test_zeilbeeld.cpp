// Zeilen op de Aphrodite in het spel: de knop, de bewegende delen, het doek en het lopend want.
//   test_zeilbeeld <map van het spel>
#include <cmath>
#include <cstdio>

#include "lees_los.h"
#include "vlet_spel.h"
#include "zeilbeeld.h"

using namespace vletspel;

namespace {
int fouten = 0;
void kijk(bool goed, const char* wat, double a, double b = 0.0) {
	if (!goed) fouten++;
	std::printf("%s %s (%.2f, %.2f)\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
}
double hoogst(const ZeilDoek& d) {
	double y = -9.0;
	for (const Punt& p : d.punten) y = std::fmax(y, p.y);
	return y;
}
}  // namespace

int main(int argc, char** argv) {
	if (argc < 2) return 2;
	VletSpel s;
	const std::string fout = s.laad([&](const std::string& naam) { return lees_los(argv[1], naam); });
	if (!fout.empty()) return std::printf("[FOUT] laden: %s\n", fout.c_str()), 1;
	int nr = -1;
	for (size_t i = 0; i < s.motorboten().size(); i++) if (s.motorboten()[i].sleutel == "aphrodite") nr = static_cast<int>(i);
	if (nr < 0) return 1;
	const MotorBeeld& m = s.motorboten()[static_cast<size_t>(nr)];
	const auto deel = [&](const char* naam) -> const Houding& {
		for (const MotorBeeld::Deel& d : m.delen) if (d.model == std::string("aphrodite_") + naam) return d.stand;
		static const Houding niets;
		return niets;
	};
	s.neem_motorboot(nr);
	Invoer niets, hijs, gas;
	hijs.hijs_groot = true;
	gas.gas = 1.0;
	const auto wacht = [&](double t, const Invoer& in) { for (int i = 0; i < static_cast<int>(t * 60.0); i++) s.verder(1.0 / 60.0, in); };
	wacht(1.0, niets);
	kijk(m.doeken.size() == 3 && !m.doeken[0].zichtbaar && deel("groot_doek").zichtbaar && deel("fok_doek").zichtbaar && !deel("stagen").zichtbaar, "op de motor liggen de zeilen opgedoekt en staat de boegspriet omhoog", static_cast<double>(m.doeken.size()));
	const double gaffel = deel("gaffel").plek.y;
	const size_t touwen = m.touwen.size();
	s.verder(1.0 / 60.0, hijs);
	wacht(20.0, niets);
	const double half = hoogst(m.doeken[0]);
	kijk(m.doeken[0].zichtbaar && !m.doeken[1].zichtbaar && !deel("groot_doek").zichtbaar && deel("stagen").zichtbaar, "eerst de boegspriet omlaag en het grootzeil, hoogste punt in m", half);
	wacht(32.0, niets);
	const double top = hoogst(m.doeken[0]);
	kijk(m.doeken[1].zichtbaar && m.doeken[2].zichtbaar && top > half + 1.0 && top > 7.0 && top < 9.5, "alles staat, hoogste punt in m, en van de kluiver", top, hoogst(m.doeken[2]));
	kijk(deel("gaffel").plek.y - gaffel > 5.0, "de gaffel ging mee omhoog, m", deel("gaffel").plek.y - gaffel);
	kijk(m.touwen.size() >= touwen, "schoten en vallen getekend, aantal lijnen", static_cast<double>(m.touwen.size()), static_cast<double>(touwen));
	bool heel = true;
	for (const ZeilDoek& d : m.doeken) for (const Punt& n : d.normalen) heel = heel && std::fabs(std::sqrt(n.x * n.x + n.y * n.y + n.z * n.z) - 1.0) < 1e-3;
	kijk(heel, "elke normaal is 1 lang", 1.0);
	kijk(s.meters().kan_zeilen && s.meters().zeilt, "de meters weten het", 1.0);
	s.verder(1.0 / 60.0, hijs);
	wacht(52.0, niets);
	kijk(!m.doeken[0].zichtbaar && deel("groot_doek").zichtbaar && std::fabs(deel("gaffel").plek.y - gaffel) < 0.05, "en weer gestreken", deel("gaffel").plek.y - gaffel);
	// een andere boot doet er niets mee
	s.neem_motorboot(0);
	s.verder(1.0 / 60.0, hijs);
	wacht(1.0, niets);
	kijk(!s.meters().kan_zeilen && !s.meters().zeilt, "op de RIB is er geen zeil", 0.0);
	std::printf("%d fout\n", fouten);
	return fouten ? 1 : 0;
}
