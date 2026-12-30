// Waar je in een motorboot kunt zitten als je meevaart: plekken op de banken en drijvers zoals ze in het model staan, en hoe iemand daar zit.
#pragma once
#include <span>
#include <string>

#include "aan_boord.h"
#include "../wal/lijf.h"
#include "plek3.h"

namespace vletspel {

/// In de assen van de boot, m vanaf zijn nulpunt.
struct Zitje {
	Vector3 plek;             // de bovenkant van de bank, onder zijn heupen
	double links = 0.0;       // graden naar links vanaf de boeg: daar kijkt hij heen
	double voet = 0.45;       // zo ver staan zijn enkels voor zijn heupen
	double vloer = 0.0;       // hoogte waar zijn voeten staan
};

/// De plekken naast die van de stuurman, in de volgorde waarin ze vol raken. Leeg: hier zijn geen banken.
std::span<const Zitje> zitjes(const std::string& sleutel);
constexpr int ZITJES_MEEST = 5;

/// Hoe iemand daar zit; zo: iemand die in de vlet op een bank zit met zijn handen op zijn benen.
AanBoord::Stand zit_op(Lijf& lijf, const AanBoord::Stand& zo, const Zitje& z);

/// De schipper van de Aphrodite: hij staat voor het eind van de helmstok, met zijn rechterhand erop en zijn linker los. zo: iemand die staat (Thor).
AanBoord::Stand aan_helmstok(Lijf& lijf, const AanBoord::Stand& zo);

}  // namespace vletspel
