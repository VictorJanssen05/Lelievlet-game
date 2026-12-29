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
	const char* motorboten[6];   // waaruit je kiest, volgorde van motorboot_beeld.json (test_startplek); wat over is, is leeg
};
constexpr Gebied GEBIEDEN[] = {
	{"", "plas.json", "Kralingse_Plas", &boten::DE_PLAS, false, "Lelievlet op de Kralingse Plas", "laad_plas.jpg", "laadfilm", {"RIB", "Baldur", "Thor", "Avontuur", "Jeugdbestuur", "Aphrodite"}},
	{"harderhaven", "kaart.json", "Harderhaven", &boten::DE_ZEILSCHOOL, true, "Lelievlet in Harderhaven", "laad_harderhaven.jpg", "", {"RIB", "Baldur", "Whaly", "Animal"}},
};

struct Startplek {
	const char* naam;            // in het startmenu
	int gebied;                  // welke van GEBIEDEN
	double x, z, koers;          // m op de kaart, graden
	enum Soort { RUIM, WATER, STEIGER } soort = RUIM;      // ruim: genoeg open water om achter het menu rond te varen; steiger: je begint daar aan wal, naast je boot
};
constexpr Startplek STARTPLEKKEN[] = {
	{"Kralingse Plas", 0, -283.0, -351.0, 73.0},      // de eerste van een gebied is ruim
	{"Maasgroep 18", 0, -505.0, -48.0, 270.0, Startplek::STEIGER},
	{"Voor de sluis", 0, -700.0, 154.0, 272.0, Startplek::WATER},
	{"Boezem", 0, -1094.0, -140.0, 323.0, Startplek::WATER},
	{"Schie", 0, -3900.0, -134.0, 239.0, Startplek::WATER},
	{"Coolhaven", 0, -3900.0, 2937.0, 100.0, Startplek::WATER},
	{"Harderhaven", 1, -150.0, -260.0, 73.0},
	{"Zeilschool Harderhaven", 1, -312.0, -410.0, 73.0, Startplek::STEIGER},
	{"Harderbrug", 1, -540.0, 130.0, 230.0, Startplek::WATER},
};
constexpr int PLEK_MAASGROEP = 1, PLEK_HARDERHAVEN = 6;

constexpr int aantal_motorboten(const Gebied& g) {
	int n = 0;
	for (const char* m : g.motorboten) n += m ? 1 : 0;
	return n;
}

/// Waar dit bestand voor dit gebied staat, zoals VletSpel::laad het vraagt.
inline std::string gebied_pad(const Gebied& g, const std::string& naam) {
	if (naam == "plas.json") return std::string(g.map) + (*g.map ? "/" : "") + g.kaart;
	const bool eigen = naam == "scene.json" || naam == "loopkaart.bin" || naam == "groeikaart.bin" || naam == "graskaart.bin" || naam == "motorboot_beeld.json";
	return *g.map && eigen ? std::string(g.map) + "/" + naam : naam;
}

}  // namespace vletspel
