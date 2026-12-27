// Tekent het oefenen bij de pontons als svg: ponton_svg <map van het spel> <map voor de svg's> [breedte, 1920]
// Eerst sh unreal/zeilkern/spel/test.sh, dan: g++ -std=c++20 -O2 unreal/gereedschap/ponton_svg.cpp $(ls /tmp/zeilkern/spel/*.o | grep -v /test_) -o /tmp/ponton_svg
#include <cstdlib>

#include "../zeilkern/spel/lees_los.h"
#include "../zeilkern/spel/meterbeeld.h"
#include "../zeilkern/spel/vlet_spel.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const double breed = argc > 3 ? std::atof(argv[3]) : 1920.0;
	VletSpel s;
	if (!s.laad([&](const char* n) { return lees_los(argv[1], n); }, 1).empty()) return 1;
	const auto teken = [&](const std::string& naam) {
		std::FILE* f = std::fopen((std::string(argv[2]) + "/" + naam + ".svg").c_str(), "w");
		std::vector<MeterDing> uit;
		if (!s.scherm_open()) {
			MeterVraag v;
			v.breed = breed;
			v.les = s.lessen_open();
			uit = meterbeeld(s.meters(), v);
		}
		for (const MeterDing& m : s.scherm(breed, 0.0, {}, false, 1.0, 0.0)) uit.push_back(m);
		schrijf_svg(f, uit);
		std::fclose(f);
	};
	const auto draai = [&](double tijd) { for (double t = 0.0; t < tijd; t += 0.02) s.verder(0.02, {}), s.scherm(breed, 0.02, {}, false, 1.0, 0.0); };
	const Punt p = s.pontons()[0].plek;
	s.zet_start(p.x + 25.0, p.z + 15.0, 300.0);
	draai(1.0);
	teken("ponton_1_dichtbij");
	s.open_oefenen();
	draai(0.1);
	teken("ponton_2_kiezen");
	SchermInvoer in;
	in.op = 3;
	s.scherm(breed, 0.02, in, false, 1.0, 0.0);
	teken("ponton_3_andere");
	s.begin_oefening(0, "hogerwal", true);
	draai(15.0);
	teken("ponton_4_oefenen");
	draai(170.0);
	teken("ponton_5_later");
	return 0;
}
