// Een gegooide bamischijf: zijn baan door de lucht, waar hij op valt, en de oranje vlek die daar vijf minuten blijft liggen.
// Waar het water en de boten zijn, vertelt frituur.cpp; de hoogtes van de haven en de boten staan in Bron/bami_hoogte.bin (gereedschap/balkon/hoogtes.py).
#pragma once
#include <functional>
#include <map>
#include <string>
#include <vector>

#include "stand3.h"

namespace vletspel {

/// Van bovenaf gezien: hoe hoog alles is.
struct Hoogteraster {
	double x0 = 0.0, z0 = 0.0, vak = 0.25;      // m
	int nx = 0, nz = 0;
	std::vector<int16_t> cm;
	double op(double x, double z) const;        // m, NAN als hier niets is
	zeil::Vector3 normaal(double x, double z) const;
};

class Bamibaan {
public:
	static constexpr double VERST = 30.0, DICHTST = 4.0;      // m, zo ver gooi je
	static constexpr double BLIJFT = 300.0, KRIMPT = 12.0;    // s dat een vlek blijft liggen, en waarin hij op het laatst verdwijnt
	static constexpr size_t VLEKKEN = 60, VLIEGT = 24;        // hooguit

	struct Boot { int nr; const Hoogteraster* vorm; Stand3 stand; };      // nr blijft gelijk zolang het dezelfde boot is
	/// Wat er om hem heen is.
	struct Wereld {
		std::function<double(double, double, double)> grond;      // m, van x, z en hoogte: land, steigers en vloeren; NAN boven water
		std::function<double(double, double)> water;      // m
		std::function<bool(double, double, double)> muur;      // op x, y, z
		std::vector<Boot> boten;
	};
	struct Worp { int wie = 0; zeil::Vector3 plek, snel; zeil::Vector2 wind; double oud = 0.0; };      // oud: s geleden, als je later binnenkwam
	struct Schijf { zeil::Vector3 plek, snel; zeil::Vector2 wind; double t = 0.0; bool binnen = true; };      // binnen: nog onder een dak, dan telt het dak niet
	struct Vlek { zeil::Vector3 plek, normaal; double oud = 0.0, draai = 0.0; int boot = -1; };      // op een boot: in de assen van die boot
	struct Klap { zeil::Vector3 plek; bool water; double hard; };

	std::map<std::string, Hoogteraster> vorm;
	std::vector<Schijf> schijven;
	std::vector<Vlek> vlekken;
	std::vector<Klap> klappen;      // alleen van dit beeld

	bool lees(const std::string& bin);
	/// Hoe hard je gooit om zonder wind zoveel m ver te komen, als je hoog m boven het water loslaat; en hoe hij dan vertrekt.
	static double snelheid(double ver, double hoog);
	static zeil::Vector3 vertrek(double ver, double hoog, double koers);
	void gooi(const Worp& w, const Wereld& om);
	void verder(double dt, const Wereld& om);
	/// Waar een vlek nu ligt, met y op zijn normaal; zichtbaar is nee als zijn boot er niet meer is.
	static Houding ligt(const Vlek& v, const Wereld& om);
	static Houding vliegt(const Schijf& s);

private:
	static void lucht(zeil::Vector3& plek, zeil::Vector3& snel, const zeil::Vector2& wind, double dt);
	bool raak(Schijf& s, const zeil::Vector3& was, const Wereld& om);
	void plak(const zeil::Vector3& plek, const zeil::Vector3& normaal, int boot, double oud);
};

}  // namespace vletspel
