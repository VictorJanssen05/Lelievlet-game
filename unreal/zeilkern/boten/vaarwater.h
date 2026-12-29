// Wat de diepte en de breedte van het vaarwater met de Avontuur doen: in ondiep of smal water moet het water harder langs en onder de romp door.
// Dan remt het meer, draait en schuift hij trager en ligt hij dieper. Ook zijn gewicht en schroef (motorboten.json) komen hier in de berekening.
#pragma once
#include "../bron/lake_data.h"
#include "../bron/wachtschip_physics.h"

namespace boten {

using namespace zeil;

struct Vaarwater {
	static constexpr double ROER_SNEL = deg_to_rad(12.0);      // rad/s: van midden naar vol roer in 3 s (Victor, 2026-12-29: net iets sneller; het was 9 graden per s)
	double diepte = 100.0;       // m water op deze plek
	double breed = 1000.0;       // m van oever tot oever
	double onder_kiel = 100.0;   // m tussen het schip en de bodem, met het inzakken erbij

	/// Eenmalig: gewicht, schroef en rollen van het echte schip.
	static void schip(WachtschipPhysics& b);
	/// Elke stap, voor b.step.
	void werk(WachtschipPhysics& b, const LakeData* plas, double t, double dt);

	/// Zoveel van zijn vaart kost ondiep water (Lackenby 1963): am = m2 grootspant, u in m/s.
	static double vaartverlies(double am, double diep, double u);
	/// Harder dan dit kan een schip niet in een kanaal, in m/s: dan kan het water er niet meer langs terug (Schijf 1949). vol: m2 schip per m2 water.
	static double grens(double vol, double diep);
	/// Zoveel keer meer water beweegt er opzij mee dan in diep water (Ankudinov): bt = breedte / diepgang.
	static double meewater(double diep_op_diepgang, double bt);
	/// m dat hij dieper gaat liggen (ICORELS).
	static double inzakken(double inhoud, double lang, double diep, double u);
};

}  // namespace boten
