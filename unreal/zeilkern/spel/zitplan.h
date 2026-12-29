// Wie waar zit als je het gewicht van de bemanning zelf verplaatst: naar voren of naar achteren schuift iedereen een bank op, opzij schuiven ze over
// hun bank. De stuurman blijft bij de helmstok. Hoe iemand van bank naar bank komt staat in verzitten.h.
#pragma once
#include <array>
#include <cmath>
#include <vector>

#include "aan_boord.h"
#include "overstap.h"

namespace vletspel {

/// Waar je het gewicht wilt hebben, zoals de berekening van de boot het krijgt.
struct Gewicht {
	bool zelf = false;                 // je kiest zelf hoe ver opzij ze zitten; anders gaan ze aan loef zitten
	double opzij = 0.0;                // -1 bakboord, 1 stuurboord
	double voor = 0.0;                 // -1 achterin, 1 voorin
};

enum Bank { ACHTERDEK, MIDDELSTE, VOORSTE, VOORDEK, BANKEN };

class Zitplan {
public:
	static constexpr int MENSEN = 4;
	/// Een beeld verder. rustig: er is niemand onderweg naar een andere bank.
	void volg(double dt, const Gewicht& g, bool schouw, int aantal, int kant, bool rustig);
	/// Waar iemand hoort te zitten, en waar hij zit als je niets kiest.
	Bank bank(int i) const { return naar[static_cast<size_t>(i)]; }
	static Bank thuis(int i, bool schouw);
	/// Met zijn tweeen op een bank: -1 hij zit het verst aan bakboord, 1 aan stuurboord; 0 alleen. Ertussen schuift hij op.
	double naast(int i) const { return naast_nu[static_cast<size_t>(i)]; }
	/// Hij gaat nu naar zijn nieuwe bank: daar hoeft hij niet meer op te schuiven.
	void vertrekt(int i) { op_bank[i] = naar[static_cast<size_t>(i)], naast_nu[i] = naast_wil[i]; }
	/// Hij is nog aan het opschuiven voor een ander.
	bool schuift_op(int i) const { return op_bank[i] == naar[static_cast<size_t>(i)] && std::fabs(naast_nu[i] - naast_wil[i]) > 0.1; }
	/// Wie er het dichtst bij het midden van de middelste bank zit.
	int midden(int kant) const;
	/// De plek van i op deze bank. lijf: om de houdingen te maken en te mengen.
	Zitplaats plaats(int i, Bank op, const AanBoord::Boot& b, bool schouw, Lijf& lijf);
	/// Hoe ver iemand opzij gaat zitten, 0 bakboord en 1 stuurboord: zo dicht mogelijk bij wat je kiest, maar liever niet onder de giek.
	double opzij(int i, const Zitplaats& z, Bank op, double wens, const Lijf& lijf, const Omgeving& om, bool schouw);

private:
	std::array<Bank, MENSEN> naar{ACHTERDEK, VOORSTE, MIDDELSTE, MIDDELSTE};
	double naast_nu[MENSEN] = {}, naast_wil[MENSEN] = {}, zit[BANKEN] = {-1.0, -1.0, -1.0, -1.0};      // zit: waar ze op elke bank naartoe schuiven
	Bank op_bank[MENSEN] = {ACHTERDEK, BANKEN, BANKEN, BANKEN};      // waar hij nu is; opschuiven doet hij alleen op de goede bank
	int stand = 0, met = 0, soort = -1;      // stand: -1 een bank naar achteren, 1 een bank naar voren
	void verdeel(bool schouw, int aantal, int kant);
	using Stand = AanBoord::Stand;
	std::array<std::array<Stand, 2>, BANKEN> buiten, binnen;      // eigen houdingen; leeg: die uit aan_boord.bin
	std::array<std::array<Stand, 2>, MENSEN> schuift;
	void maak(const AanBoord::Boot& b, bool schouw, Lijf& lijf);
};

}  // namespace vletspel
