// Hozen in beeld: iemand van de bemanning pakt de puts, schept op de vloer en gooit het water overboord. Hoeveel eruit gaat rekent bron/hull_hydrostatics.cpp.
#pragma once
#include <vector>

#include "../wal/lijf.h"
#include "plek3.h"

namespace vletspel {

class Hozer {
public:
	/// Een beeld verder. aan: er is water en er moet gehoosd worden; dan maakt hij zijn schep nog wel af.
	void volg(double dt, bool aan);
	bool bezig() const { return klaar > 0.0; }
	void stop() { klaar = fase = 0.0; }
	/// zat: hoe hij op zijn bank zit, met zijn gezicht naar het midden. dicht: houdingen waarin zijn linker- en zijn rechterhand dicht zijn.
	std::vector<float> schep(Lijf& lijf, const std::vector<float>& zat, const std::vector<float>* const (&dicht)[2], bool schouw);
	/// De puts, in de assen van de boot. Bij de vlet staat hij anders in de kuip; de schouw heeft hem alleen als er gehoosd wordt.
	static Stand3 rust();
	const Stand3& puts() const { return plek; }
	/// Hij gooit nu; naar: welke kant het water op gaat, in de boot.
	bool gooit() const { return klaar >= 1.0 && fase > 0.66 && fase < 0.78; }
	const Vector3& naar() const { return worp; }

private:
	double klaar = 0.0, fase = 0.0;      // klaar: 0 hij zit gewoon, 1 hij heeft de puts; fase 0..1: een schep
	bool nog = false;
	Stand3 plek;
	Vector3 worp;
	std::vector<float> vuist[2];
};

}  // namespace vletspel
