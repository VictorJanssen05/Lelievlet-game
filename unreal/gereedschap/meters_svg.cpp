// Tekent de meters als svg, om ze zonder Unreal te bekijken. In deze map: g++ -std=c++20 meters_svg.cpp ../zeilkern/spel/meterbeeld.cpp ../zeilkern/spel/tekenlijst.cpp -o /tmp/meters && /tmp/meters 0 > /tmp/meters.svg
#include <cstdlib>

#include "../zeilkern/spel/meterbeeld.h"
#include "../zeilkern/spel/pad_namen.h"
#include "svg.h"

using namespace vletspel;

int main(int argc, char** argv) {
	Meters m;
	MeterVraag v;
	v.fps = 61;
	m.vaart_kn = 4.2; m.windkracht = 4; m.wind_hoek = 70; m.giek = -0.45; m.fok_z = -0.7; m.grootschoot = 0.3; m.fokkenschoot = 0.4;
	if (argc > 1 && std::atoi(argv[1]) == 2) {      // aan wal naast de boot
		m.te_voet = m.kan_in = true;
		v.uitleg = true;
		v.bericht = "Je boot ligt nog los!";
	}
	if (argc > 1 && std::atoi(argv[1]) == 1) {      // van alles aan de hand, en de uitleg open
		m.vaart_kn = 0.8; m.wind_hoek = -25; m.giek = 0.1; m.fok_z = -0.6; m.fok_bak = true; m.water_kg = 40; m.aan_de_grond = true;
		v.uitleg = v.controller = true; m.kan_vast = 1; v.bericht = "Windkracht 5";
	}
	if (argc > 1 && std::atoi(argv[1]) == 3) {      // de Avontuur, met twee landvasten vast
		m.motorboot = "Avontuur"; m.motor_soort = "avontuur"; m.vaart_ms = 1.2; m.gas = 0.4; m.toeren = 1183; m.motor_roer = 0.63;
		m.landvasten = "voorspring (strak), achterspring"; m.op_schip = m.kan_uit = true;
		v.uitleg = true; v.bericht = "Koplijn los";
	}
	if (argc > 1 && std::atoi(argv[1]) == 5) {      // in de sluis, met van alles tegelijk
		m.vaart_kn = 0.1; m.fok_bak = m.aan_de_grond = m.kan_uit = m.sluis_knop = true; m.water_kg = 8; m.vast = 1;
		m.sluis = "Laat de sluis werken"; m.brug = "Lage brug. De mast gaat zo plat";
	}
	if (argc > 1 && std::atoi(argv[1]) == 4) {      // hard zeilen: een vlaag, te veel helling, gereefd en het zwaard op
		m.windkracht = 6; m.vlaag = true; m.zeiltip = ZeilTip::HELLING; m.zwaard = 0.0; m.stormfok = true; m.grootzeil_op = false;
		v.uitleg = true;
	}
	if (argc > 1 && std::atoi(argv[1]) == 6) {      // bij een steiger, met een PlayStation-controller
		zet_pad_soort("DualSense"); v.controller = true; m.kan_vast = 1; v.fps = 0;
	}
	if (argc > 1 && std::atoi(argv[1]) == 7) {      // vast aan de steiger
		zet_pad_soort("DualSense"); v.controller = true; m.vast = 1; m.kan_uit = true; m.vaart_kn = 0.0; v.fps = 0;
	}
	if (argc > 1 && std::atoi(argv[1]) == 8) {      // de Thor, met het roer naar bakboord
		m.motorboot = "Thor"; m.motor_soort = "thor"; m.neutraal = argc > 3; m.vaart_ms = argc > 2 ? std::atof(argv[2]) : 2.2; m.gas = argc > 3 ? 0.0 : 0.5; m.motor_roer = -0.4; v.fps = 0;
	}
	schrijf_svg(stdout, meterbeeld(m, v));
	return 0;
}
