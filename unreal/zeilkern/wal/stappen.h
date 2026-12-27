// Voetstappen: wanneer er een voet neerkomt, hoe hard dat klinkt en waarop (scripts/audio/stappen.gd).
#pragma once
#include "lijf.h"
#include "loper.h"

namespace vletspel {

enum class Ondergrond { HOUT, STEEN, GRAS };

class Stappen {
public:
	double sterkte = 0.0;                        // dit beeld af te spelen, 0..1; 0 = geen stap
	Ondergrond waarop = Ondergrond::GRAS;

	/// Elk beeld te voet, na Lijf::volg. kade: de tegels van het terrein, geen steiger.
	void stap(const Loper& loper, const Lijf& lijf, const Loopkaart& kaart, bool kade);
	void stil() { sterkte = 0.0; }

private:
	int voet = 0;
	bool stond = true;      // de sprong is al neergekomen
};

}  // namespace vletspel
