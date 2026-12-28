// Wie er overboord ligt in een les, parkoers of oefening: hij trappelt water, draait naar je toe, kijkt waar je blijft en zwaait.
#pragma once
#include <functional>
#include <memory>
#include <vector>

#include "../wal/lijf.h"
#include "beeld.h"
#include "sluiskijkers.h"

namespace vletspel {

class Drenkeling {
public:
	/// Een beeld verder. Ligt er een drenkeling bij de spullen, dan komt hij erbij in uit. boot en boeg: jouw boot; water: hoe hoog het daar staat; model: het lijf
	/// om over te nemen.
	void stap(double dt, double t, const std::vector<Voorwerp>& spullen, const zeil::Vector2& boot, const zeil::Vector2& boeg, const std::function<double(double, double)>& water, const Lijf& model, int vloot,
			std::vector<AndereLoper>& uit);

private:
	bool er = false;
	zeil::Vector2 plek, opzij;            // waar de les hem legt, en hoe ver hij daar vandaan ligt omdat je boot er vaart
	double koers = 0.0, wacht = 0.0;      // rad, en s tot hij weer zwaait
	int keer = 0;                         // hoe vaak hij al zwaaide
	KijktMee kijkt;
	Zwaait zwaait;
	std::unique_ptr<Lijf> lijf;
};

}  // namespace vletspel
