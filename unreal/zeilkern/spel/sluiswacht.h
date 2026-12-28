// De sluiswachters: bij elke sluis een, die naar de deuren loopt die opengaan en daar blijft tot je eruit kunt varen.
#pragma once
#include <memory>
#include <vector>

#include "../route/sluizen.h"
#include "../wal/lijf.h"
#include "beeld.h"
#include "sluiskijkers.h"

namespace vletspel {

class SluisWacht {
public:
	/// Een beeld verder. ik: waar jij bent; model: het lijf om over te nemen; de wachter die dichtbij genoeg is om te zien komt erbij in uit.
	void stap(double dt, const route::Sluizen& s, const zeil::Vector2& ik, double t, const Lijf& model, int vloot, std::vector<AndereLoper>& uit);

private:
	struct Wachter {
		double langs = -1.0, vaart = 0.0, koers = 0.0;      // m van deur a (-1: nog niet neergezet), m/s, rad
		int zei = 0;                       // 1: hoi, 2: let op je lijnen, 3: goede vaart
		KijktMee kijkt;
		Zwaait zwaait;
		std::unique_ptr<Lijf> lijf;
	} wie[2];
};

}  // namespace vletspel
