// De stuurman beweegt mee met de helmstok: mengt de houdingen uit Bron/stuurman.bin (gereedschap/export/stuurman.gd).
#pragma once
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace vletspel {

class Stuurman {
public:
	struct Deel {
		std::string materiaal;
		int punten = 0, hoeken = 0;
	};
	struct Kant {
		std::vector<double> roer;      // oplopend van -1 tot 1; op de plek waar hij van hand wisselt staan er twee vlak na elkaar
		std::vector<int> hand;         // 0 links, 1 rechts aan de helmstok
	};

	std::vector<Deel> delen;
	std::vector<Kant> kanten;          // bakboord, stuurboord
	double per_meter = 8000.0;

	/// Eerst delen, kanten en per_meter invullen, dan dit. false als de lengte niet klopt.
	bool lees(const std::string& bin);
	/// Elk beeld. kant: 0 bakboord, 1 stuurboord. Geeft true als hij veranderd is.
	bool volg(double dt, double roer, int kant);

	const std::vector<float>& punten() const { return plek; }          // x, y, z per punt, in de assen van de boot
	const std::vector<float>& normalen() const { return normaal; }
	const std::vector<float>& uv() const { return plaatje; }
	const std::vector<int32_t>& driehoeken() const { return hoeken; }  // per deel geteld vanaf 0, volgorde zoals Godot
	/// Waar hij met zijn vrije hand de schoot vasthoudt.
	const float* vrije_hand() const { return &plek[static_cast<size_t>(aantal) * 3]; }
	int hand() const { return nu_hand; }

private:
	struct Vorm {
		std::vector<int16_t> plek;
		std::vector<int8_t> normaal;
	};
	int aantal = 0;
	std::shared_ptr<const std::vector<std::vector<Vorm>>> vormen;      // gedeeld door iedereen die in zo'n boot stuurt
	std::vector<float> plek, normaal, plaatje, rest;      // rest: wat er na het wisselen van hand nog van de oude houding over is
	std::vector<int32_t> hoeken;
	double vorig_roer = 9.0, over = 0.0;
	int nu_kant = -1, nu_hand = -1;
};

}  // namespace vletspel
