// Alle onderdelen waar vlet_binnen.h uit bestaat. Een nieuw onderdeel in VletSpel::Binnen: zet zijn .h hier.
#pragma once
#include <cmath>
#include <unordered_map>

#include "../boten/motorboten.h"
#include "../boten/wachtschip.h"
#include "../boten/sleep.h"
#include "../boten/vloot.h"
#include "../boten/zeilen.h"
#include "../bron/boat_physics.h"
#include "../wal/avontuurdek.h"
#include "../wal/scheepsdek.h"
#include "../wal/stappen.h"
#include "baan_scherm.h"
#include "deining.h"
#include "film.h"
#include "instel_scherm.h"
#include "klanken.h"
#include "klem.h"
#include "les_scherm.h"
#include "routekaart.h"
#include "overboord.h"
#include "plas.h"
#include "rib_gevoel.h"
#include "ponton_scherm.h"
#include "schootloop.h"
#include "drenkeling.h"
#include "buurman.h"
#include "praters.h"
#include "sluiswacht.h"
#include "spetters.h"
#include "stand3.h"
#include "tuig.h"
#include "vlet_spel.h"
#include "hozer.h"
#include "riemen.h"
#include "roeier.h"
#include "wrikker.h"
#include "wolken.h"
#include "stootwillen.h"
#include "zwaardhand.h"
#include "zeil_tips.h"
#include "zwanen.h"

namespace vletspel::rif {
/// m van het hart van de giek tot de buitenkant van het doek eromheen, met m meter doek gerold; langs: m achter het voorlijk (vlet_rif.cpp).
double dikte(double m, double langs);
}
