// Jouw zeiler en jouw eigen vlet in het spel: het profiel, en wat een botsing ermee doet. Verdeeld over de vlet_eigen*.cpp hiernaast.
#pragma once
#include "../eigen/boot_schade.h"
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
	std::string diplomas() const override;

	/// Vaar je nu in je eigen vlet? Bij samen zeilen beslist samen_pas.cpp. Op de zeilschool in Harderhaven en in een schouw nooit.
	bool vaart() const;

	// schade (vlet_schade.cpp)
	eigen::Huid huid;
	eigen::Romp romp;                      // leeg tot Unreal hem geeft: dan is er alleen niets van te zien
	eigen::SchadeMeter meter;
	eigen::BootSchade schade{romp, huid};
	void begin(const std::string& vlet_huid);
	void na_stap(bool gevaren);            // na elke rekenstap; gevaren: de boot rekende mee
	void verder(double dt);
	void neem_over();                      // de schade uit het profiel op de romp zetten
	void als_nieuw();                      // een onderhoudsbeurt
	void bewaar_schade() { if (schade.bewaar(p.vlet)) schade_veranderd(); }
	void schade_veranderd() { p.vlet.versie++; veranderd(); }

private:
	int gezien = -1;                       // versie van het profiel die op de romp staat
	bool demo() const;
};

}  // namespace vletspel
