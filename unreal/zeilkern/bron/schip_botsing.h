// Gemaakt uit scripts/physics/schip_botsing.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "lake_data.h"

namespace zeil {

class SchipBotsing {
public:
	// Botsen van een motorschip (Avontuur, Thor) met kade, steigers, boten en de wal: veer + demping + wrijving op
	// punten langs de romp. Alles in bootassen: x = vooruit, y = stuurboord.

	// Punten langs de rand van een romp met lengte `len`, breedte `br` en afgeronde kop en kont over `rond` meter.
	static Variant omtrek(double len_, double br, double rond_voor, double rond_achter, double x_mid = 0.0);
	// -> {x, y, n: kracht en moment, raak: bool, klap: m/s}. `v` = (u, v, r); r positief = naar stuurboord draaien.
	static Variant krachten(const Vector3& pos, const Vector3& f3, const Vector3& s3, const Vector3& v, Variant pts, Variant obstakels, LakeData* lake, double stijf, double demp);
};

}  // namespace zeil
