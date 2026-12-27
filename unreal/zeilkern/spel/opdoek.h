// Gestreken zeilen netjes opgedoekt: de fok als een rol achter de voorstag, het grootzeil gevouwen tussen giek en gaffel. Alleen voor het beeld.
#pragma once
#include "../bron/gd.h"

namespace vletspel::opdoek {

/// 0: het zeil staat of komt naar beneden, 1: het is opgedoekt. hijs loopt van 0 (gestreken) tot 1.
double dicht(double hijs);

/// Een punt van het gevouwen grootzeil; voet ligt op de giek en kop onder de gaffel, u loopt naar achteren en v naar boven.
zeil::Vector3 groot(const zeil::Vector3& voet, const zeil::Vector3& kop, double u, double v);

/// Hoe hoog het onderlijk op de giek ligt, in m boven zijn hart. Een losse broek hangt bij het zeilen vrij, maar ligt opgedoekt op het hout.
inline double op_giek(bool losse_broek, double hoog) { return losse_broek ? 0.042 : hoog; }

/// Waar de bovenkant van het gevouwen grootzeil ligt boven voet. langs: zo ver naar achteren, in lengtes van de gaffel; die kan veel korter zijn dan
/// de giek (de schouw), en daarachter ligt er een dunnere rol op de giek. gaffel is het punt daar onder de gaffel, of zijn eind.
zeil::Vector3 bovenkant(const zeil::Vector3& voet, const zeil::Vector3& gaffel, double langs);

/// Waar de rol van de fok ophoudt: vlak voor de mast, of eerder als het onderlijk korter is.
zeil::Vector3 fok_eind(const zeil::Vector3& hals, double onderlijk, double mast_x);

/// Een punt van de opgerolde fok.
zeil::Vector3 fok(const zeil::Vector3& hals, const zeil::Vector3& eind, double u, double v);

/// Hoe hoog leuver i (vanaf 1) boven de hals zit als de fok beneden is: ze liggen op elkaar.
inline double leuver(int i) { return 0.005 + 0.021 * i; }

}  // namespace vletspel::opdoek
