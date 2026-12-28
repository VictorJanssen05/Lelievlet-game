// Vaart zelf een parkoers: naar het volgende punt sturen, kruisen, boeien ronden en aanleggen (scripts/ai/course_autopilot.gd).
// Voor de tests, en om een parkoers voor te doen.
#pragma once
#include "aanlegmanier.h"
#include "../bron/boat_physics.h"
#include "baan.h"

namespace wedstrijd {

class Stuurautomaat {
public:
	static constexpr double KRUIS = 55.0;      // graden van de wind
	/// Stand van roer en zeilen voor BoatPhysics::step.
	Variant stuur(const Poort* doel, const Vector2& plek, BoatPhysics& phys, const EnvState& env, double dt);
	/// Schoot (0 strak, 1 los) bij een windhoek in graden.
	static double schoot(double windhoek);
	/// Waar een speler heen moet sturen, als richting. Naar het midden wijzen gaat van dichtbij mis: dan draait de pijl rond, en de boot erachteraan.
	static Vector2 wijs(const Poort& p, const Vector2& plek);
	bool zoals_godot = false;      // een poortje tegen de wind in dan ook op goed geluk, om de tijden naast Godot te leggen
	int wendingen = 0, gijpen = 0;

private:
	struct Plan {      // voor aanleggen of oppikken
		bool er = false, drijven = false, weg = false, opnieuw = false;
		Vector2 bij, doel, van;
		double rechtdoor = 0.0;             // koers waarmee hij door het poortje ging
		double rest = 0.0, ruim = 0.0;      // m/s die er bij het doel nog in mag zitten, en m speling voor het opdraaien
		double koers = 0.0, kant = 1.0, max_hoek = 0.0, beste = 1e9;
		Poort aanloop;
		bool uit = false;                   // steiger: eerst ruim uitvaren naar het begin van de aanloop
		Vector2 begin;
		Aanlegmanier manier;                // alleen bij hoger wal
		Uitdrijven uitdrijven;              // alleen bij lager wal
		double aanloop_hoek = 0.0;          // rad van de wind
	};
	struct Eind {
		double koers, groot, fok;
		const char* fok_stand;
		double zwaard = 1.0, groot_op = 1.0, fok_op = 1.0;
	};
	double boeg_kant = 0.0, slag_t = 0.0, wend_t = 0.0, fout_som = 0.0, vorige_kant = 0.0, vaart = 0.0, verlijert = 0.0, stil_t = 0.0, wind_ms = 5.0, koers_nu = 0.0;
	bool wendt = false, laatste = false;
	Plan plan;
	struct Lijn {      // de laatste rechte lijn door een poortje tegen de wind in
		Vector2 midden;
		double kant = 0.0;      // 1 = de wind van bakboord
		bool recht = false;
	} lijn;
	std::vector<Vector2> boeien, vorige;      // van het laatste poortje, en van dat ervoor

	double koers_naar(const Poort& p, const Vector2& plek, double koers, double wind, double dt);
	double langs_boeien(const std::vector<Vector2>& boeien, const Vector2& plek, double wil, double wind) const;
	static Vector2 mik(const Poort& p, const Vector2& plek);
	// stuurautomaat_poort.cpp
	static bool tegen_de_wind(const Poort& p, double wind);
	double door_poort(const Poort& p, const Vector2& plek, double koers, double wind, double dt);
	// stuurautomaat_aanleg.cpp
	void maak_plan(const Poort& p, const Vector2& plek, double wind);
	void nog_eens(const Poort& p, const Vector2& plek, double wind);      // mislukt: een drenkeling eerst weer een eind uitvaren
	double remming(double wind) const;
	double wend_vaart() const;
	bool vaar_uit(const Poort& p, const Vector2& plek, double wind);      // ja als hij nog naar het begin van de aanloop moet
	bool aanleg(const Poort& p, const Vector2& plek, double wind, double dt, Eind& uit);
	Variant naar_steiger(const Eind& e, double koers, BoatPhysics& phys, double dt);
};

}  // namespace wedstrijd
