// Wie er overboord ligt in een les, parkoers of oefening: hij trappelt water, draait naar je toe, kijkt waar je blijft en zwaait.
#pragma once
#include <functional>
#include <memory>
#include <vector>

#include "../wal/lijf.h"
#include "beeld.h"
#include "overboord.h"
#include "sluiskijkers.h"

namespace vletspel {

class Drenkeling {
public:
	/// Een beeld verder; nee als er niemand in het water ligt. Ligt er een drenkeling bij de spullen, dan komt hij erbij in uit. boot en boeg: jouw boot; water: hoe hoog het daar staat; model: het lijf
	/// om over te nemen.
	bool stap(double dt, double t, const std::vector<Voorwerp>& spullen, const zeil::Vector2& boot, const zeil::Vector2& boeg, const std::function<double(double, double)>& water, const Lijf& model, int vloot,
			std::vector<AndereLoper>& uit);

	// daarna, als je hem hebt (drenkeling_redden.cpp)
	bool aan_boord() const { return fase >= KLIMT; }

	enum Fase { WEG, LIGT, ZWEMT, KLIMT, ZIT } fase = WEG;
	double zwemt_t = 0.0, stil_t = 0.0;   // s dat hij zwemt, en al bij het boord ligt
	bool bakboord = false;                // daar klimt hij erin
	zeil::Vector2 boot_was;
	AndereLoper hij;                      // zoals hij er het laatst bij lag
	Overboord over;
	std::unique_ptr<Lijf> lijf;

private:
	bool er = false;
	zeil::Vector2 plek, opzij;            // waar de les hem legt, en hoe ver hij daar vandaan ligt omdat je boot er vaart
	double koers = 0.0, wacht = 0.0;      // rad, en s tot hij weer zwaait
	int keer = 0;                         // hoe vaak hij al zwaaide
	KijktMee kijkt;
	Zwaait zwaait;
};

}  // namespace vletspel
