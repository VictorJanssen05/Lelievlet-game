// Wat er tijdens het varen op het scherm staat, als lijst van lijnen, vlakken en teksten. Unreal tekent de lijst (VletMeters.cpp).
#pragma once
#include <string>
#include <vector>

#include "tekenlijst.h"
#include "vlet_spel.h"

namespace vletspel {

struct MeterVraag {
	double breed = 1920.0;
	bool uitleg = false;              // de toetsen erbij
	bool pad_open = false;            // het actiewiel of de knoppenkaart staat eroverheen: dan geen toetsen
	bool controller = false;          // de speler stuurt met een controller
	bool schuiven = false;            // bedien_paneel.h staat in beeld: daar staan de schoten dan
	bool les = false;                 // in een zeilles: de les zegt zelf wat je moet doen
	std::string bericht;              // net veranderd
	int fps = 0;                      // 0 = niet tonen
};

/// Naam boven een computerboot (race_beeld.cpp); boot: welke van boten::VLOOT; x en y op het scherm, de naam komt er net boven.
std::vector<MeterDing> naambordje(const std::string& naam, uint32_t kleur, double x, double y, double breed = 0.0);
/// De uitleg van de toetsen links onder (toets_hulp.cpp).
void toets_hulp(Doek& d, const Meters& m, bool controller);
/// De boot van boven met de wind erbij, midden op mx, my; schijnbaar: ook de wind die je aan boord voelt (windroos.cpp).
void windroos(Doek& d, const Meters& m, double mx, double my, bool schijnbaar);
/// Het scherm bij het klussen: vizier, de spullen onderaan, en wat de plek nodig heeft (klus_hud.cpp).
std::vector<MeterDing> klus_scherm(const KlusStand& s, double breed, bool controller);
/// De zeiltip in woorden, met de toets of de knop erbij; leeg = niets te melden (zeil_tips.cpp).
std::string zeiltip_tekst(const Meters& m, const MeterVraag& v);
/// Wat er anders staat dan gewoon: "Zwaard omhoog, rif 1"; leeg = alles gewoon.
std::string zeilstand_tekst(const Meters& m, const MeterVraag& v);
/// De waarschuwing in een RIB, en de klok van 0 naar 40 km per uur; leeg = niets (rib_gevoel.cpp).
std::string rib_tekst(const Meters& m, const MeterVraag& v);
std::string sprint_tekst(const Meters& m);
std::vector<MeterDing> meterbeeld(const Meters& m, const MeterVraag& v);

}  // namespace vletspel
