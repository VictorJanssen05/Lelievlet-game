// Wrikken in beeld: de riem door het wrikgat in de spiegel, en de stuurman die er staand achterin mee heen en weer zwaait
// (BoatBuilder.update_wrik en _wrikker). Hoe hard de boot ervan gaat rekent bron/boat_physics.cpp.
#pragma once
#include <vector>

#include "../wal/lijf.h"
#include "plek3.h"
#include "vlet_spel.h"

namespace vletspel {

class Wrikker {
public:
	/// Een beeld verder. aan: de zeilen zijn neer en hij is los. wrik -1..1: hoe hard, onder nul achteruit. stuur: het roer, -1..1.
	void volg(double dt, bool schouw, bool aan, double wrik, double stuur);
	/// Een lage brug: 1 is zo laag als hij kan.
	void duik(double f) { diep = f; }
	/// Er is iets anders te zien dan een riem die op de banken ligt.
	bool bezig() const { return klaar > 0.0; }
	/// Rad: zo ver ligt de giek met de gestreken zeilen naar bakboord, zodat hij er met zijn riem langs kan.
	double giek_opzij() const;
	/// De riem, in de assen van de boot; zonder te wrikken ligt hij op de banken.
	Stand3 riem() const { return plek; }
	static Stand3 rust(bool schouw);
	/// De stuurman, van hoe hij zat naar hoe hij staat te wrikken. dicht: houdingen waarin zijn linker- en zijn rechterhand een vuist maken.
	std::vector<float> sta(double dt, const Lijf& mal, const std::vector<float>& zat, const std::vector<float>* const (&dicht)[2]);
	/// Waar zijn handen de riem vasthouden: links en rechts.
	const Vector3& hand(int k) const { return grip[k]; }

private:
	double klaar = 0.0, slag = 0.0, fase = 0.0, kant = 1.0, diep = 0.0;      // klaar: 0 de riem ligt op de banken, 1 hij wrikt
	bool is_schouw = false;
	Stand3 plek;
	Vector3 grip[2], as;                                         // as: van het handvat naar het blad
	Lijf lijf;
	bool heeft_lijf = false;
	std::vector<float> vuist[2];
};

}  // namespace vletspel
