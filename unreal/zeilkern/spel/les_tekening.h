// Bewegend plaatje bij de uitleg van een les: een bootje van bovenaf dat de manoeuvre voordoet. De wind komt van boven.
// Wat er te zien is, staat bij de kaart in data/leerlijn/*.json ("tekening"):
//   pad / pad2   route van de boot (en een tweede boot), punten in een vak van -8..8, y omhoog = de wind in
//   schoot       "los" = de zeilen wapperen          zeil   "neer" = geen zeil
//   steiger, boei, pop   plek van een steiger, boei of drenkeling        geul   breedte van de vaargeul
//   vlaag        plek van een windvlaag              achteruit, vaan, koersen
//   onderdeel    "mast", "giek", "grootzeil", "fok", "roer", "schoot" of "zwaard": de boot van opzij
#pragma once
#include "../bron/gd.h"
#include "tekenlijst.h"

namespace vletspel {

/// Tekent in het vak op x, y van b bij h; t = seconden sinds het plaatje opkwam.
void les_tekening(Doek& uit, const zeil::Variant& d, double x, double y, double b, double h, double t);

}  // namespace vletspel
