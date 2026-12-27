// Jouw zeiler en jouw eigen vlet in het spel: het profiel, en wat een botsing ermee doet. Verdeeld over de vlet_eigen*.cpp hiernaast.
#pragma once
#include "../eigen/eigen_staat.h"
#include "vlet_binnen.h"
#include "zeiler_scherm.h"

namespace vletspel {

/// Het profiel p zelf, in_loods en beurt staan in EigenSpel (vlet_scherm.h).
struct VletSpel::Binnen::Eigen : EigenSpel {
	explicit Eigen(Binnen& binnen) : b(binnen), scherm(*this), zeiler(*this) {}

	Binnen& b;
	VletScherm scherm;                     // Mijn Vlet
	ZeilerScherm zeiler;                   // Jouw zeiler
	bool open() const { return scherm.wat != VletScherm::DICHT || zeiler.wat != ZeilerScherm::DICHT; }
	const net::NaamFilter* filter() const override;
	eigen::EigenVlet voorstel() const override;
	std::vector<std::string> lessen() const override;

	/// Vaar je nu in je eigen vlet? Op de zeilschool in Harderhaven en in een schouw nooit.
	bool vaart() const;
};

}  // namespace vletspel
