// Tekent de meters als svg, om ze zonder Unreal te bekijken. In deze map: g++ -std=c++20 meters_svg.cpp ../zeilkern/spel/meterbeeld.cpp -o /tmp/meters && /tmp/meters 0 > /tmp/meters.svg
#include <cstdio>
#include <cstdlib>

#include "../zeilkern/spel/meterbeeld.h"

using namespace vletspel;

int main(int argc, char** argv) {
	Meters m;
	MeterVraag v;
	v.fps = 61;
	m.vaart_kn = 4.2; m.windkracht = 4; m.wind_hoek = 70; m.giek = -0.45; m.fok_z = -0.7; m.grootschoot = 0.3; m.fokkenschoot = 0.4;
	if (argc > 1 && std::atoi(argv[1]) == 1) {      // van alles aan de hand, en de uitleg open
		m.vaart_kn = 0.8; m.wind_hoek = -25; m.giek = 0.1; m.fok_z = -0.6; m.fok_bak = true; m.water_kg = 40; m.aan_de_grond = true;
		v.uitleg = v.controller = true; m.kan_vast = 1; v.bericht = "Windkracht 5";
	}
	std::printf("<svg xmlns='http://www.w3.org/2000/svg' width='1920' height='1080' font-family='Fredoka'><rect width='1920' height='1080' fill='#5a7f8c'/>\n");
	for (const MeterDing& d : meterbeeld(m, v)) {
		char k[80];
		std::snprintf(k, sizeof k, "#%06x' OPACITY='%.2f", d.kleur >> 8, (d.kleur & 255) / 255.0);
		std::string kleur = k, stijl = kleur;
		const size_t o = stijl.find("OPACITY");
		if (d.soort == MeterDing::LIJN) stijl.replace(o, 7, "stroke-opacity");
		else stijl.replace(o, 7, "fill-opacity");
		if (d.soort == MeterDing::VAK) {
			std::printf("<rect x='%g' y='%g' width='%g' height='%g' rx='%g' fill='%s'/>\n", d.punten[0], d.punten[1], d.punten[2], d.punten[3], d.maat, stijl.c_str());
		} else if (d.soort == MeterDing::TEKST) {
			std::printf("<text x='%g' y='%g' font-size='%g' text-anchor='%s' fill='%s'>%s</text>\n", d.punten[0], d.punten[1] + d.maat * 0.97, d.maat, d.uitlijnen < 0 ? "start" : d.uitlijnen > 0 ? "end" : "middle", stijl.c_str(), d.tekst.c_str());
		} else {
			std::printf(d.soort == MeterDing::VLAK ? "<polygon points='" : "<polyline points='");
			for (size_t i = 0; i + 1 < d.punten.size(); i += 2) std::printf("%g,%g ", d.punten[i], d.punten[i + 1]);
			if (d.soort == MeterDing::VLAK) std::printf("' fill='%s'/>\n", stijl.c_str());
			else std::printf("' fill='none' stroke-width='%g' stroke='%s'/>\n", d.maat, stijl.c_str());
		}
	}
	std::printf("</svg>\n");
	return 0;
}
