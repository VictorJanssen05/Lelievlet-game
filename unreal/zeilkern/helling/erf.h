// De botenkar los van de rails: over het erf duwen, door de schuifdeuren, en parkeren in de botenloods (scripts/gameplay/loods_mode.gd).
#pragma once
#include "kar.h"

namespace helling {

constexpr int RESERVE_PLEK = 0, VRIJE_PLEK = 1;           // van LOODS_PLEK: hier staat in het begin de reservevlet, en hier komt jouw boot daarnaast
constexpr int DUWERS = 5;                                 // zoveel scouts kunnen er meeduwen
/// De kant van het sleepoog bij deze hoek.
inline Plek voorkant(double hoek) { return {std::sin(hoek), -std::cos(hoek)}; }
/// De kiellijn van een boot, voor botsen.
Lijn kiellijn(const Stand& s, const Boot& boot);
/// Hoogte van een boot op de kar of op bokken.
inline double boot_hoogte(const Boot& boot) { return KADE + HOOG - boot.kiel; }

class Erf {
public:
	enum Klaar { NIETS, GEPARKEERD, OP_RAILS, OP_DE_KAR };
	Stand kar{SLIP_A, D_BOVEN, 0.0};
	double v = 0.0, gereden = 0.0;                        // m/s, en m sinds het begin (voor de wielen)
	bool vrij = false;                                    // de kar staat los, met de boot erop
	bool duwt = false;                                    // jij duwt hem
	int plek = -1;                                        // waar je boot in de loods staat, -1 = niet
	bool omgedraaid = false;                              // net op de rails gezet: de boeg wijst nu de andere kant op

	/// Past de boot op de kar hier? De romp mag nergens tegenaan, de wielen moeten op de tegels staan.
	static bool past(const Terrein& t, const Stand& s, const Boot& boot);
	/// Een stap duwen. rijden en sturen -1..1, sturen + = naar links. Gaat hij naar de loods, dan schuift iemand de deuren open.
	void rij(double dt, double rijden, double sturen, int helpers, Terrein& t, const Boot& boot);
	bool in_loods() const { return kar.a < 10.9 && kar.d > LOODS_D0 && kar.d < LOODS_D1; }
	bool bij_rails() const { return afstand({kar.a, kar.d}, {SLIP_A, D_BOVEN}) < 2.6 && std::fabs(std::sin(kar.hoek)) < 0.8; }

	/// De laatste meters schuiven ze met de hand; onderweg botst hij niet.
	bool schuift() const { return doet != NIETS; }
	void parkeer(int nr);
	void op_rails();
	void haal(int nr);                                    // van deze plek
	void stop() { doet = NIETS; vrij = false; }
	/// Een stap schuiven. Zegt wat er klaar is.
	Klaar schuif(double dt);
	/// Plaats i om de kar: 0 ben jij, achteraan.
	Plek duwplek(int i) const;
	/// Waar plaats i heen kijkt: vooruit, en wie ernaast loopt schuin naar de boot.
	Plek duwkijk(int i) const;
	/// Waar je staat als het schuiven klaar is.
	Plek eindplek(double& hoek) const;

private:
	Klaar doet = NIETS;
	Stand van, naar;
	double t = 0.0, duur = 1.0;
	int doel = -1;
	void begin_schuif(Klaar wat, const Stand& heen);
};

}  // namespace helling
