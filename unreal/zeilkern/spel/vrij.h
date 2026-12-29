// De boten die rondvaren als je gewoon aan het zeilen bent, en de hulp bij voorrang (scripts/world/world_builder.gd en scripts/gameplay/vaarregels.gd).
// In een les, parkoers of wedstrijd en bij samen zeilen zijn ze er niet.
#pragma once
#include <map>

#include "../wedstrijd/race.h"
#include "race_spel.h"
#include "vlet_binnen.h"

namespace vletspel {

struct VletSpel::Binnen::Vrij {
	explicit Vrij(Binnen& binnen) : b(binnen) {}

	struct Boot {
		int vloot = 0;                     // welke van Binnen::vloot
		boten::Schipper schipper;
		BootStand vorig, nieuw;            // voor het beeld, tussen twee rekenstappen in
		double hijs = 1.0, strijkt = 0.0;  // zeilen: 1 gehesen; s dat hij ze nog neer houdt omdat jij hem wilt slepen (slepen.h)
	};
	std::vector<Boot> boten;
	bool mag = false;                      // Unreal zet dit aan; de tests varen liever op een lege plas

	/// Elk beeld, voor het rekenen: komen er boten bij, of moeten ze weg?
	void verder(double dt);
	/// Na elke rekenstap van de speler.
	void stap();
	void hinder(Botser& bij);              // zo doen ze mee met het botsen
	void in_de_weg(const Vector2& bij, Variant& uit) const;      // voor wie zijn weg zoekt (sleep_hulp.cpp)
	/// uit is al groot genoeg.
	void maak(std::vector<AndereBoot>& uit, double t, double dt) const;
	void vul(Meters& m) const;
	int vrije_boot() const;                // een zeilboot die nog niemand heeft

private:
	Binnen& b;
	wedstrijd::Scheidsrechter scheids;
	std::map<std::string, double> botste;  // naam van de boot, en wanneer (sim_time)
	std::string oordeel;
	bool oordeel_goed = false;
	double oordeel_t = 0.0, kijk_t = 0.0;

	void erbij();
	void sleep_of_zeil(int i, const std::vector<boten::Buur>& anderen);
	std::vector<wedstrijd::Vaartuig> vaartuigen() const;
	/// Waar jij in vaart. telt: je krijgt hulp bij voorrang; niet als je vastligt, te voet bent of een groot schip vaart.
	wedstrijd::Vaartuig jij(bool& telt) const;
	void kijk();
	Vector2 vuile_wind(double wx, double wz) const;
};

/// Een van de drie rondjes over open water, in zoveel punten; ruim van de kant.
std::vector<zeil::Vector2> rondvaart(bool op_de_plas, size_t nr, int punten, const zeil::LakeData& plas);

}  // namespace vletspel
