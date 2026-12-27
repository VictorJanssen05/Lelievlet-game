// Let op de boot tijdens het varen: een vlaag, te veel helling, de giek in het water, de boeg of de spiegel te diep, dwars wegdrijven, of klem
// liggen tegen een steiger, een paal of een andere boot (scripts/gameplay/vast_hulp.gd).
// Golven laten de boot steeds even bewegen. Daarom telt wat gemiddeld over een paar tellen gebeurt, en blijft een tip even staan.
#pragma once
#include "../bron/boat_physics.h"
#include "vlet_spel.h"

namespace vletspel {

class ZeilTips {
public:
	/// klem: zeg het als hij vastligt; niet in een parkoers, want daar kan aanleggen de opdracht zijn. vaart: de boot zeilt (niet vast, niet aan de sleep, niet op de helling); anders vergeet hij alles.
	void stap(const zeil::BoatPhysics& vlet, bool vaart, double vlaagsterkte, double dt, bool klem = false);
	ZeilTip nu() const { return tip; }
	bool vlaag() const { return in_vlaag; }

private:
	double helling = 0.0, stamp = 0.0, giek = 0.0, drift = 0.0, stil = 0.0, staat = 0.0;      // rad, graden, 0..1, 0..1, s stil tegen iets aan, en hoe lang deze tip er staat (s)
	ZeilTip tip = ZeilTip::GEEN;
	bool in_vlaag = false;
};

}  // namespace vletspel
