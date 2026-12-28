// Roeien in beeld: twee roeiers naast elkaar op de voorste doft van de vlet, met hun gezicht naar achteren en elk een riem in een dol. Ze gaan erheen
// zitten, pakken hun riem van de banken en leggen hem uit. Hoe de slag gaat en hoe hard de boot ervan vaart rekent bron/boat_physics.cpp (ROEI_...).
#pragma once
#include <vector>

#include "../wal/lijf.h"
#include "plek3.h"

namespace vletspel {

class Roeier {
public:
	/// Waar de riemen in hun slag zijn, net als in boat_physics: x 0 is de inpik (handen ver naar achteren in de boot), 1 de uitpik (bij hun buik).
	struct Slag {
		double x = 0.5;
		bool diep = false, haalt = false;      // diep: de bladen zijn in het water; haalt: ze roeien, anders houden ze de riemen stil boven water
		double water[2] = {};                  // m: hoe hoog het water bij elk blad staat, in de assen van de boot
	};
	/// Een beeld verder. aan: ze moeten op hun plek zitten met de riemen in de dollen.
	void volg(double dt, bool aan, const Slag& slag);
	bool bezig() const { return t > 0.0; }
	/// Ze zitten en hebben hun riem vast: er kan geroeid worden.
	bool klaar() const;
	/// Voor een boot van een ander: x en diep van een rustige slag; heen: 1 vooruit, -1 strijken, 0 stil.
	static void slag_van(double tijd, double heen, Slag& uit);
	/// 0 is bakboord, 1 stuurboord. In de assen van de boot; het nulpunt van de riem is het handvat, dat van de dol is het hart van de riem.
	const Stand3& riem(int k) const { return riemen[k]; }
	const Stand3& dol(int k) const { return dollen[k]; }
	static Stand3 rust(int k);
	/// Hoe ver de gestreken giek naar bakboord ligt (rad): vrij van de hoofden van de roeiers en van de hand aan de helmstok. wrikker: hoe ver hij opzij gaat voor wie staat te wrikken.
	double giek_opzij(double wrikker) const;
	/// Het midden van het natte blad.
	Vector3 blad(int k) const;
	/// De roeier aan kant k, vanaf hoe hij anders zou zitten. zit: hoe iemand op die doft zit; dicht: houdingen waarin zijn linker- en zijn rechterhand een vuist maken.
	std::vector<float> roei(int k, Lijf& lijf, const std::vector<float>& zat, const std::vector<float>& zit, const std::vector<float>* const (&dicht)[2]);
	/// Wie als vierde aan boord is gaat achterin aan bakboord zitten, uit de weg van de riemen.
	std::vector<float> achterin(Lijf& lijf, const std::vector<float>& zat) const;
	/// Waar zijn linker- en rechterhand de riem vasthouden.
	Vector3 greep(int k, int hand) const;

private:
	double t = 0.0, x = 0.5, op = 1.0, plat = 1.0;      // t: s dat ze al bezig zijn met klaarzitten; op: 1 het blad is boven water; plat: 1 het blad ligt plat
	double schuin[2] = {0.2, 0.2};                       // rad, hoe schuin elke riem naar het water wijst
	Stand3 riemen[2], dollen[2];
	std::vector<float> vuist[2];
};

}  // namespace vletspel
