// Hoe de vlet en de zeiler van een andere speler eruitzien (samen_pas.cpp vult het, VletAnderen.cpp in Unreal tekent het).
#pragma once
#include "../eigen/boot_schade.h"
#include "beeld.h"

namespace vletspel {

struct Uiterlijk {
	Uiterlijk(const eigen::Romp& romp, const eigen::Huid& huid) : schade(romp, huid) {}
	int versie = 0;                        // gaat omhoog als er iets veranderde
	EigenBeeld boot;                       // er: hij vaart in zijn eigen vlet; anders is het een boot van de club
	eigen::Zeiler zeiler;
	double vuil = 0.0;
	int stoot = 0;                         // stootwillen: 0 opgeborgen, 1 buitenboord, 2 binnenboord
	eigen::BootSchade schade;              // van beeld() en kuil() teken je de krassen en de deuken
	eigen::BootSchade* leen = nullptr;     // of van deze: de boot die jij hebt laten staan (loods.h)
	bool heeft_schade() const { return boot.er || leen; }
	eigen::BootSchade& toon() { return leen ? *leen : schade; }
};

/// Hoe iemand die klust zijn gereedschap het vorige beeld vasthield (klusser_hand.cpp).
struct Werkhand {
	zeil::Basis stand;                     // in zijn eigen assen
	double hoog = 0.0;                     // m boven zijn voeten: daar werkt hij aan de romp
	Punt plek;                             // waar hij toen stond
	double koers = 0.0;
	int spul = -1;
};

}  // namespace vletspel
