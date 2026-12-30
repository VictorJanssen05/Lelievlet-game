// Een sloep van andere mensen om te tekenen (sloepen.h). De modellen zijn sloep_0 tot en met sloep_2, met het stuurwiel en de hendel van de Baldur.
#pragma once
#include "beeld.h"

namespace vletspel {

struct SloepBeeld {
	static constexpr int KLEUREN = 3, MENSEN = 3;      // de stuurman en twee gasten
	Houding boot;                              // op de kaart
	Houding wiel, hendel, man;                 // in de assen van de boot; man: waar de mensen aan vastzitten
	int kleur = 0;                             // welk model
	std::shared_ptr<Bemanning> mensen;
	/// Net boven het hoofd van de hoeveelste, op de kaart: daar komt zijn spraakwolk.
	Punt mond(int wie) const;
};

}  // namespace vletspel
