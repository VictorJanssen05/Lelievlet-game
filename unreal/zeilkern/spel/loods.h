// Wat er altijd in de botenloods is, ook zonder jouw boot: de reservevlet met zijn oude schrammen, en drie scouts die klussen.
#pragma once
#include "../eigen/boot_schade.h"
#include "../helling/klussers.h"
#include "eigen.h"
#include "helling.h"

namespace vletspel {

struct VletSpel::Binnen::Loods {
	explicit Loods(Binnen& binnen) : b(binnen) {}

	Binnen& b;
	void begin();                          // na het laden, na de helling en het klussen
	void verder(double dt);                // een beeld verder, na het klussen

	// de reservevlet
	bool boeg_achter = true;               // de boeg wijst de loods in
	eigen::Schade staat;
	eigen::BootSchade schade{b.eigen->romp, b.eigen->huid};
	void draai_om();

	std::vector<AndereLoper> scouts;       // om te tekenen; leeg als je ver weg bent

private:
	helling::Klussers klussers{b.helling->t};
	std::unique_ptr<Lijf> lijven[helling::Klussers::AANTAL];
	void zet_vlet();
	void zet_scouts(double dt);
};

}  // namespace vletspel
