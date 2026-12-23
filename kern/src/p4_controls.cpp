#include "intern.h"

namespace vlet {

Stuurstand Bediening::zet_om(const Invoer& in, double phi, const Meting& vorige, double dt) {
	Stuurstand uit;
	uit.jib_sheet_max = in.jib_mode == Invoer::Fok::Los ? MAIN_MAX : 0.1 + in.jib_sheet * 1.1;
	if (in.jib_mode == Invoer::Fok::Bak) {
		if (!bak_) bak_kant_ = vorige.geldig && vorige.apparent_angle < 0.0 ? FokStand::BakBakboord : FokStand::BakStuurboord;
		bak_ = true;
		uit.jib_mode = bak_kant_;
	} else {
		bak_ = false;
	}
	const double wind_kant = vorige.geldig && vorige.apparent_angle < 0.0 ? -1.0 : 1.0;
	const double doel = wind_kant * 0.6 * klem(std::max(0.0, -phi * wind_kant) / 0.21, 0.0, 1.0);
	crew_y_ += klem(doel - crew_y_, -0.6 * dt, 0.6 * dt);
	for (auto& b : uit.crew) b.y = crew_y_;
	uit.tiller = -in.rudder * 0.6;
	uit.main_sheet_max = std::min(MAIN_MAX, 0.08 + in.sheet * 1.4);
	uit.board_depth = in.board;
	return uit;
}

}  // namespace vlet
