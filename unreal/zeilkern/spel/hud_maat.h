// Grotere tekst en meters tijdens het varen (voorkeur TEKST_MAAT). Elk blok in beeld groeit vanuit zijn eigen hoek, zodat het er niet uit loopt.
// De volle schermen, zoals de lessen en het menu, hebben al grote letters en blijven zoals ze zijn.
#pragma once
#include <vector>

#include "tekenlijst.h"

namespace vletspel {

enum HudPlek { LINKSBOVEN, MIDDENBOVEN, RECHTSBOVEN, LINKSONDER, RECHTSONDER };
constexpr double HUD_RAND = 28.0, HUD_BOVEN = 18.0, HUD_ONDER = 1052.0;      // hier beginnen en eindigen de blokken

/// 1 tot 1,2; op een smal scherm minder, anders lopen de blokken over elkaar.
double hud_maat(double breed);
/// Alles vanaf nummer van in de lijst zo veel groter, vanuit zijn hoek.
void hud_groot(std::vector<MeterDing>& uit, size_t van, HudPlek plek, double breed);
/// Schuift alles vanaf nummer van opzij als een blok daarvan over een paneel links heen valt: rechts en boven zijn de randen van dat paneel.
void naast_paneel(std::vector<MeterDing>& uit, size_t van, double rechts, double boven);
void schaal_dingen(std::vector<MeterDing>& uit, size_t van, double ax, double ay, double maat);

}  // namespace vletspel
