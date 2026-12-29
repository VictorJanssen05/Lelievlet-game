// Tekent het actiewiel of de knoppenkaart van de controller als svg, om ze zonder Unreal te bekijken. In deze map:
// g++ -std=c++20 pad_svg.cpp $(ls ../zeilkern/*/*.cpp | grep -v test_) -o /tmp/pad && /tmp/pad 1 3 > /tmp/wiel.svg
// Eerste getal: 0 zeilen, 1 trim, 2 camera en wind, 3 RIB, 4 Thor, 5 kaart zeilen, 6 kaart RIB, 7 kaart Thor, 8 kaart lopen, 9 uitleg en meten, 10 Avontuur, 11 haar landvasten, 12 zeilen met Tab en de muis. Tweede: het aangewezen vak.
#include <cmath>
#include <cstdlib>

#include "../zeilkern/spel/pad.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	const int wat = argc > 1 ? std::atoi(argv[1]) : 0, vak = argc > 2 ? std::atoi(argv[2]) : 1;
	if (argc > 3) zet_pad_soort(argv[3]);
	Meters m;
	m.grootzeil_op = m.fok_op = m.heeft_stormfok = true;
	m.rif = 1;
	m.rif_max = 6;
	m.zwaard = 1.0;
	m.piekeval = 0.6;
	m.windkracht = 4.0;
	m.sluis_knop = wat == 0;
	if (wat == 3 || wat == 6) m.motorboot = "RIB", m.motor_soort = "rib";
	if (wat == 4 || wat == 7) m.motorboot = "Thor", m.motor_soort = "thor";
	if (wat == 10 || wat == 11) m.motorboot = "Avontuur", m.motor_soort = "avontuur", m.landvasten = "koplijn", m.landvast_vast[0] = m.op_schip = true;
	m.te_voet = wat == 8;
	Pad pad;
	PadStand nu;
	Invoer in;
	PadUit uit;
	const auto beeld = [&] { pad.volg(0.1, nu, m, "volgen", in, uit); };
	if (wat == 12) {
		WielMuis w;
		w.neer = true;
		for (int i = 0; i < 4; i++) pad.met_toets(0.1, w, m, "volgen", in, uit);
		const double h = 6.283185307179586 * vak / static_cast<double>(pad.bladen()[0].knoppen.size());
		w.dx = 400.0 * std::sin(h);
		w.dy = -400.0 * std::cos(h);
		pad.beeld(1920.0, 960.0, 540.0, m);
		pad.met_toets(0.1, w, m, "volgen", in, uit);
	} else if (wat >= 5 && wat < 9) {
		nu.knop[PAD_VIEW] = true;
		beeld();
	} else {
		nu.knop[PAD_L3] = true;
		for (int i = 0; i < 4; i++) beeld();
		for (int i = 0; i < (wat == 9 ? 3 : wat == 11 ? 1 : wat < 3 ? wat : 0); i++) {
			nu.knop[PAD_RB] = true;
			beeld();
			nu.knop[PAD_RB] = false;
			beeld();
		}
		const double h = 6.283185307 * vak / static_cast<double>(pad.bladen()[static_cast<size_t>(pad.blad())].knoppen.size());
		nu.rx = std::sin(h);
		nu.ry = std::cos(h);
		beeld();
	}
	schrijf_svg(stdout, pad.beeld(1920.0, 960.0, 560.0, m));
	return 0;
}
