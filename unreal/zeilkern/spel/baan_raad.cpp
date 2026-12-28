// Wat je bij een steiger of een drenkeling nu moet doen, in een paar woorden: wanneer de zeilen los gaan en wanneer je opdraait. De
// boot remt nauwelijks, dus wie dat pas bedenkt als hij er is, botst.
#include <cmath>

#include "baan_spel.h"
#include "toetsen.h"

namespace vletspel {

using namespace zeil;
using namespace wedstrijd;

static constexpr double STRIJK = 45.0;               // m voor een steiger aan lager wal gaat het grootzeil neer
static constexpr double REST = 0.35, REM = 0.075;    // m/s bij het doel, en erbij per m ervoor: sneller is te hard
static constexpr double STRIJK_FOK = 13.0;           // m: de wind blaast hem er dan vanzelf heen
static constexpr double POGING = 15.0, MIS = 12.0;     // m: zo dichtbij heb je het geprobeerd, en zoveel verder weg is het mislukt
static constexpr double DICHTBIJ = 9.0;              // m: nu langs de steiger gaan liggen

std::string BaanSpel::aanwijzing() const {
	const Poort* p = loop ? loop->doel() : nullptr;
	if (!p || (p->soort != Poort::AANLEG && p->soort != Poort::DRENKELING)) return "";
	const Vector2 naar = p->midden - plek();
	const double ver = naar.length(), v = std::hypot(phys.u, phys.v), groot = getal(inp["sheet"]), fok = getal(inp["jib_sheet"]);
	const bool groot_op = getal(inp["main_hoist"]) > 0.5, fok_op = getal(inp["jib_hoist"]) > 0.5, steiger = p->soort == Poort::AANLEG;
	if (steiger && p->wal == "lager" && groot_op && ver < STRIJK) return "Strijk het grootzeil: {groot_strijk}";
	if (steiger && p->wal == "lager" && fok_op && ver < STRIJK_FOK) return "Strijk ook de fok: {fok_strijk}";
	if (steiger && !groot_op && !fok_op && v < 0.2 && ver > 2.0) return "Wrik verder: {schoot_aan}";
	if (v > REST + REM * ver) {
		if (groot_op && groot < 0.9) return "Zeilen los: {schoot_los}";
		if (fok_op && fok < 0.9) return "Fok los: {fok_los}";
	}
	if (steiger && ver < DICHTBIJ) {
		const double krom = wrapf(std::atan2(getal(p->richting.x), -getal(p->richting.y)) - koers(), -GD_PI, GD_PI);
		if (absf(krom) > deg_to_rad(15.0)) return std::string("Stuur naar ") + (krom > 0.0 ? "rechts" : "links") + ", langs de steiger";
	}
	if (steiger && !samen && dichtst < POGING && ver > dichtst + MIS) return "Niet gelukt? Begin opnieuw: {opnieuw}";
	return "";
}

/// Onthoudt hoe dicht je bij de steiger kwam: wie terugdrijft tegen de wind in kan beter opnieuw beginnen dan terugkruisen.
void BaanSpel::meet_poging() {
	const Poort* p = loop ? loop->doel() : nullptr;
	const int bij = p && p->soort == Poort::AANLEG ? static_cast<int>(loop->volgende) : -1;
	if (bij != dichtst_bij) dichtst = 1e9;
	dichtst_bij = bij;
	if (bij >= 0) dichtst = minf(dichtst, plek().distance_to(p->midden));
}

}  // namespace vletspel
