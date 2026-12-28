// "Doe het voor" in het echte spel: met drie scouts, de golven van de plas en de steiger van de les moet de robot elke les halen.
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_voordoen(VletSpel& s, const std::string& les) {
	constexpr double DT = 1.0 / 20.0;
	const double hooguit = les.find("EX") == std::string::npos ? 300.0 : 700.0;      // s
	for (int i = 0; i < 20; i++) s.verder(DT, {});
	if (!s.begin_les(les, true)) {
		std::printf("[FOUT] voordoen: les %s bestaat niet\n", les.c_str());
		return 1;
	}
	double t = 0.0;
	for (; t < hooguit && !s.scherm_open(); t += DT) {
		s.verder(DT, {});
		s.scherm(1920, DT, {}, false, 1, 0);
	}
	const bool goed = s.scherm_open();
	std::printf("%s voordoen: %s %s in %.0f s\n", goed ? "[GOED]" : "[FOUT]", les.c_str(), goed ? "gehaald" : "NIET gehaald", t);
	return goed ? 0 : 1;
}
