// Haalt op Windows de berichten van een PlayStation- of Switch-controller op, in een eigen draad. Zie pad_ander.h.
#pragma once
#include <memory>

#include "pad_ander.h"

namespace vletspel {

class PadLezer {
public:
	PadLezer();
	~PadLezer();      // wacht tot de draad klaar is
	/// Wat er nu ingedrukt is, en van welke controller. GEEN: er is er geen, of hij komt al als Xbox-controller binnen (Steam, DS4Windows).
	PadMerk stand(PadStand& uit) const;

private:
	struct Werk;
	std::unique_ptr<Werk> werk;
};

}  // namespace vletspel
