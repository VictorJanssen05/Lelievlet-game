// De vaarlijn van een sloep: over de Rotte naar het Kralingseverlaat, een rondje over de plas en weer terug. Hij houdt overal stuurboordwal,
// dus wie hem tegemoet komt heeft de andere helft van het water.
#pragma once
#include <functional>
#include <vector>

#include "plas.h"

namespace vletspel {

struct SloepWeg {
	/// Een keer door de sluis, in m langs de lijn. van: aan welke kant (deur 0 of 1) hij erin gaat.
	struct Sluis { int van; double wacht, erin, eruit; };
	std::vector<zeil::Vector2> p;
	std::vector<double> s;                 // m langs de lijn tot elk punt
	Sluis sluis[2] = {};                   // heen en terug

	double lang() const { return s.back(); }
	zeil::Vector2 op(double m) const;
	zeil::Vector2 langs(double m) const;   // de richting daar, lengte 1
	/// Het punt van de lijn het dichtst bij q, tussen 8 m voor en 25 m na bij.
	double zoek(const zeil::Vector2& q, double bij) const;
};

constexpr int SLOEP_RONDJES = 3;
/// vrij: m open water rond een plek, met de steigers erbij.
SloepWeg sloep_weg(const zeil::Plas& plas, int rondje, const std::function<double(const zeil::Vector2&)>& vrij);

}  // namespace vletspel
