// De vier stootwillen van de vlet: de bemanning tilt ze een voor een over het boord, en haalt ze later weer binnen.
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"
#include "reiker.h"

namespace vletspel {

class Stootwillen {
public:
	static constexpr int AANTAL = 4, KLUSSEN = 3;      // 0 en 1 achter, 2 en 3 voor; de even hangen aan bakboord
	/// Wie wat doet. wie: van de bemanning, -1 niemand: dan hangt die stootwil er meteen. mag: heeft hij zijn handen vrij?
	struct Klus {
		int wie = -1;
		bool mag = false;
		std::vector<int> wil;      // in deze volgorde
	};
	/// Een beeld verder. buiten: waar ze moeten hangen.
	void volg(double dt, bool buiten, const std::array<Klus, KLUSSEN>& klus);
	/// Het eind van het touwtje van stootwil i, in de assen van de boot.
	std::array<double, 3> plek(int i) const;
	bool bezig(int k) const { return doet[static_cast<size_t>(k)].f > 0.0; }
	bool bezig_met(int wie) const;
	int wie(int k) const { return doet[static_cast<size_t>(k)].wie; }
	/// Hoe hij van klus k nu zit. dicht: houdingen waarin zijn linker- en zijn rechterhand dicht zijn.
	std::vector<float> til(double dt, int k, Lijf& lijf, const std::vector<float>& zat, const std::array<const std::vector<float>*, 2>& dicht);

private:
	struct Doet {
		int wie = -1, nu = -1, met = 0;      // nu: welke stootwil, met: welke hand
		double f = 0.0, wacht = 0.0;         // f 0..1: hoe ver hij erheen reikt; s dat hij er niet bij kan
		bool vast = false;
		std::array<double, 3> hand{};
		Reiker reiker;
	};
	std::array<Doet, KLUSSEN> doet;
	double uit[AANTAL] = {};                 // 0 binnen, 1 buitenboord
};

}  // namespace vletspel
