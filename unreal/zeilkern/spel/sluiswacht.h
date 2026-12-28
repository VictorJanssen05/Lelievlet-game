// De sluiswachters: bij elke sluis een, die naar de deuren loopt die opengaan en daar blijft tot je eruit kunt varen.
#pragma once
#include <memory>
#include <vector>

#include "../route/sluizen.h"
#include "../wal/lijf.h"
#include "beeld.h"

namespace vletspel {

class SluisWacht {
public:
	/// Een beeld verder. ik: waar jij bent; model: het lijf om over te nemen; de wachter die dichtbij genoeg is om te zien komt erbij in uit.
	void stap(double dt, const route::Sluizen& s, const zeil::Vector2& ik, double t, const Lijf& model, int vloot, std::vector<AndereLoper>& uit);

private:
	struct Wachter {
		double langs = -1.0, vaart = 0.0, koers = 0.0;      // m van deur a (-1: nog niet neergezet), m/s, rad
		double kop = 0.0, kop_v = 0.0, op = 0.0, op_v = 0.0, let_t = 0.0;      // hoe zijn hoofd staat, en s tot hij even ergens anders kijkt
		bool let_op = true;
		int zei = 0;                       // 1: hoi, 2: let op je lijnen, 3: goede vaart
		double zwaait = -1.0, zwaai_f = 0.0;      // s dat hij al zwaait (onder nul: niet), en hoe ver zijn arm mee is
		std::unique_ptr<Lijf> lijf;
	} wie[2];
};

}  // namespace vletspel
