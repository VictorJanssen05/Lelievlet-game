// De hemel boven de plas: waar de zon op dit uur echt staat, en welke stapelwolken er bij dit weer drijven.
// Tekenen doen VletDag.cpp (zon en belichting) en VletWolken.cpp (de wolken).
#pragma once
#include "uitleg.h"

namespace vletspel {

/// Graden boven de horizon, en graden op het kompas.
struct ZonStand { double hoogte = 0.0, kant = 0.0; };
/// Boven Rotterdam, half juli. uur: zoals op de klok (zomertijd), 17.5 is half zes.
ZonStand zonstand(double uur);

struct Wolkendek {
	double bedekking = 0.0;      // deel van de lucht, 0..1
	double onder = 0.0, dik = 0.0;      // m
	double dicht = 0.0;          // hoeveel licht een meter wolk tegenhoudt
	double stops = 0.0;          // zoveel lichter hoort het beeld: onder veel wolken is het buiten donkerder
};
Wolkendek wolkendek(double bft);

/// Schuift de wolken in dt seconden een stuk op. van: waar de wind beneden vandaan komt (graden), ms: hoe hard. y is hoe ver de wolken van vorm veranderd zijn.
void drijf(Punt& p, double van, double ms, double dt);

}
