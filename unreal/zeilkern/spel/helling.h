// De botenhelling en de botenloods in het spel: de kar, het touw, wie er helpt, en de deuren. De regels staan in helling/, wat de speler ermee doet
// in vlet_helling.cpp.
#pragma once
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Helling {
	explicit Helling(Binnen& binnen) : b(binnen) {}

	Binnen& b;
};

}  // namespace vletspel
