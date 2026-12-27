// Luistert mee met de botsberekening van de boot en maakt daar losse gebeurtenissen van: een klap, of een stuk schuren
// (scripts/physics/schade_meter.gd). Verandert niets aan het varen.
#pragma once
#include <cstdint>
#include <map>
#include <vector>

namespace eigen {

/// Waar je tegenaan komt. RUBBER en verder in de volgorde van HARD in schade_regels.cpp.
enum Stof { HOUT, STAAL, BETON, VLET, BOOT, RUBBER, GROND, STEEN };

struct Klap {
	bool schuur = false;               // langs iets geschuurd in plaats van ertegenaan gevaren
	Stof stof = HOUT;
	double x = 0.0, z = 0.0;           // m, waar op de boot; x = naar voren, z = naar stuurboord
	double nx = 0.0, nz = 0.0;         // de boot uit, naar het ding toe
	bool stoot = false;                // de stootwillen hingen buitenboord
	bool wal = false;                  // op de kant gelopen
	double e = 0.0, stootkracht = 0.0, v = 0.0;      // klap: J die het contact opneemt, N s, en m/s
	double vt = 0.0;                   // klap: m/s langs het ding; schuren: m, met de kant erbij
	double druk = 0.0, weg = 0.0;      // schuren: gemiddeld N, en m
};

class SchadeMeter {
public:
	bool stootwillen = false;          // hangen ze buitenboord?
	/// Eén punt van de romp in contact. deel = 1 / aantal punten dat dit ding raakt, f_n = N op dit punt, (nx, nz) = van het ding naar de boot toe.
	void contact(int64_t wie, Stof stof, double x, double z, double nx, double nz, double vn, double vt, double f_n, double deel, double dt);
	void stap(double dt);              // na elke rekenstap
	/// De boot loopt met v m/s op de grond.
	void wal(bool vooruit, double zij, double v, double massa);
	std::vector<Klap> haal();          // alles sinds de vorige keer
	void wis();
	bool bezig() const { return !open.empty(); }

private:
	struct Contact {
		Stof stof = HOUT;
		double e = 0.0, stoot = 0.0, v = 0.0, x = 0.0, z = 0.0, nx = 0.0, nz = 0.0, vt = 0.0, t = 0.0, duwt = 0.0;
		bool klaar = false;
		double weg = 0.0, druk = 0.0, sx = 0.0, sz = 0.0, snx = 0.0, snz = 0.0, kant = 0.0;
	};
	std::map<int64_t, Contact> open;
	std::vector<Klap> klappen;
	double t = 0.0;
	void meld(Klap k);
};

}  // namespace eigen
