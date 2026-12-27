// Wat er tijdens een les of een oefening bij een ponton in beeld staat: de opdracht, wat de instructeur zegt, en wie wat doet.
#pragma once
#include <string>

#include "../lessen/les_loop.h"
#include "tekenlijst.h"

namespace vletspel {

struct LesBalk {
	const lessen::LesLoop& loop;
	std::string kop;                 // kleine regel bovenaan
	std::string uitslag;             // in plaats van de opdracht, leeg = de opdracht zelf
	std::string zin;                 // van de instructeur
	std::string ook;                 // nog een regel onder "Jij", mag leeg
};

/// kijk_x, kijk_z = waar de camera heen kijkt; pad = met de controller.
void les_balk(Doek& doek, double midden, double kijk_x, double kijk_z, bool pad, const LesBalk& b);

}  // namespace vletspel
