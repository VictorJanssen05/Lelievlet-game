// De hemel boven de plas: waar de zon op dit uur echt staat, en welke stapelwolken er bij dit weer drijven.
// Tekenen doen VletDag.cpp (zon en belichting) en VletWolken.cpp (de wolken).
#pragma once
#include "uitleg.h"

namespace vletspel {

/// Graden boven de horizon, en graden op het kompas.
struct ZonStand { double hoogte = 0.0, kant = 0.0; };
/// Boven Rotterdam, half juli. uur: zoals op de klok (zomertijd), 17.5 is half zes.
ZonStand zonstand(double uur);

/// Hoeveel keer het zonlicht in de wolken. De lucht kleurt een lage zon warm, en dikke stapelwolken worden daarvan bruingeel.
/// Dit haalt er het grootste deel weer uit, even licht; bij zonsopkomst en schemering blijft de kleur zoals hij is.
struct Wolkkleur { double r = 1.0, g = 1.0, b = 1.0; };
/// wit: hoeveel van de kleur eruit gaat, 0 niets en 1 alles.
Wolkkleur wolkkleur(double zonhoogte, double wit = 0.75);

/// Hoeveel keer het licht van de lucht zelf. Bij avondzon mengt Unreal het warm van de horizon en het blauw erboven tot groen; dit maakt er warm van.
/// Met een hoge zon, en bij zonsopkomst en schemering, blijft de lucht zoals hij is. warm: 0 niets, 1 gewoon.
Wolkkleur luchtkleur(double zonhoogte, double warm = 1.0);

struct Wolkendek {
	double bedekking = 0.0;      // deel van de lucht, 0..1
	double onder = 0.0, dik = 0.0;      // m
	double dicht = 0.0;          // hoeveel licht een meter wolk tegenhoudt
	double stops = 0.0;          // zoveel lichter hoort het beeld: onder veel wolken is het buiten donkerder
};
Wolkendek wolkendek(double bft);

/// Schuift de wolken in dt seconden een stuk op. van: waar de wind beneden vandaan komt (graden), ms: hoe hard. y is hoe ver de wolken van vorm veranderd zijn.
void drijf(Punt& p, double van, double ms, double dt);

/// Hoe gras, riet en blad buigen. x en z: waar de wind heen gaat (lengte 1); sterk: 1 is windkracht 4; weg: zoveel m zijn de vlagen al over het land getrokken.
struct Plantenwind { double x = 0.86, z = 0.51, sterk = 1.0, weg = 0.0; };
void waai(Plantenwind& w, double van, double bft, double ms, double dt);

}
