// Iemand van de bemanning die de hendel van het zwaard vastpakt als het zwaard op of neer gaat, en daarna weer gewoon gaat zitten.
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"

namespace vletspel {

class Zwaardhand {
public:
	int wie = 1;      // van de bemanning
	/// Een beeld verder. stand: van het zwaard, 0..1; mag: is hij vrij? hendel: het eind daarvan, in de assen van de boot.
	void volg(double dt, double stand, bool mag, const std::array<double, 3>& hendel);
	bool bezig() const { return klaar > 0.0; }
	/// zat: hoe hij anders zou zitten. dicht: houdingen waarin zijn linker- en zijn rechterhand dicht zijn. Geeft hoe hij nu zit.
	std::vector<float> pak(Lijf& lijf, const std::vector<float>& zat, const std::array<const std::vector<float>*, 2>& dicht);
	/// Met welke hand: 0 links, 1 rechts.
	int hand() const { return met; }

private:
	double klaar = 0.0, nog = 0.0, was = -1.0;      // klaar 0..1: hoe ver zijn hand erheen is; nog: s dat hij hem nog vasthoudt
	double buk = 0.0, dt_nu = 0.0;                  // rad voorover
	int met = 0;
	std::array<double, 3> daar{};
	std::vector<float> vuist;
};

}  // namespace vletspel
