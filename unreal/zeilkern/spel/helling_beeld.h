// Wat Unreal tekent van de botenhelling en de botenloods: de kar, de schuifdeuren, de bokken, de vloernummers en het touw. Zonder iets uit de zeilkern.
#pragma once
#include <string>
#include <vector>

#include "beeld.h"

namespace vletspel {

/// Een regel boven in beeld: welke toets hier wat doet.
struct KnopTip {
	std::string wat;                 // "Schuifdeuren openen"
	int actie = 0;                   // Actie in toetsen.h
	std::string pad;                 // de knop op een Xbox-controller
};

/// Alles in de assen van de kaart. Modellen: loods_kar, loods_wiel, loods_deur_l en _r, loods_bok, loods_plek_1 tot en met _3 (en _doel in het geel).
struct HellingBeeld {
	static constexpr int PLEKKEN = 3;
	bool er = false;                 // alleen op de plas
	bool bezig = false;              // je hebt het touw of de kar vast
	Houding kar, wiel[4], deur[2];
	Houding bok[PLEKKEN];            // te zien als er een boot op staat
	Houding nummer[PLEKKEN];         // te zien als de plek vrij is
	int doel = -1;                   // naar deze plek kun je hem nu duwen: het nummer is geel
	std::vector<Houding> touw;       // zelfde model als lijnen()
	int kijk = 0;                    // gaat omhoog als de camera hier moet gaan staan
	double kijk_richting = 0.0, kijk_hoogte = 0.22, kijk_afstand = 5.5;      // rad en m, zoals KijkRichting in VletCamera.cpp
};

}  // namespace vletspel
