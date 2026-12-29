// Het terrein van Maasgroep 18 voor de botenkar: de helling, de botenloods, en waar muren staan (scripts/world/maasgroep_site.gd).
// Plekken zijn (a, d) in m: a langs de kade, d het water op; de kade ligt op d = 0.
#pragma once
#include <cmath>
#include <vector>

#include "../wal/loopkaart.h"

namespace helling {

struct Plek { double a = 0.0, d = 0.0; };
struct Vak { double a0, a1, d0, d1; };                    // hier staat iets massiefs
struct Lijn { double a1, d1, a2, d2, r; };                // een muur, of de kiellijn van een boot
struct Stand { double a = 0.0, d = 0.0, hoek = 0.0; };    // van de kar; hoek 0 = zoals op de rails, het sleepoog naar het land

extern const std::vector<Vak> VAKKEN;                     // muren.cpp
extern const std::vector<Lijn> MUREN;

constexpr double KADE = 0.70;                             // m boven het water
constexpr double SLIP_A = 20.9, SLIP_EIND = -0.4, SLIP_STEIL = 0.16, SLIP_SPOOR = 0.75;
constexpr double GEUL_A0 = 18.5, GEUL_A1 = 22.5, GEUL_D0 = -14.0;      // het haventje met de helling
constexpr double MAST_D = -20.35;                         // de vlaggenmast, midden tussen de rails
constexpr double LOODS_A0 = 2.3, LOODS_A1 = 13.3, LOODS_D0 = -20.7, LOODS_D1 = -11.0, DEUR_D0 = -17.6, DEUR_D1 = -13.8, LOODS_VLOER = 0.05;
constexpr int PLEKKEN = 3;
extern const Stand LOODS_PLEK[PLEKKEN];                   // van achter naar voren

inline double afstand(const Plek& p, const Plek& q) { return std::hypot(p.a - q.a, p.d - q.d); }
/// Van p tot het midden van de lijn, zonder zijn straal.
double tot_lijn(const Plek& p, const Lijn& l);
/// Hoogte van het beton van de helling.
double slip_h(double d);

class Terrein {
public:
	double nul[2] = {}, langs[2] = {}, uit[2] = {};       // waar (0, 0) ligt op de kaart, en de richting van a en d
	const vletspel::Loopkaart* kaart = nullptr;
	bool deur_open = false, boven = false;                // boven: wie nu loopt, staat op het balkon (balkon.h)
	std::vector<Lijn> los;                                // boten in de loods, en de kar als hij op het erf staat
	std::vector<Lijn> wijk;                               // de boot die jij duwt: anderen lopen daar omheen, zelf zit je eraan vast

	void naar_kaart(const Plek& p, double& x, double& z) const;
	Plek naar_terrein(double x, double z) const;
	/// Kompaskoers (rad) van een richting op het terrein.
	double koers(double da, double dd) const;
	/// Loopt hier een muur, hek of boot, met zoveel m ruimte eromheen?
	bool geblokt(const Plek& p, double ruim) const;
	/// Staat hier de boot die geduwd wordt?
	bool boot_hier(const Plek& p, double ruim) const { for (const Lijn& l : wijk) if (tot_lijn(p, l) < ruim + l.r) return true; return false; }
	/// De tegels van de kade en het terrein, geen steiger.
	bool kade(const Plek& p) const;
	/// Tegels of steiger onder je voeten.
	bool vloer(const Plek& p) const;
	/// Het water van de helling: hier houdt de grove oever van de kaart een boot niet tegen.
	bool geul(double x, double z) const;
	/// m boven het water waar je op loopt, en voor Loopkaart::hoger hoeveel de vloer van de loods boven de tegels ligt.
	double hoogte(const Plek& p) const;
	double hoger(double x, double z) const { return hoogte(naar_terrein(x, z)) - KADE; }
	/// Voor Loopkaart::anders: 1 muur, 0 geen muur, -1 zoals op de kaart.
	int muur(double x, double z) const;
};

}  // namespace helling
