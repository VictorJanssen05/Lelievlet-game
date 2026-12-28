// Tekent de schermen van de zeillessen en parkoersen als svg, om ze zonder Unreal te bekijken: lessen_svg <map van het spel> <map voor de svg's>
// Eerst sh unreal/zeilkern/spel/test.sh, dan: g++ -std=c++20 -O2 unreal/gereedschap/lessen_svg.cpp $(ls /tmp/zeilkern/spel/*.o | grep -v /test_) -o /tmp/lessen_svg
#include "../zeilkern/spel/lees_los.h"
#include "../zeilkern/spel/vlet_spel.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	if (argc < 3) return 2;
	const std::string spel = argv[1], uit = argv[2];
	VletSpel s;
	const std::string fout = s.laad([&](const char* n) { return lees_los(spel, n); });
	if (!fout.empty()) return 2;
	const auto teken = [&](const std::string& naam, bool controller = false) {
		std::FILE* f = std::fopen((uit + "/" + naam + ".svg").c_str(), "w");
		schrijf_svg(f, s.scherm(1920, 0.0, {}, controller, 1, 0));
		std::fclose(f);
	};
	const auto toets = [&](int op, int opzij, bool ok, bool terug = false) {
		SchermInvoer in;
		in.op = op;
		in.opzij = opzij;
		in.ok = ok;
		in.terug = terug;
		s.scherm(1920, 1.4, in, false, 1, 0);
	};
	const auto vaar = [&](double tijd) {
		for (int i = 0; i < tijd * 60 && !s.scherm_open(); i++) {
			s.verder(1.0 / 60.0, {});
			s.scherm(1920, 1.0 / 60.0, {}, false, 1, 0);
		}
	};
	s.zet_voortgang("W1-00=3 W1-01=2 W1-02=1");
	s.open_lessen();
	teken("lijst");
	toets(-1, 0, false);
	toets(0, 0, true);      // een les met uitleg, vragen en varen
	for (int i = 1; i < 80 && s.scherm_open(); i++) {      // Enter kiest steeds de knop om verder te gaan
		if (i < 6) teken("kaart" + std::to_string(i));
		toets(0, 0, true);
	}
	vaar(6);
	teken("varen", true);
	s.pauzeer_les();
	teken("pauze");
	toets(0, 0, true);
	std::string alles;      // alleen de vragenles over veiligheid staat nog open, daarna komt de uitslag
	for (const char* id : {"00", "01", "02", "03", "04", "05", "06", "07", "08", "09"}) alles += std::string("W1-") + id + "=2 ";
	s.zet_voortgang(alles);
	s.open_lessen();
	toets(0, 0, true);
	for (int i = 0; i < 80 && s.voortgang().find("W1-10") == std::string::npos; i++) toets(0, 0, true);
	s.scherm(1920, 3.0, {}, false, 1, 0);
	teken("uitslag");
	s.begin_les("W1-06", false);
	s.laat_voordoen();
	vaar(400);
	s.scherm(1920, 3.0, {}, false, 1, 0);
	teken("uitslag_parkoers");
	s.zet_voortgang("|T1-01=3/202.6 T1-02=1/402.1");
	toets(0, 0, false, true);      // terug naar de lijst, en de lessen uit
	toets(0, 0, false, true);
	s.open_parkoersen();
	teken("banen");
	toets(1, 0, false);
	toets(1, 0, false);
	toets(0, 0, true);
	teken("baan_uitleg");
	toets(0, 0, true);
	vaar(3);
	teken("baan_varen");
	s.pauzeer_les();
	teken("baan_pauze");
	s.begin_parkoers("R-DRIEHOEK", false);
	vaar(75);
	teken("race_varen");
	s.pauzeer_les();
	toets(1, 0, false);
	toets(1, 0, false);
	toets(0, 0, true);
	teken("race_uitleg");
	return 0;
}
