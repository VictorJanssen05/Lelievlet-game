// Roeien en wrikken: wat de toetsen dan doen (het beeld staat in roei_beeld.cpp en wrik_beeld.cpp, de krachten in bron/boat_physics.cpp).
// Bij roeien zitten er twee op de voorste doft. Jij stuurt, of je wrikt mee.
#include "vlet_binnen.h"

namespace vletspel {

static constexpr double WRIK_N = 110.0;      // N, zoals in bron/boat_physics.cpp

/// De kracht van dit beeld, -1..1, voor de riemen die in gebruik zijn.
void VletSpel::Binnen::trek_riemen(double kracht, bool gestreken) {
	if (!gestreken || schouw || bezig()) invoer["roeistand"] = false;      // zeil op of een andere boot: dan leggen ze de riemen weer weg
	if (kracht < 0.0 && vlet.afduw_t > 0.0) kracht *= WRIK_N / BoatPhysics::AFDUW_N;      // BoatPhysics zou hem anders zijn afduwkracht geven, ook de verkeerde kant op
	const bool roeit = ja(invoer["roeistand"]), wrikt = gestreken && (!roeit || roei_wrik);
	invoer["wrikstand"] = wrikt;
	invoer["wrik"] = wrikt ? kracht : 0.0;
	invoer["roei"] = roeit && roeier.klaar() ? kracht : 0.0;
}

/// Zeilen neer en los van de kant. Nee als dat nu niet kan.
bool VletSpel::Binnen::strijk_en_los() {
	if (sleper >= 0) {
		meters.bericht = "Gooi eerst de sleep los";
		return false;
	}
	invoer["main_hoist"] = invoer["jib_hoist"] = 0.0;
	vast = 0;
	landvasten.clear();
	return true;
}

/// In een keer klaar om te wrikken, of weer onder zeil. Wordt er geroeid, dan gaat de stuurman wrikken of weer sturen.
void VletSpel::Binnen::wissel_wrikken() {
	if (ja(invoer["roeistand"])) {
		roei_wrik = !roei_wrik;
		meters.bericht = roei_wrik ? "Roeien en wrikken" : "Roeien. Jij stuurt";
		return;
	}
	if (ja(invoer["wrikstand"])) {
		invoer["main_hoist"] = invoer["jib_hoist"] = 1.0;
		meters.bericht = "Zeilen hijsen";
	} else if (strijk_en_los()) meters.bericht = "Wrikken";
}

/// Twee man aan de riemen, of ze leggen ze weer weg. Wie al wrikte blijft wrikken.
void VletSpel::Binnen::wissel_roeien() {
	if (schouw) meters.bericht = "Roeien kan alleen in de vlet";
	else if (bezig()) meters.bericht = "Roeien kan alleen als je vrij vaart";
	else if (ja(invoer["roeistand"])) {
		invoer["roeistand"] = false;
		if (!roei_wrik) invoer["main_hoist"] = invoer["jib_hoist"] = 1.0;
		meters.bericht = roei_wrik ? "Wrikken" : "Zeilen hijsen";
	} else {
		const bool wrikte = ja(invoer["wrikstand"]);
		if (!strijk_en_los()) return;
		roei_wrik = wrikte;
		invoer["roeistand"] = true;
		meters.bericht = roei_wrik ? "Roeien en wrikken" : "Roeien. Jij stuurt";
	}
}

}  // namespace vletspel
