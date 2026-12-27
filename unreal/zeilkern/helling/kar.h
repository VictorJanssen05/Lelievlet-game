// De botenkar op de rails van de helling: trekken, laten zakken en wanneer de boot droog staat (scripts/gameplay/helling_mode.gd, helling_kar.gd).
#pragma once
#include "terrein.h"

namespace helling {

constexpr double D_ONDER = -2.0, D_BOVEN = -16.9;         // midden van de kar: klaar onder water, en op de kant
constexpr double AS = 1.2, HOOG = 0.62, WIEL_R = 0.27;    // m van het midden tot een as; bovenkant van de balken; wielen
constexpr double OOG_X = -1.36, OOG_Y = 0.50;             // het sleepoog, in de assen van de kar
constexpr double TOUW_LANG = 11.0;                        // m van de kar tot de voorste trekker
constexpr double NAAST = 0.62;                            // m naast het hart van de rails: daar staat de vlaggenmast

/// Maten van de boot die erop staat.
struct Boot { double kiel, kg, drijf, half_lang; };       // kiel: onderkant in de boot; drijf: hoogte van de leeg drijvende boot
extern const Boot VLET, SCHOUW;

struct Assen { double voor, achter; };                    // hoogte van het beton onder de as aan de landkant en die aan de waterkant
Assen assen(double d);
/// Deel van het gewicht dat op de balken rust: 0 drijft, 1 is helemaal uit het water.
double gelicht(double d, const Boot& boot);
/// Ligt een boot hier goed boven de kar? recht: cosinus van de hoek met de rails.
bool boven_de_kar(const Plek& p, double recht, double vaart);
/// Plaats i aan het touw (0 = jij), om en om links en rechts ervan.
Plek trekplek(int i, double kar_d);

class Kar {
public:
	enum Klaar { NIETS, BOVEN, ONDER };
	double d = D_ONDER, v = 0.0;                          // v in m/s, + = de kant op
	bool vast = false;                                    // de boot hoort bij de kar
	bool droog = false;                                   // en rust op de balken: dan rekent de natuurkunde niet mee
	bool trekt = false;                                   // jij hebt het touw vast
	bool boeg_land = true;
	double kracht = 0.0;                                  // hoe hard er getrokken wordt, 0..1

	/// N om de kar hier omhoog te krijgen.
	double nodig(double op, const Boot& boot) const;
	/// Een stap verder. wil: > 0,2 trekken, < -0,2 laten zakken. Zegt of hij net boven of onder aankomt.
	Klaar rij(double dt, double wil, int trekkers, const Boot& boot);
	/// Hoogte van het midden van de boot op de kar, en hoe schuin hij staat (rad, + = kant van het land omhoog).
	double boot_y(const Boot& boot, double& schuin) const;
	/// Komt de boot al (of nog) van het water?
	bool rust(const Boot& boot) const;

private:
	double fase = 0.0;
};

}  // namespace helling
