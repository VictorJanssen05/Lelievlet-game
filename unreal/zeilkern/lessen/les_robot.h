// Vaart een opdracht voor met dezelfde knoppen als de speler: roer, twee schoten, fok over en zeilen strijken. Voor "Kijk mee",
// en voor de test die controleert dat elke les en elk examen te halen is.
#pragma once
#include "les_opdracht.h"

namespace lessen {

constexpr double ROBOT_ROER = 0.47;      // zoveel roer geeft de robot hooguit

class LesRobot {
public:
	/// Geeft terug hoeveel roer (-1..1); zet de schoten in inp. nr = de hoeveelste opdracht (en poging) dit is.
	double stuur(Variant& inp, int nr, const LesOpdracht& o, const LesStand& s, const BoatPhysics& phys, double dt);

private:
	double kant = 0.0;                 // boeg waarover we kruisen (teken van rel)
	double wend = 0.0, wend_t = 0.0;   // bezig met overstag naar deze kant
	double rak = 0.0, som = 0.0, t = 0.0;
	double over = 49.0;                // peiling van het doel waarbij we overstag gaan
	int fase = 0, bezig_met = -1;
	double mik_kant = 0.0;
	bool weg = false;                  // eerst een stuk van de steiger af
	struct Vaart {
		Variant& inp;
		const LesOpdracht& o;
		const LesStand& s;
		const BoatPhysics& phys;
		double dt;
	};
	static void schoten(const Vaart& w, double groot, double fok, double snel = 1.0);
	static void trim(const Vaart& w);
	static void regel(const Vaart& w, double wil);
	double houd(const Vaart& w, double rel);
	double wending(const Vaart& w);
	double ga(const Vaart& w, const Vector2& naar, double half = GD_INF, double hx = 0.0);
	double gijpend(const Vaart& w, double r) const;
	double overstag(const Vaart& w);
	double gijp(const Vaart& w);
	double deins(const Vaart& w) const;
	double aanleg(const Vaart& w);
	double opnieuw(const Vaart& w, const Vector2& doel);
	double aanloop(const Vaart& w, const Vector2& mik);
	double op_lijn(const Vaart& w, const Vector2& mik);
	double opschieter(const Vaart& w);
	double lagerwal(const Vaart& w);
	double drenkeling(const Vaart& w);
	double afvaart(const Vaart& w);
};

}  // namespace lessen
