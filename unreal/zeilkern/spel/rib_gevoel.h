// Hoe hard de RIB aanvoelt (scripts/gameplay/rib_feel.gd): de kijkhoek groeit met de vaart, het beeld schudt bij een klap en trilt op
// het water, er komt een waarschuwing als het misgaat, en een klok meet hoe snel je van 0 naar 40 km per uur bent.
#pragma once
#include <string>

#include "../bron/rib_physics.h"
#include "vlet_spel.h"

namespace vletspel {

class RibGevoel {
public:
	/// Elk beeld aan het stuur van een RIB.
	void stap(const zeil::RibPhysics& rib, double gas, double dt);
	/// Uitgestapt of overgestapt: alles rustig, alleen de beste tijd blijft staan.
	void stop();
	/// Zet wat de camera en de meters nodig hebben.
	void vul(Meters& m) const;

private:
	double versnelling = 0.0, klap = 0.0, vorige_u = 0.0, vorige_vy = 0.0, tijd = 0.0;      // m/s2, 0..1, m/s, m/s, s
	double breder = 0.0, opzij = 0.0, omhoog = 0.0;        // graden kijkhoek, en m die de camera verschuift
	double sprint = -1.0, laatste = -1.0, beste = -1.0, toon_sprint = 0.0;      // s; sprint loopt vanaf 0, -1 = staat stil
	RibLetOp let_op = RibLetOp::NIETS;
	double let_op_t = 0.0;                                 // s dat de waarschuwing nog blijft staan
	void klok(double kmh, double gas, double dt);
	static RibLetOp zoek(const zeil::RibPhysics& rib);
};

}  // namespace vletspel
