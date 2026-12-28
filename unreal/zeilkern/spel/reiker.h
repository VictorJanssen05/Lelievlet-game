// Iemand die zit en ergens bij moet: hij schuift over zijn bank, draait zich erheen en buigt zover als nodig is om het met een hand vast te pakken.
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"

namespace vletspel {

class Reiker {
public:
	/// zat: hoe hij anders zou zitten. daar: waar zijn hand heen moet; f: hoe ver hij is, 0..1. schuift: hoeveel m hij hoogstens opzij gaat, bukt: rad die
	/// hij dan minstens bukt. dicht: een houding waarin die hand dicht is. Geeft hoe hij nu zit.
	std::vector<float> reik(double dt, Lijf& lijf, const std::vector<float>& zat, const std::array<double, 3>& daar, int hand, double f, double schuift, double bukt, const std::vector<float>* dicht);
	void los() { buk = 0.0; }

private:
	double buk = 0.0;
	std::vector<float> vuist;
};

}  // namespace vletspel
