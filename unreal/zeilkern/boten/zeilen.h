// De zeilen van een lichte boot: grootzeil in twee stukken, fok, en wat ze met elkaars wind doen (scripts/physics4/p4_sails.gd).
#pragma once
#include "profiel.h"

namespace boten {

constexpr double GIEK_MAX = 1.45;              // rad

struct Zeilen {
	Kracht onder, boven, fok, onder_los;       // onder_los = zonder invloed van de fok
	double fok_stand = 0.0, wind_van = 0.0;    // schijnbare wind, 0 = van voren, + = stuurboord
	double giek_moment = 0.0, fok_moment = 0.0;
};
/// bak: 0 = de fok hangt vrij, -1 of 1 = vastgehouden aan die kant.
Zeilen zeilen(const Vaart& st, double giek, double giek_v, double fok, double fok_v, int bak, const Vector3& wind);

}  // namespace boten
