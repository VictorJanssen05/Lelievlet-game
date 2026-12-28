// Hozen in beeld: iemand van de bemanning pakt de puts, schept op de vloer en gooit het water aan lij overboord. Hoeveel eruit gaat rekent bron/hull_hydrostatics.cpp.
#pragma once
#include <array>
#include <vector>

#include "../wal/lijf.h"
#include "plek3.h"

namespace vletspel {

class Hozer {
public:
	int wie = 1;      // van de bemanning
	/// Een beeld verder. lij: 1 stuurboord, -1 bakboord; die kant gooit hij op.
	void volg(double dt, bool schouw, bool aan, double lij);
	bool bezig() const { return klaar > 0.0; }
	/// zat: hoe hij anders zou zitten. dicht: houdingen waarin zijn linker- en zijn rechterhand dicht zijn. Geeft hoe hij nu staat.
	std::vector<float> schep(Lijf& lijf, const std::vector<float>& zat, const std::array<const std::vector<float>*, 2>& dicht);
	/// De puts, in de assen van de boot; het nulpunt is het midden van zijn bodem.
	const Stand3& puts() const { return plek; }
	static Stand3 rust(bool schouw);
	/// Waar zijn linker- en rechterhand hem vasthouden.
	Vector3 greep(int k) const;
	/// Er vliegt nu water uit, en hoe hard en waarheen in de boot (m/s).
	bool gooit() const { return klaar >= 1.0 && fase > 0.66 && fase < 0.78; }
	Vector3 worp() const { return Vector3(0.0, 1.6, 4.2 * kant); }

private:
	double klaar = 0.0, fase = 0.0, kant = 1.0;      // klaar: 0 hij zit gewoon, 1 hij schept; fase 0..1: een schep
	bool is_schouw = false;
	Stand3 plek;
	std::vector<float> vuist[2];
};

}  // namespace vletspel
