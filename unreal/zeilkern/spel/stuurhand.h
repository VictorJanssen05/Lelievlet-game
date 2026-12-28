// De hand van de stuurman echt aan de helmstok, ook als die zo ver opzij staat dat hij er in zijn vaste houdingen naast grijpt.
#pragma once
#include <vector>

#include "overstap.h"

namespace vletspel {

class Stuurhand {
public:
	/// Een beeld verder. stand: hoe hij zit. hand: 0 links, 1 rechts. deel: 0..1, minder als hij net van hand wisselt, bukt of naar de andere kant gaat.
	/// Zit zijn hand al goed, dan verandert er niets.
	std::vector<float> volg(double dt, Lijf& lijf, const std::vector<float>& stand, int hand, const Zitplaats& z, const Omgeving& om, double deel);

private:
	double reikt[2][3] = {}, schuif[3] = {}, elleboog[2][3] = {};      // m die elke hand en zijn heupen nu verder zijn dan in zijn houding
};

}  // namespace vletspel
