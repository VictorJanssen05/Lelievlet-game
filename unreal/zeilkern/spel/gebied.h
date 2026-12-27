// De vaargebieden (scripts/core/kaart.gd) en de plekken waar je kunt beginnen. Een nieuw gebied: hier een regel, een kaart in data/,
// de uitvoer van gereedschap/export.gd --kaart=... in Bron/<map>, en een level in Content/Python/plas_bouw.py.
#pragma once
#include <string>

#include "../boten/vloot.h"

namespace vletspel {

struct Gebied {
	const char* map;             // map in Bron en data met wat hier anders is dan op de plas; leeg is de plas zelf
	const char* kaart;           // oever en diepte
	const char* level;           // naam van het level in Unreal
	const boten::Vloot* vloot;
	bool pontons;                // de oefenpontons van de zeilschool
	const char* laadtitel;       // op het laadscherm (VletLaadscherm.cpp)
	const char* laadfoto;        // in Bron/menu, als er geen film is
	const char* laadfilm;        // in Content/Movies, zonder .mp4; leeg is geen film
};
constexpr Gebied GEBIEDEN[] = {
	{"", "plas.json", "Kralingse_Plas", &boten::DE_PLAS, false, "Lelievlet op de Kralingse Plas", "laad_plas.jpg", "laadfilm"},
	{"harderhaven", "kaart.json", "Harderhaven", &boten::DE_ZEILSCHOOL, true, "Lelievlet in Harderhaven", "laad_harderhaven.jpg", ""},
};

struct Startplek {
	const char* naam;            // in het startmenu
	int gebied;                  // welke van GEBIEDEN
	double x, z, koers;          // m op de kaart, graden
};
constexpr Startplek STARTPLEKKEN[] = {
	{"Kralingse Plas", 0, -283.0, -351.0, 73.0},
	{"Maasgroep 18", 0, -505.0, -48.0, 270.0},
	{"Harderhaven", 1, -150.0, -260.0, 73.0},
};

/// Waar dit bestand voor dit gebied staat, zoals VletSpel::laad het vraagt.
inline std::string gebied_pad(const Gebied& g, const std::string& naam) {
	if (naam == "plas.json") return std::string(g.map) + (*g.map ? "/" : "") + g.kaart;
	const bool eigen = naam == "scene.json" || naam == "loopkaart.bin" || naam == "groeikaart.bin" || naam == "graskaart.bin" || naam == "motorboot_beeld.json";
	return *g.map && eigen ? std::string(g.map) + "/" + naam : naam;
}

}  // namespace vletspel
