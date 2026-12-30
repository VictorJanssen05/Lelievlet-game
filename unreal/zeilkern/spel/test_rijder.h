// Een proefvaart aan het stuur van een motorboot, voor test_rijder.cpp.
#pragma once
#include <string>

#include "rijder.h"

namespace vletspel {

struct ProefVaart {
	Stuurwerk w;                  // in de assen van de stuurman
	Stand3 stuur, hendel;         // het wiel of de motor, en de gashendel, in de boot
	Vector3 man;                  // zijn plek in de boot, met het stuur recht
	Stand3 sta;                   // en waar hij nu staat: op de Aphrodite loopt hij met de helmstok mee
	double roer = 0.0, gas = 0.0;
};
/// Na t seconden: het roer gaat rustig van 0 naar hoogste, naar de andere kant en terug. boot: uit motorboot_beeld.json.
ProefVaart proefvaart(const Variant& boot, double t, double hoogste);
int toets_rijder(const std::string& bron);      // de map Bron

}  // namespace vletspel
