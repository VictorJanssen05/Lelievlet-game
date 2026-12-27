// Eén les of examen van begin tot eind: de rij opdrachten, de hulp, de fouten en de uitslag. Kent geen beeld.
#pragma once
#include "les_oorzaak.h"
#include "les_opdracht.h"
#include "zeil_hulp.h"

namespace lessen {

/// Ziet dat de punt door de wind ging, en of de boot daarna op de andere boeg wegvaart.
class OverstagMelder {
public:
	void reset() { *this = OverstagMelder(); }
	void stap(double wind_hoek, double dt, Gebeurtenissen& uit);

private:
	bool begonnen = false, bezig = false;
	int kant_was = 0, van_kant = 0;
	double hoek_was = 0.0, duur = 0.0;
};

/// Een steiger van de les, in wereld-XZ.
struct LesSteiger {
	Vector2 a, b, midden, uit;      // uit = van de steiger af, het water op
	bool lagerwal = false;
};

class LesLoop {
public:
	enum Nieuws { NIETS, KLAAR, OPNIEUW, EINDE };      // KLAAR = opdracht af, volgende; OPNIEUW = mislukt; EINDE = les af
	LesLoop(const Variant& les, const Oefenveld& veld, const Variant& oorzaken);
	Variant les;
	Oefenveld veld;
	ZeilHulp hulp;
	LesStand stand;
	std::vector<LesOpdracht> opdrachten;
	int nu = 0, poging = 0;                  // poging telt door over de hele les
	bool af = false;
	std::string nieuws_tip;                  // hoort bij het laatste nieuws

	LesOpdracht& opdracht() { return opdrachten[static_cast<size_t>(std::min(nu, static_cast<int>(opdrachten.size()) - 1))]; }
	const LesOpdracht& opdracht() const { return const_cast<LesLoop*>(this)->opdracht(); }
	/// Zet de boot op het begin van de les.
	void begin(BoatPhysics& phys, EnvState& env, Variant& inp);
	/// Begin waar de boot nu ligt, met de zeilen zoals ze staan (oefenen bij een ponton).
	void begin_hier(BoatPhysics& phys, EnvState& env, Variant& inp);
	/// Deze opdracht opnieuw, vanaf de plek waar hij begon. Te hard aangelegd kost een punt.
	void opnieuw(BoatPhysics& phys, EnvState& env, Variant& inp);
	void stoot(double v) { stoten.push_back({"stoot", v}); }
	/// Na elke rekenstap van de boot.
	Nieuws stap(BoatPhysics& phys, EnvState& env, const Variant& inp, double dt);

	std::vector<LesSteiger> steigers() const;
	/// Afstand tot de steiger voor de hulp, of INF.
	double tot_steiger() const;
	/// Hoort stilliggen bij deze opdracht?
	bool stil_mag() const;
	double gemiddeld() const;                // 0..3 punten
	int sterren() const;
	bool geslaagd() const;
	/// De belangrijkste oorzaak van de hele les: die van de opdracht met de minste punten.
	Oorzaak oorzaak() const;
	/// Hooguit n verschillende verbeterpunten.
	std::vector<std::string> tips(size_t n = 2) const;

private:
	struct Begin { Vector2 p; double rel = 0.0, u = 0.0, groot = 1.0, fok = 1.0; };
	Variant oorzaken;
	OverstagMelder melder;
	Gebeurtenissen stoten;
	Begin terug;                             // waar je opnieuw begint als het misgaat
	LesOorzaak zoeker;
	std::vector<std::string> gezien;         // fouten van deze opdracht waarvan de oorzaak al gezocht is
	double giek = 0.0, strak = 0.0;          // kant waar de giek stond, en s sinds de schoot binnen was
	double dichtst = GD_INF, lag_stil = 0.0;
	bool was_bij = false;
	void leg_neer(BoatPhysics& phys, EnvState& env, Variant& inp, const Begin& waar);
	void begin_opdracht();
	void gijpen(double dt, Gebeurtenissen& uit);
	void zoek_oorzaak(LesOpdracht& o, double wind, double dt);
	void waardoor(LesOpdracht& o, const std::string& fout, double wind);
	bool gemist(const LesOpdracht& o, double dt);
};

}  // namespace lessen
