// Alle toetsen van het spel op een plek, en wat de speler eraan veranderde (scripts/input/toetsen.gd).
// Een toets heet hier zoals in Unreal: "A", "Left", "SpaceBar". Welke er ingedrukt is leest VletInvoer.cpp uit.
// Escape ligt vast: daarmee kom je altijd in het menu.
#pragma once
#include <string>
#include <vector>

namespace vletspel {

enum Actie {
	ROER_BB, ROER_SB, ROER_MIDDEN, GROOT_AAN, GROOT_VIER, FOK_AAN, FOK_VIER, FOK_OVER, ZWAARD_OP_NEER, HIJS_GROOT, HIJS_FOK, REVEN, STORMFOK_OM, STOOTWILLEN, HOZEN, WRIKKEN_OM, ROEIEN_OM, SCOUTS_OM, OEFENEN,
	UITZIT_AUTO, UITZIT_BB, UITZIT_SB, BEM_VOOR, BEM_ACHTER, PIEKEVAL_MIN, PIEKEVAL_PLUS, ONDERLIJK_MIN, ONDERLIJK_PLUS, LEIOOG_MIN, LEIOOG_PLUS,
	UITLEG_PIJLEN, UITLEG_DRUK, UITLEG_STROOM, UITLEG_PUNTEN, UITLEG_METEN, UITLEG_GRAFIEKEN,
	LOOP_VOOR, LOOP_ACHTER, LOOP_LINKS, LOOP_RECHTS, RENNEN, BUKKEN, SPRINGEN, GEBRUIKEN, KIES_VORIGE, KIES_VOLGENDE, LIJN_STRAK, LIJN_LOS,
	GAS_VOORUIT, GAS_ACHTERUIT, STUUR_BB, STUUR_SB, MOTOR_IN, MOTOR_UIT, HOORN_TOETS, STUURHUT_TOETS, LANDVAST_1, LANDVAST_2, LANDVAST_3, LANDVAST_4, AFDUWEN, ANKER_TOETS, KETTING_TOETS,
	IN_UIT, VASTMAKEN, SLEPEN, OPNIEUW_TOETS, SLUIS_TOETS, NAAR_MOTORBOOT, WIND_MEER, WIND_MINDER, WIND_DRAAIEN, CAMERA_TOETS, KAART_TOETS, WIEL_TOETS, HULP_TOETS, STIL, DAGDEEL, ROEPEN,
	ACTIES
};

/// Een blad van het scherm Toetsen. plek: waar deze toetsen gelden (ZEILEN | WAL | MOTORBOOT); alleen daar kunnen ze elkaar in de weg zitten.
struct ToetsGroep {
	const char* naam;
	unsigned plek;
};
enum { GROEP_ZEILEN, GROEP_TRIM, GROEP_UITLEG, GROEP_WAL, GROEP_MOTOR, GROEP_ALTIJD, TOETSGROEPEN };
extern const ToetsGroep TOETSGROEP[TOETSGROEPEN];

int groep_van(Actie a);
/// Wat de actie doet, voor in het scherm.
std::string actie_naam(Actie a);
/// De toets die de speler nu heeft, leeg = geen.
const std::string& toets_van(Actie a);
/// Dezelfde toets zoals hij op het scherm staat: "Spatie".
std::string toets_naam(Actie a);
std::string toets_naam(const std::string& toets);
/// Alle toetsen die nu werken: ook de pijltjes, zolang die niet ergens anders voor zijn.
std::vector<std::string> toetsen_van(Actie a);
/// Gaat omhoog bij elke wijziging.
int toetsen_versie();

/// Geeft een andere toets. Was die al bezet, dan krijgt de andere actie jouw oude toets; geeft terug welke acties daardoor veranderden.
std::vector<Actie> zet_toets(Actie a, const std::string& toets);
void herstel_toetsen();
/// Alleen wat afwijkt, om te bewaren: "groot_aan=T hozen=".
std::string toetsen_regel();
void lees_toetsen(const std::string& regel);

/// Zet {schoot_aan} en zo in de uitleg van een les om in de toets of de knop van de controller.
std::string met_toetsen(std::string zin, bool controller);

}  // namespace vletspel
