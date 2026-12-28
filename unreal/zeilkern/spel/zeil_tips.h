// Let op de boot tijdens het varen: een vlaag, te veel helling, de giek in het water, de boeg of de spiegel te diep, dwars wegdrijven, of klem
// liggen tegen een steiger, een paal of een andere boot (scripts/gameplay/vast_hulp.gd). Wie vrij zeilt en niet verder komt, hoort ook waarom:
// stil in de wind, zeilen die veel te los of te strak staan, of wrikken terwijl de wind te hard tegen is.
// Golven laten de boot steeds even bewegen. Daarom telt wat gemiddeld over een paar tellen gebeurt, en blijft een tip even staan.
#pragma once
#include "../bron/boat_physics.h"
#include "vlet_spel.h"

namespace vletspel {

/// Hoe hij vaart, alleen bij vrij zeilen; in een les zegt de instructeur dit (lessen/les_coach.cpp).
struct ZeilKoers {
	bool er = false;
	double rel = 90.0;           // graden van de boeg ten opzichte van de wind, met de klok mee (-180..180)
	double schoot = 0.5;         // grootschoot, 0 = strak
	bool wrikt = false;          // hij wrikt op ruim water, zonder sluis of lage brug in de buurt: dan kunnen de zeilen op
	bool ruimte = true;          // geen steiger in de buurt: daar laat je de zeilen met opzet los
};

class ZeilTips {
public:
	/// klem: zeg het als hij vastligt; niet in een parkoers, want daar kan aanleggen de opdracht zijn. vaart: de boot zeilt (niet vast, niet aan de sleep, niet op de helling); anders vergeet hij alles.
	void stap(const zeil::BoatPhysics& vlet, bool vaart, double vlaagsterkte, double dt, bool klem = false, const ZeilKoers& koers = {});
	ZeilTip nu() const { return tip; }
	bool vlaag() const { return in_vlaag; }

private:
	double helling = 0.0, stamp = 0.0, giek = 0.0, drift = 0.0, stil = 0.0, staat = 0.0;      // rad, graden, 0..1, 0..1, s stil tegen iets aan, en hoe lang deze tip er staat (s)
	double wind_t = 0.0, los_t = 0.0, strak_t = 0.0, wrik_t = 0.0;        // s stil in de wind, met zeilen die te los of te strak staan, en wrikkend tegen de wind in
	void kijk(const ZeilKoers& koers, double vaart, double dt);
	ZeilTip tip = ZeilTip::GEEN;
	bool in_vlaag = false;
};

}  // namespace vletspel
