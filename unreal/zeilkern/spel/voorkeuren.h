// Wat de speler instelt voor alle tochten: rondkijken, geluid en wat er in beeld staat (scripts/core/voorkeuren.gd).
// De toetsen staan in toetsen.h, het scherm om het te veranderen in instel_scherm.h. Unreal bewaart de regel (VletInstellen.cpp).
#pragma once
#include <string>
#include <vector>

namespace vletspel {

enum Voorkeur { KIJK_SNELHEID, KIJK_OMGEKEERD, BEELDHOEK, TRILLEN, MUIS_STUREN, VOL_ALLES, VOL_NATUUR, VOL_MOTOR, VOL_EFFECT, VOL_MUZIEK, RADIO_AAN, IN_BEELD, HULP_KORT, MELDINGEN, SNELHEID_IN, VAARREGELS, SPETTERS, WINDSTREPEN, TEKST_MAAT, KAARTJE, ANDERE_BOTEN, LESSEN_OPEN, FPS_TELLER, ONTWIKKEL, RIB_TURBO, VOORKEUREN };
enum { INSTEL_KIJKEN, INSTEL_GELUID, INSTEL_BEELD, INSTEL_BEGELEIDER, INSTEL_GROEPEN };

struct VoorkeurSoort {
	enum Vorm { SCHUIF, AANUIT, KEUZE } vorm;
	const char* id;              // zo wordt hij bewaard
	int groep;
	const char* naam;
	const char* uitleg;
	double vast;                 // de standaard
	double min = 0.0, max = 1.0, stap = 1.0;
	std::vector<const char*> opties = {};      // bij KEUZE, voor 0, 1, 2
	int alleen_bij = -1;         // staat alleen op het scherm als deze voorkeur aan is
	const char* eenheid = "%";   // bij SCHUIF: procenten van 1, of het getal zelf met dit erachter
};
const VoorkeurSoort& voorkeur(Voorkeur v);

double wil(Voorkeur v);
inline bool wil_aan(Voorkeur v) { return wil(v) > 0.5; }
/// Staat deze nu op het scherm Instellingen?
bool voorkeur_te_zien(Voorkeur v);
void zet_voorkeur(Voorkeur v, double w);
/// Een stap verder: een schuif stopt aan het eind, de rest begint weer vooraan.
void stap_voorkeur(Voorkeur v, int stap);
/// "80%", "Aan" of de naam van de keuze.
std::string voorkeur_tekst(Voorkeur v);
void herstel_voorkeuren(int groep);

/// Hoeveel de camera draait bij een beweging van de muis of de stick: maal de gekozen snelheid.
void kijk_maat(double& opzij, double& op);

/// Hoe breed je kijkt (de FOV), in graden van links naar rechts. breder: wat de RIB er bij hard varen bij doet (Meters::kijk_breder).
double beeldhoek(double breder);

/// Hoe hard iets klinkt, 0..1: alles maal VOL_NATUUR, VOL_MOTOR, VOL_EFFECT of VOL_MUZIEK.
inline double volume(Voorkeur v) { return wil(VOL_ALLES) * wil(v); }

/// Alles wat van de standaard afwijkt, ook de toetsen; om te bewaren.
std::string instel_regel();
void lees_instellingen(const std::string& regel);

/// Staan de toetsen in beeld? Kort: alleen als je net bent in- of uitgestapt. De toets H gaat altijd voor.
class ToetsHulp {
public:
	/// waarin: een ander getal voor zeilen, lopen en elke motorboot. druk: H.
	bool volg(double dt, int waarin, bool druk);

private:
	int was = -1;
	double t = 0.0;
	bool aan = false, uit = false;      // met H gekozen
};

}  // namespace vletspel
