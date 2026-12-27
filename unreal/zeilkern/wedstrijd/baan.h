// Een parkoers of wedstrijdbaan: startlijn, poortjes, boeien, aanlegplekken en drenkelingen (scripts/gameplay/course_loader.gd).
#pragma once
#include <string>
#include <vector>

#include "../bron/lake_data.h"

namespace wedstrijd {

using namespace zeil;

constexpr double BOEI_STRAAL = 0.45;

struct Steiger {
	Vector2 a, b;
	double r = 0.9;
};

struct Poort {
	enum Soort { START, POORT, BOEI, FINISH, AANLEG, DRENKELING } soort = POORT;
	std::string naam;
	Vector2 midden, richting;           // richting: zo vaar je erdoor
	double breed = 18.0;
	Vector2 links, rechts;              // de twee boeien, of de uiteinden van het aanlegvak
	// boei
	bool bakboord = true;               // de boei blijft links van je
	double straal = 45.0, draai = 200.0;      // m en graden
	// aanleggen
	bool aan_bakboord = true;           // aan die kant van de boot ligt de steiger
	Vector2 normaal;                    // van de steiger het water in
	double lengte = 8.0, diepte = 3.0, max_hoek = 25.0, wacht = 3.0;
	bool beide_kanten = false;
	std::string wal;                    // hoger, lager of langs
	bool heeft_steiger = false;
	Steiger steiger;
	double aanloop = 12.0;              // m, voor de stuurautomaat: zo ver ervoor al recht liggen

	bool is_lijn() const { return soort == START || soort == POORT || soort == FINISH; }
};

struct Baan {
	std::string id, naam, uitleg;
	int groep = 0, volgorde = 0;
	double wind_van = 0.0, wind = 4.5;  // kompas (rad) en m/s
	int64_t toeval = 1337;
	Vector2 start;
	double koers = 0.0;                 // kompas (rad)
	std::vector<Poort> poorten;
	std::vector<Steiger> steigers;
	double boei_straf = 5.0;            // s
	double drie = 0.0, twee = 0.0, een = 0.0, limiet = 900.0;      // s
	std::string fout;                   // leeg = te varen
	std::vector<std::string> fouten, let_op;      // alles wat er mis is, en boeien vlak bij de kant; voor wie zelf een parkoers maakt

	/// thuis = de startplek van de kaart; de meeste parkoersen liggen daaromheen.
	static Baan lees(const Variant& d, const Vector2& thuis, const LakeData* plas);
	/// Van de boot langs alle punten, m.
	double lengte() const;

private:
	void mis(const std::string& wat);
};

/// Kompaskoers (rad, 0 = noord) naar een richting op de kaart (x = oost, y = zuid), en terug.
inline Vector2 richting_van(double kompas) { return Vector2(std::sin(kompas), -std::cos(kompas)); }
inline double kompas_van(const Vector2& d) { return fposmod(std::atan2(getal(d.x), -getal(d.y)), GD_TAU); }
inline Vector2 rechts_van(const Vector2& d) { return Vector2(-d.y, d.x); }
double afstand_lijnstuk(const Vector2& p, const Vector2& a, const Vector2& b);
/// 67,4 s wordt 1:07,4
std::string tijd_tekst(double s);
/// Met een komma.
std::string komma(double v, int cijfers);

}  // namespace wedstrijd
