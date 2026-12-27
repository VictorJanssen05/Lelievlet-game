// Gemaakt uit scripts/academy/root_cause_analyzer.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "boat_physics.h"

namespace zeil {

class RootCauseAnalyzer {
public:
	// Diepe oorzaakanalyse (Root-Cause & Impact-Ranked Feedback Engine).
	//
	// Herkent uit de volledige vaartrace (en niet alleen het eindmoment!) zowel de meest voorkomende
	// praktijkfouten als verborgen onderliggende oorzaken voor Hogerwal (M11), Lagerwal (M12) en
	// MOB (M14), gekalibreerd op 1118 6-DOF simulaties (2 / 3 / 4–5 Bft + vlagen):
	//
	//   Hogerwal:
	//     - Verlijeren NA de overstag (bijsturen bij aanspringen / vol roer / lang bak / lij)
	//     - Verlijeren BIJ HET UITVAREN van de lijn (helemaal los onder kritische snelheid / zigzag / lij / knijpen)
	//     - Te VROEG overstag (waardoor 2e overstag nodig is, of niet in 1 slag te bezeilen)
	//     - Te LAAT overstag (waardoor te ruime lijn & te hoge snelheid / harde botsing)
	//     - Verborgen: doodvallen in de overstag (te weinig aanloopvaart), zeilbalans (alleen grootzeil/fok los),
	//       fok vergeten over te zetten (te lang bak), abrupte late opschieter, zwaard omhoog, voorin zitten.
	//   Lagerwal:
	//     - Al UIT DE WIND draaien tijdens grootzeil laten zakken (fok strak / al afvallen)
	//     - Niet BOVEN HET MIKPUNT de manoeuvre beginnen (te vroeg of te laat langs steiger indraaien)
	//     - Opdraai VERPESTEN (te laat, te vroeg, half roer, of te ver doordraaien voorbij parallel)
	//     - Verborgen: geen fok bak (stuurloos wegdrijven), fok veel te vroeg gestreken (geen roerwerking),
	//       te dicht bij lagerwal beginnen, grootzeil/fok nog gehesen.
	//   MOB:
	//     - Niet SNEL GENOEG afvallen (fase 1: geen bak, grootzeil niet los, zacht roer, gewicht aan lij)
	//     - Te VER of NIET VER GENOEG doorvaren voor de wind (fase 2: < 2L te krap vs > 4,5L te grote lus)
	//     - Fouten in inschatting DWARSPEILING (te vroeg < 76° -> niet te bezeilen/knijpen; te laat > 104° -> te ruim & te snel)
	//     - Aan-de-windse lijn uitvaren fouten (gelijk aan hogerwal: verlijeren na overstag, verlijeren op sliplijn,
	//       zeilen helemaal los onder kritische snelheid, knijpen, zwaard omhoog, voorin, te laat remmen)
	//     - Verborgen: onbedoeld doorgijpen in fase 1, oploeven met losse zeilen (doodvallen in fase 2->3).
	//
	// Scenario-triage (altijd max 3 punten, gesorteerd op hoogste verbeterwinst):
	//   - 'speed_only': bij harde botsing (bv. 7 km/u + 3 m naast mikpunt) -> ALLEEN snelheid & WAAROM, géén locatie!
	//   - 'root_cause': bij onderliggende aanloop-/overstag-/verlijerfout -> echte oorzaak bovenaan, kleine symptomen weg.
	//   - 'polish': bij nette aanleg (WSA 4 / EV-B / EV-C) -> fijne afstelling.

	static constexpr double TRACE_INTERVAL_S = 0.15;
	// Voegt één compact sample toe aan een manoeuvre-trace array.
	static void record_sample(Variant trace, double t, BoatPhysics& phys, EnvState& env, Variant inp, double dock_dist = -1.0, double along_signed = 0.0, double target_dist = -1.0, double target_rel_angle_deg = -1.0);
	// Extraheert rijke upstream-fase-metrics uit de volledige trace voor alle 11 praktijkfouten + verborgen fouten.
	static Variant summarize_trace(Variant trace, double wind_ms = 5.0);
	// Hoofdfunctie: geeft een gesorteerde, getriageerde diagnose terug:
	//   { "mode": "speed_only" | "root_cause" | "polish", "primary_focus": String, "items": Array[Dictionary] }
	static Variant diagnose_dock(Variant m, Variant trace_summary);
	// Diagnose voor MOB (M14): herkent fase 1 (afvallen), fase 2 (raklengte), fase 3 (dwarspeiling)
	// én fase 4 (alle hogerwal-sliplijnfouten!), getriageerd & max 3 punten op impact.
	static Variant diagnose_mob(Variant m, Variant trace_summary);
	static Variant _item(const std::string& id, int64_t impact, const std::string& cause_type);
	// Zwaarste oorzaak eerst; gelijke blijven op volgorde.
	static void _sorteer(Variant items);
	static Variant _eerste(Variant items, int64_t n);
};

}  // namespace zeil
