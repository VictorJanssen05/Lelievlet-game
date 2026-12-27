// De drie wedstrijdbanen op het water leggen, passend bij de wind en de plas (scripts/gameplay/wedstrijd_baan.gd).
#pragma once
#include <functional>

#include "baan.h"

namespace wedstrijd {

enum RaceSoort { OP_EN_NEER, DRIEHOEK, RONDJE, RACES };
constexpr double ACHTER_LIJN = 35.0;           // m, eerste rij startplekken
/// Ligt daar iets waar je tegenaan vaart (steigers, palen)?
using Bezet = std::function<bool(const Vector2&)>;

/// Een baan bij deze wind (kompas, rad); fout is gevuld als er geen past.
Baan race_baan(RaceSoort soort, const LakeData& plas, const Bezet& bezet, const Vector2& thuis, double wind_van);

}  // namespace wedstrijd
