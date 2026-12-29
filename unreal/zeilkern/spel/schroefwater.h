// Het witte, woelige water achter een draaiende schroef (scripts/render/schroefwater.gd en shaders/schroefwater_kaart.gdshader).
// Elke 0,12 s laat elke schroef een pakketje water achter, met de snelheid die hij eraan gaf. Daar tekenen we een lint van op een
// kaart van bovenaf; het watermateriaal leest die (Content/Python/plas/schroef.py). Gewone C++ zonder de zeilkern.
#pragma once
#include <cstdint>
#include <string>
#include <vector>

namespace vletspel {

/// Per soort boot: schroefmaat, halve breedte van het spoor en van de boot (m), trekkracht bij stilstand (N), hoe wit het wordt,
/// s tot het schuim grotendeels weg is, en s tot de bellen bovenkomen.
struct SchroefSoort {
	const char* boot;
	double d, half, romp, vol, wit, bubbel, boven;
};
/// Leeg (nullptr) als deze boot geen schroef heeft.
const SchroefSoort* schroefsoort(const std::string& boot);

/// Wat een schroef nu doet.
struct Straal {
	double x = 0.0, z = 0.0;             // waar hij zit, m op de kaart
	double vx = 0.0, vz = 0.0;           // m/s die hij het water geeft
	double wit = 0.0, glad = 0.0;        // 0..1
	bool terug = false;                  // hij slaat achteruit
};
/// kracht: N, + duwt de boot vooruit; rx, rz: waar vooruit is voor deze schroef; vaart: m/s vooruit.
Straal straal(const SchroefSoort& s, double x, double z, double kracht, double rx, double rz, double vaart);
/// Stuwkracht van een buitenboordmotor. gas: -1..1.
double kracht_buitenboord(const SchroefSoort& s, double gas, double vaart);
/// Stuwkracht uit de schroefkromme van een schip. n: omwentelingen per s, d: schroefmaat, va: m/s van het water bij de schroef.
double kracht_schip(double hendel, double neutraal, double n, double va, double d, double kt0, double j_t);

class Schroefwater {
public:
	static constexpr int MOTOREN = 8, ZEILERS = 6;       // zeilboten: de jouwe en vijf anderen, elk met drie linten (vlet_kielzog.cpp)
	static constexpr int BOEGEN = MOTOREN + 3 * ZEILERS + 2;     // na de twee schuiven van een sluis (vlet_sluis.cpp) de boeg van elke motorboot, twee linten
	static constexpr int ROEREN = BOEGEN + 2 * MOTOREN;      // de helft van het schroefwater die het roer van een schip opzij buigt
	static constexpr int SLOEPEN = 2, SLOEP = ROEREN + MOTOREN;      // de sloepen van andere mensen, elk ook met drie linten
	static constexpr int BOTEN = SLOEP + 3 * SLOEPEN;
	static constexpr int N = 768;                 // punten per zijde van de kaart
	static constexpr double TEXEL = 0.16;         // m
	static constexpr int BANEN = 16;              // stroken van de kaart; die mogen tegelijk getekend worden

	Schroefwater();
	/// Elk beeld een keer voor elke boot met een schroef; boot is een vast nummer onder BOTEN.
	void volg(int boot, const SchroefSoort& s, const Straal& q, double dt);
	/// Daarna: de tijd loopt door.
	void verder(double dt);
	void wis();
	/// Legt de kaart om dit punt. Ja: teken daarna elke baan een keer. Nee: de vorige is nog goed (hij ligt stil in de wereld).
	bool begin(double x, double z);
	/// Rekent met de stand van het laatste begin(), dus het mag op de achtergrond terwijl volg() en verder() doorgaan. Pas daarna weer begin().
	void baan(int nr);
	/// Vier bytes per punt: wit schuim, glad gewoeld water, kolken, en niets.
	const std::vector<uint8_t>& kaart() const { return uit; }
	bool aan() const { return iets; }             // staat er iets op de kaart?
	double hoek_x() const { return ox; }
	double hoek_z() const { return oz; }

private:
	static constexpr int PAKJES = 128;
	struct Pakje { double x, z, t, vx, vz, wit, glad, meters; bool terug, vol; };
	struct Rij {
		std::vector<Pakje> ring;                  // nieuwste op kop
		int kop = 0;
		double sinds = 0.0, laatst = -1e9, vorig_x = 0.0, vorig_z = 0.0, meters = 0.0, wit = 0.0, glad = 0.0, vx = 0.0, vz = 0.0;
		bool leeg = true;
		SchroefSoort soort{};
	};
	/// Een punt op het lint: plek op de kaart (in beeldpunten), en wat er tussen de punten verloopt.
	struct Hoek { double x, y, dwars, meters, oud, half, wit, glad; };
	struct Drie { Hoek h[3]; int boot; double onder, boven; };
	Rij rij[BOTEN];
	std::vector<Drie> driehoeken;             // hiermee en met soorten rekent baan(): die verandert volg() niet
	SchroefSoort soorten[BOTEN]{};
	std::vector<uint8_t> uit;
	double klok = 0.0, getekend = -1.0, ox = 0.0, oz = 0.0;
	bool iets = false;

	void leg_lint(int boot);
	void vul(const Drie& d, int y0, int y1);
};

}  // namespace vletspel
