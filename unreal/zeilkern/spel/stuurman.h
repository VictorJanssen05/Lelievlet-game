// De stuurman beweegt mee met de helmstok: mengt de houdingen uit aan_boord.bin.
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"
#include "aan_boord.h"

namespace vletspel {

class Stuurman {
public:
	/// Elk beeld. kant: 0 bakboord, 1 stuurboord.
	void volg(double dt, const Lijf& mal, const AanBoord::Boot& boot, double roer, int kant);
	const std::vector<float>& stand() const { return nu; }
	/// Waar hij met zijn vrije hand de schoot vasthoudt.
	const std::array<double, 3>& vrije_hand() const { return vrij; }
	int hand() const { return nu_hand; }
	/// Waar hij de helmstok vastheeft.
	const std::array<double, 3>& stok() const { return greep; }
	/// 1 als hij hem stevig vastheeft, minder terwijl hij van hand wisselt.
	double pakt() const { return 1.0 - over * over * (3.0 - 2.0 * over); }
	/// Hij zit nu niet aan deze kant; komt hij hier terug, dan meteen in de goede houding.
	void weg() { nu_kant = -1; }

private:
	std::vector<float> nu, van;                       // van: zijn houding toen hij van hand wisselde
	std::array<double, 3> vrij{}, vrij_rest{}, greep{}, greep_rest{};
	double over = 0.0;
	int nu_kant = -1, nu_hand = -1;
};

}  // namespace vletspel
