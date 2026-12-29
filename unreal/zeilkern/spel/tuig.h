// Een zeilboot zoals het spel hem kent: zijn maten, losse delen en zeildoek, en hoe hij er na een rekenstap bij staat.
#pragma once
#include "../boten/omleiding.h"
#include "../boten/zeilen.h"
#include "../bron/boat_physics.h"
#include "stand3.h"
#include "vlet_spel.h"

namespace vletspel {

using namespace zeil;

constexpr double STAP = 1.0 / 60.0;
constexpr int DOEK_NU = 18, DOEK_NV = 32;      // vakken van het zeildoek in beeld, langs het onderlijk en langs de mast

/// Alles wat je ziet na één rekenstap.
struct Beeld {
	Houding boot, deel[DELEN];
	std::vector<Houding> lijnen, leuvers;
	Touw schoot[2];          // van het blok naar de hand en dan op de vloer: grootschoot en fokkenschoot (vlet_schoot.cpp)
	Zeil zeil[2];
	Houding fokpak;          // het pakketje van de gestreken fok
	double tijd = 0.0, roer = 0.0;      // roer: -1..1
	int kant = 1, aan_boord = 3;        // waar de bemanning zit (0 bakboord, 1 stuurboord), en met z'n hoevelen
};

struct Lijn {
	int van, naar;      // 0 romp, 1 giek, 2 gaffel
	Vector3 a, b;
	double r;
};

/// Een lijn van de boot naar de steiger of een paal.
struct Landvast {
	Vector3 oog, wal;      // in de boot, en op de kaart
	double lang = 0.0;
	double vlak = 0.0;     // m, in de sluis: zo ver mag het oog opzij van de bolder; de bemanning viert en haalt in zoals het water loopt
	Vector3 bolder;        // in de sluis: achter de rand van de kade, daar loopt de lijn van wal naartoe
	double hand = 0.0;     // m, in de sluis: voor welke hoogte van de kade boven het oog de lijn nu lang genoeg is (sluis_lijnen.cpp)
	boten::Omleiding om{};  // de palen waar hij onderweg omheen ligt
};

/// Wat er per soort zeilboot anders is: de maten, de losse delen, het zeildoek en de stuurman (vlet_boot.cpp).
struct Tuig {
	Variant maten;                  // data/vlet_physics.json of data/schouw_physics.json
	ModelData model;
	double half_lang = 2.75, half_breed = 0.90;      // m, de romp als je ernaast zwemt
	Vector3 boeg{2.72, 0.66, 0.0}, hek_oog{-2.35, 0.48, 0.0};      // waar de landvasten aan de boot zitten
	std::vector<Lijn> lijnen;
	Vector3 giek, roer, roer_as, zwaard, zwaard_bb, vaan;
	double gaffel_y = 0.0, gaffel_hoek = 0.0;
	int nu = 14, nv = 12;
	ZeilVorm vorm[2];
	RompVak vak;
	/// Maten van gehesen zeilen, voor de boten van anderen (vlet_anderen.cpp).
	struct Doekmaat {
		SailCloth groot;
		Vector3 fok_hals;
		struct Fok { Vector3 top; double voet = 0.0, op = 0.0; } fok[2];      // gewoon en stormfok; voet 0: nog niet gemeten
		double roer_max = 0.0;
	} maat;
	void lees(const Variant& d);
	void verfijn(int fijn_u, int fijn_v);      // vlet_doek.cpp
	void leg_driehoeken();
};

}  // namespace vletspel
