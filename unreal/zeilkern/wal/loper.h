// De schipper te voet: lopen, rennen, bukken, springen en zwemmen (scripts/player/walker.gd). Hoe hij eruitziet staat in lijf.h.
#pragma once
#include <functional>
#include <vector>

#include "dek.h"
#include "lijf.h"
#include "loopkaart.h"

namespace vletspel {

struct LoopInvoer {
	double vooruit = 0.0, opzij = 0.0;      // -1..1, ten opzichte van waar de camera heen kijkt
	double kijk = 0.0;                      // rad: kant waar de camera staat, zoals KijkRichting in VletCamera.cpp
	bool rennen = false, bukken = false, springen = false;      // springen is een tik
};

class Loper {
public:
	/// Een boot waar je niet doorheen zwemt: begin, eind en straal van de romp.
	struct Romp { double ax, az, bx, bz, r; };

	double x = 0.0, y = 0.0, z = 0.0;       // m, zijn voeten
	double koers = 0.0;                     // rad, 0 = noord, met de klok mee
	double vaart = 0.0, buk = 0.0;          // m/s; 0 staat rechtop, 1 zit laag
	bool zwemt = false, lucht = false;
	bool op_dek = false;                    // hij staat op een schip, niet op de grond

	void zet(const Loopkaart& kaart, double px, double pz, double naar, double water);
	/// Van een varende boot af: vanaf hoogte py in de lucht, naar kant naar. Daarna valt hij vanzelf in het water.
	void spring_af(double px, double py, double pz, double naar);
	/// Een beeld verder. water: hoogte van het water op een plek; dek: een schip in de buurt waar je op kunt lopen, of niets.
	void stap(double dt, const LoopInvoer& in, const Loopkaart& kaart, const std::function<double(double, double)>& water, const std::vector<Romp>& rompen, const Dek* dek = nullptr);
	LijfStand stand() const;
	/// Hoeveel lager zijn ogen zitten doordat hij bukt.
	double zak() const;

private:
	double val = 0.0, draai = 0.0, land_t = 0.0;
	void uit_rompen(double& px, double& pz, const std::vector<Romp>& rompen) const;
};

}  // namespace vletspel
