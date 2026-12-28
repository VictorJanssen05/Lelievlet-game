// Een wedstrijd tegen computerboten: aftellen, hun route over de baan, uitwijken en de stand (scripts/gameplay/wedstrijd_mode.gd).
#pragma once
#include <memory>

#include "../boten/schipper.h"
#include "../boten/vloot.h"
#include "baanloop.h"
#include "voorrang.h"

namespace wedstrijd {

struct Tegenstander {
	int boot = 0;                              // welke van boten::VLOOT
	std::string naam;
	boten::Schipper schipper;
	std::unique_ptr<BaanLoop> loop;
	int poort = -1;                            // waar hij heen onderweg is; -1 = wacht op de start
	double tijd = -1.0;                        // s met straf, of -1
	int keren = 0;                             // zo vaak miste hij deze boei al
	double opzij = 0.0, achter = 20.0;         // m: waar hij door een poort gaat, en zijn aanloop
};

/// Plek n achter de startlijn van een wedstrijdbaan.
Vector2 startplek(const Baan& baan, int n);

class Race {
public:
	static constexpr int MAX_BOTEN = 4;
	static constexpr double AFTELLEN = 30.0;   // s
	/// eigen: de boot van de speler (boten::VLOOT); de tegenstanders krijgen de andere.
	Race(const Baan& b, int aantal, EnvState& env, const LakeData* plas, int eigen = boten::DRAAK);

	/// De computerboten een stap verder. speler doet mee met uitwijken.
	void stap(double dt, const Vaartuig& speler);
	double tot_start() const { return AFTELLEN - klok; }
	double tijd() const { return maxf(0.0, klok - AFTELLEN); }      // s sinds de toeter
	bool gestart() const { return klok >= AFTELLEN; }

	struct Regel { std::string naam; double tijd; size_t poort; double nog; bool jij; };
	/// Wie voor ligt staat bovenaan.
	std::vector<Regel> stand(const BaanLoop& speler, const Vector2& plek) const;
	/// Plek n achter de startlijn; 0 is de speler.
	Vector2 startplek(int n) const { return wedstrijd::startplek(baan, n); }
	std::vector<Vaartuig> vaartuigen() const;

	const Baan baan;
	double voorsprong = 0.0;                   // s: zoveel later dan de speler starten de computerboten
	std::vector<Tegenstander> boten;

private:
	EnvState& env;
	const LakeData* plas;
	double klok = 0.0, kijk_t = 0.0;

	void laat_wijken(const Vaartuig& speler);
	// race_route.cpp
	void wacht_rondje(Tegenstander& a);
	void stuur(Tegenstander& a);
	void schuif_op(Tegenstander& a) const;
	bool in_de_wind(const Vector2& d) const;
	Vector2 bezeild(const Vector2& d) const;
	Vector2 heen(size_t i) const;
	Vector2 aanloop(const Tegenstander& a, double kant) const;
	std::vector<Vector2> over_een_boeg(const Tegenstander& a, double kant) const;
	std::vector<Vector2> punten(const Tegenstander& a, size_t i) const;
};

}  // namespace wedstrijd
