// De zeilen en zwaarden van zeeschouw Aphrodite: gaffelgrootzeil, fok en kluiver, en aan elke kant een zwaard.
// Anders dan bij de vlet (sail_vlm, sail_cloth) rekent dit per zeil met een tabel van lift en weerstand bij de hoek tussen doek en wind.
// Oppervlak, midden en draailijn van elk zeil, en de maten van een zwaard, komen uit haar 3D-model (gereedschap/aphrodite/zeilplan.py, "zeilen" in motorboten.json).
#pragma once
#include <array>
#include <functional>

#include "../bron/gd.h"

namespace boten {

using namespace zeil;

class Zeiltuig {
public:
	enum Nr { GROOT, FOK, KLUIVER, ZEILEN };
	/// Wat de bemanning wil. hijs en zwaard 0..1; schoot 0 (binnen) .. 1 (helemaal gevierd).
	struct Wens {
		std::array<double, ZEILEN> hijs{}, schoot{1.0, 1.0, 1.0};
		double zwaard = 0.0;
	};
	struct Zeil {
		double a = 0.0, y = 0.0, x_as = 0.0, arm = 0.0;      // m2, hoogte van het midden, de lijn waar het om draait en hoe ver het midden daarachter zit
		double op = 0.0, hoek = 0.0, snel = 0.0;             // hoe ver gehesen, stand van de giek of schoothoek in rad (+ = naar stuurboord), rad/s
		double invalshoek = 0.0, bol = 0.0;                  // rad; -1..1 hoe vol het staat en naar welke kant, voor het beeld
		Vector3 kracht;
	};
	Wens wens;
	static constexpr double HIJS_S = 50.0;                   // s voor alles samen, met drie man (schatting)
	/// Hoe ver zeil nr gehesen is als het hele werk op stand 0..1 is; nr ZEILEN is de boegspriet, die eerst omlaag moet.
	static double deel(int nr, double stand);
	/// Halve wind en hoger gaat het zwaard aan lij neer.
	static bool zwaard_neer(double stand, double giek) { return stand > 0.5 && absf(giek) < 1.2; }

	void lees(const Variant& maten, double zwaartepunt);
	/// wind(p): schijnbare wind op een punt van de boot; alles in de assen van de boot. zij: snelheid door het water van een punt x (m/s naar voren en naar stuurboord).
	void stap(const std::function<Vector3(const Vector3&)>& wind, const std::function<Vector2(double)>& zij, double rol, double dt);
	void strijk();                                           // alles meteen weg
	void zet(double stand, double giek);                     // alles meteen zo

	const Zeil& zeil(int nr) const { return zeilen[static_cast<size_t>(nr)]; }
	bool staat() const;                                      // er is een zeil gehesen
	double zwaard() const { return neer; }
	/// De schoten zoals een goede bemanning ze zet bij deze schijnbare wind.
	void trim(double wind_hoek);

	Vector3 kracht, moment;                                  // N en N m om het zwaartepunt, van de zeilen
	Vector3 zwaard_kracht;                                   // N, van het zwaard aan lij
	double zwaard_x() const { return zw_x; }
	double zwaard_y() const { return zw_y; }

	/// Lift en weerstand van een zeil bij een hoek van 0 tot 180 graden (in rad) tussen doek en wind, zonder de weerstand van de lift zelf.
	static Vector2 grijpt(double hoek);
	/// Grootste hoek van de giek of schoothoek uit het midden bij deze schoot, in rad.
	static double uit_midden(int nr, double schoot);

private:
	std::array<Zeil, ZEILEN> zeilen{};
	double kg_y = 0.0, slank = 2.0, neer = 0.0, zw_a = 0.0, zw_x = 0.0, zw_y = 0.0, zw_cl = 0.0;
};

}  // namespace boten
