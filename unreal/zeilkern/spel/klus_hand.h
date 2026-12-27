// Je handen bij het klussen (scripts/gameplay/klus_handen.gd): rechts gaat het gereedschap naar de plek waar je werkt, links houdt de pot of de emmer.
// Assen van een hand: -z is naar de vingers, +y de rug van de hand.
#pragma once
#include "klus_beeld.h"
#include "stand3.h"

namespace vletspel {

class KlusHand {
public:
	/// Waar je werkt, op de kaart; langs: de slag van je hand.
	struct Doel { bool er = false; Vector3 punt, normaal, langs; uint32_t stof = 0xFFFFFF; };
	double doop_t = 0.0;                     // s, boven 0 zit de kwast of de spons in de pot
	double fase = 0.0;                       // van de slag

	void neem(int spul);
	void doop();
	/// Een beeld verder. bezig: je houdt de knop vast en het werkt; loopt: 0..1.
	void verder(double dt, const Stand3& cam, const Doel& doel, bool bezig, double loopt);
	void maak(KlusBeeld& uit) const;

private:
	struct Korrel { Vector3 plek, snel; double oud = 0.0; };
	int id = eigen::NIETS_VAST;
	double t = 0.0, pak_t = 0.0, korrel_t = 0.0;
	bool eerste = true, vlam = false;
	uint32_t zaad = 7, stof_kleur = 0xFFFFFF;
	Stand3 rechts, links, arm_r, arm_l;
	std::vector<Korrel> korrels;

	eigen::SpulSoort soort() const { return eigen::spul_soort(id); }
	bool twee_handen() const { return soort() == eigen::SOP || soort() == eigen::SPONS || soort() == eigen::VERF; }
	double los();
	void stuif(double dt, bool aan, const Doel& doel);
};

}  // namespace vletspel
