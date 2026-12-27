// Tekent het scherm Instellingen als svg: instel_svg <map van het spel> <map voor de svg's> [breedte, 1920]
// Eerst sh unreal/zeilkern/spel/test.sh, dan: g++ -std=c++20 -O2 unreal/gereedschap/instel_svg.cpp $(ls /tmp/zeilkern/spel/*.o | grep -v /test_) -o /tmp/instel_svg
#include <cstdlib>

#include "../zeilkern/spel/instel_scherm.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const double breed = argc > 3 ? std::atof(argv[3]) : 1920.0;
	InstelScherm s;
	const auto teken = [&](const std::string& naam) {
		std::FILE* f = std::fopen((std::string(argv[2]) + "/" + naam + ".svg").c_str(), "w");
		schrijf_svg(f, s.beeld(breed, {}));
		std::fclose(f);
	};
	s.open();
	const auto klik = [&](const std::string& tekst) {
		SchermInvoer in;
		in.klik = true;
		for (const MeterDing& m : s.beeld(breed, {})) if (m.tekst == tekst) in.x = m.punten[0], in.y = m.punten[1] + 10.0;
		s.beeld(breed, in);
	};
	klik("Zwaard op en neer");
	teken("instel_vraag");
	SchermInvoer in;
	in.toets = "SpaceBar";
	s.beeld(breed, in);
	teken("instel_toetsen");
	klik("Altijd");
	teken("instel_altijd");
	for (const auto& [blad, naam] : {std::pair{InstelScherm::KIJKEN, "instel_kijken"}, {InstelScherm::GELUID, "instel_geluid"}, {InstelScherm::BEELD, "instel_beeld"}, {InstelScherm::BEGELEIDER, "instel_begeleider"}}) {
		s.open(blad);
		if (blad == InstelScherm::BEGELEIDER) zet_voorkeur(ONTWIKKEL, 1.0);      // dan staat de turbo er ook bij
		teken(naam);
	}
	return 0;
}
