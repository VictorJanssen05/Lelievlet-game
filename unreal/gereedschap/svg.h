// Zet een tekenlijst om in svg, zodat je hem zonder Unreal kunt bekijken. De plaatjes komen uit Bron/menu.
#pragma once
#include <cstdio>
#include <string>
#include <vector>

#include "../zeilkern/spel/tekenlijst.h"

inline void schrijf_svg(std::FILE* f, const std::vector<vletspel::MeterDing>& lijst) {
	using vletspel::MeterDing;
	std::fprintf(f, "<svg xmlns='http://www.w3.org/2000/svg' xmlns:xlink='http://www.w3.org/1999/xlink' width='1920' height='1080' font-family='Fredoka'><rect width='1920' height='1080' fill='#5a7f8c'/>\n");
	for (const MeterDing& d : lijst) {
		char k[80];
		std::snprintf(k, sizeof k, "#%06x' OPACITY='%.2f", d.kleur >> 8, (d.kleur & 255) / 255.0);
		std::string kleur = k, stijl = kleur;
		const size_t o = stijl.find("OPACITY");
		if (d.soort == MeterDing::LIJN) stijl.replace(o, 7, "stroke-opacity");
		else stijl.replace(o, 7, "fill-opacity");
		if (d.soort == MeterDing::VAK) {
			std::fprintf(f, "<rect x='%g' y='%g' width='%g' height='%g' rx='%g' fill='%s'/>\n", d.punten[0], d.punten[1], d.punten[2], d.punten[3], d.maat, stijl.c_str());
		} else if (d.soort == MeterDing::TEKST) {
			std::fprintf(f, "<text x='%g' y='%g' font-size='%g' text-anchor='%s' fill='%s'>%s</text>\n", d.punten[0], d.punten[1] + d.maat * 0.97, d.maat, d.uitlijnen < 0 ? "start" : d.uitlijnen > 0 ? "end" : "middle", stijl.c_str(), d.tekst.c_str());
		} else if (d.soort == MeterDing::STROOK) {      // heen langs de ene rand, terug langs de andere
			std::fprintf(f, "<polygon points='");
			for (size_t i = 0; i + 1 < d.punten.size(); i += 4) std::fprintf(f, "%g,%g ", d.punten[i], d.punten[i + 1]);
			for (size_t i = d.punten.size() / 4; i-- > 0;) std::fprintf(f, "%g,%g ", d.punten[i * 4 + 2], d.punten[i * 4 + 3]);
			std::fprintf(f, "' fill='%s'/>\n", stijl.c_str());
		} else if (d.soort == MeterDing::VAKKEN) {
			for (size_t i = 0; i < d.kleuren.size(); i++) {
				const float* p = &d.punten[i * 4];
				std::fprintf(f, "<rect x='%g' y='%g' width='%g' height='%g' fill='#%08x' shape-rendering='crispEdges'/>\n", p[0], p[1], p[2] - p[0], p[3] - p[1], d.kleuren[i]);
			}
		} else if (d.soort == MeterDing::PLAATJE) {
			std::fprintf(f, "<image x='%g' y='%g' width='%g' height='%g' data-naam='%s'/>\n", d.punten[0], d.punten[1], d.punten[2], d.punten[3], d.tekst.c_str());
		} else {
			std::fprintf(f, d.soort == MeterDing::VLAK ? "<polygon points='" : "<polyline points='");
			for (size_t i = 0; i + 1 < d.punten.size(); i += 2) std::fprintf(f, "%g,%g ", d.punten[i], d.punten[i + 1]);
			if (d.soort == MeterDing::VLAK) std::fprintf(f, "' fill='%s'/>\n", stijl.c_str());
			else std::fprintf(f, "' fill='none' stroke-width='%g' stroke='%s'/>\n", d.maat, stijl.c_str());
		}
	}
	std::fprintf(f, "</svg>\n");
}
