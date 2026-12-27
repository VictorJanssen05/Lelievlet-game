// Je eigen vlet in ontvangst nemen en daarna veranderen, met de regels voor naam en nummer (scripts/accounts/speler_profiel.gd en de
// bootnaam uit naam_filter.gd).
#pragma once
#include <string>

#include "../net/naam_filter.h"
#include "eigen_staat.h"

namespace eigen {

constexpr size_t NAAM_LANG = 24;                      // letters
extern const char* const NEUTRAAL;                    // zo heet hij zolang zijn naam niet mag

/// Zonder dubbele spaties en met gewone aanhalingstekens.
std::string nette_bootnaam(const std::string& naam);
/// Leeg als de naam mag, anders wat je tegen de speler zegt. Zonder filter wordt elke naam met gewone tekens goedgekeurd.
std::string bootnaam_oordeel(const net::NaamFilter* filter, const std::string& naam);
/// Een tot en met vier cijfers, als tekst: "007" blijft "007".
bool nummer_mag(const std::string& nummer);

/// Een keer per speler; nee als je al een vlet hebt of als er iets niet mag. Dan verandert er niets.
bool ontvang(Profiel& p, const net::NaamFilter* filter, const std::string& naam, const std::string& nummer, int beslag, int plek);
/// Schade, vuil en vaaruren blijven.
bool wijzig(Profiel& p, const net::NaamFilter* filter, const std::string& naam, const std::string& nummer, int beslag);
bool naam_goed(const EigenVlet& v, const net::NaamFilter* filter);
std::string toon_naam(const EigenVlet& v, const net::NaamFilter* filter);

/// "27-12-2026"
std::string dag_tekst(int64_t tijd);
/// "35 min", "3 uur 5 min"
std::string uren_tekst(double uren);
/// "2 deuken, 1 plek in de lak, wassen", of "niets"
std::string te_doen(const EigenVlet& v);

}  // namespace eigen
