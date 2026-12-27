// Jouw zeiler en jouw eigen vlet in het spel: het profiel, en wat een botsing ermee doet. Verdeeld over de vlet_eigen*.cpp hiernaast.
#pragma once
#include "../eigen/eigen_staat.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Eigen {
	explicit Eigen(Binnen& binnen) : b(binnen) {}

	Binnen& b;
	eigen::Profiel p;
	int versie = 1;                        // gaat omhoog als er iets aan het profiel veranderde: dan bewaart Unreal het

	/// Vaar je nu in je eigen vlet? Op de zeilschool in Harderhaven en in een schouw nooit.
	bool vaart() const;
	void veranderd() { versie++; }
};

}  // namespace vletspel
