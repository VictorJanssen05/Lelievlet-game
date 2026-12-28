// Wanneer een tip komt en weer gaat, en wat er dan staat. De grenzen zijn die van Godot (scripts/ui/hud_controller.gd, update_hud).
#include "zeil_tips.h"

#include <cmath>

#include "../lessen/les_stand.h"
#include "meterbeeld.h"
#include "pad_namen.h"
#include "toetsen.h"

namespace vletspel {

using namespace zeil;

namespace {

constexpr double TRAAG = 2.0;           // s, zo lang telt een beweging mee
constexpr double BLIJFT = 3.0;          // s, zo lang staat een tip er minstens
constexpr double TERUG = 0.75;          // pas onder dit deel van de grens is het weer goed
constexpr double KLEM_NA = 5.0, KLEM_STIL = 0.25;      // s stil tegen iets aan; m/s
constexpr double VLAAG_AAN = 1.15, VLAAG_UIT = 1.08;

constexpr double WIND_NA = 5.0, WIND_STIL = 0.45, WIND_HOEK = 38.0;      // s, m/s, graden: stil in de wind
constexpr double SCHOOT_NA = 10.0, TE_LOS = 0.32, TE_STRAK = 0.42;        // s, en hoe ver de schoot van de goede stand af mag zijn

constexpr double WRIK_NA = 25.0, WRIK_TRAAG = 0.6, WRIK_HOEK = 60.0;      // s, m/s, graden: wrikken tegen harde wind in komt bijna niet vooruit

}  // namespace

void ZeilTips::kijk(const ZeilKoers& k, double vaart, double dt) {
	const double hoek = std::fabs(k.rel), goed = lessen::LesStand::goede_schoot(hoek);
	const auto tel = [&](double& t, bool zo) { t = k.er && zo ? t + dt : 0.0; };
	tel(wind_t, hoek < (wind_t > WIND_NA ? WIND_HOEK + 8.0 : WIND_HOEK) && vaart < (wind_t > WIND_NA ? WIND_STIL * 1.5 : WIND_STIL));
	tel(los_t, k.ruimte && hoek > 45.0 && k.schoot > goed + TE_LOS);
	tel(strak_t, k.ruimte && hoek > 80.0 && k.schoot < goed - TE_STRAK);
	const bool traag = hoek < WRIK_HOEK && vaart < (tip == ZeilTip::WRIKT_TEGEN ? WRIK_TRAAG * 1.4 : WRIK_TRAAG);      // slingeren mag: hij telt terug in plaats van op nul
	wrik_t = !k.wrikt ? 0.0 : clampf(wrik_t + (traag ? dt : -2.0 * dt), 0.0, WRIK_NA + 5.0);
}

void ZeilTips::stap(const zeil::BoatPhysics& vlet, bool vaart, double vlaagsterkte, double dt, bool klem, const ZeilKoers& koers) {
	in_vlaag = vaart && vlaagsterkte > (in_vlaag ? VLAAG_UIT : VLAAG_AAN);
	if (!vaart) {
		*this = ZeilTips();
		return;
	}
	const double deel = 1.0 - std::exp(-dt / TRAAG);
	helling += (std::fabs(vlet.phi) - helling) * deel;
	stamp += (rad_to_deg(vlet.pitch) - stamp) * deel;
	giek += ((vlet.boom_in_water ? 1.0 : 0.0) - giek) * deel;
	drift += ((vlet.board_load > 1.0 && vlet.u > 0.3 ? 1.0 : 0.0) - drift) * deel;
	stil = klem && vlet.afduw_t > 0.0 && std::hypot(vlet.u, vlet.v) < KLEM_STIL ? stil + dt : 0.0;
	kijk(koers, std::hypot(vlet.u, vlet.v), dt);
	staat += dt;
	const auto over = [&](ZeilTip t, double waarde, double grens) { return waarde > grens * (tip == t ? TERUG : 1.0); };
	const ZeilTip nieuw = stil > KLEM_NA ? ZeilTip::KLEM
			: over(ZeilTip::GIEK, giek, 0.4) ? ZeilTip::GIEK
			: over(ZeilTip::HELLING, helling, 0.45) ? ZeilTip::HELLING
			: over(ZeilTip::BOEG_DIEP, -stamp, 1.8) ? ZeilTip::BOEG_DIEP
			: over(ZeilTip::SPIEGEL_DIEP, stamp, 2.0) ? ZeilTip::SPIEGEL_DIEP
			: wind_t > WIND_NA ? (tip == ZeilTip::IN_WIND_LINKS || tip == ZeilTip::IN_WIND_RECHTS ? tip : koers.rel < 0.0 ? ZeilTip::IN_WIND_LINKS : ZeilTip::IN_WIND_RECHTS)      // niet steeds een andere kant op
			: los_t > SCHOOT_NA ? ZeilTip::TE_LOS
			: strak_t > SCHOOT_NA ? ZeilTip::TE_STRAK
			: wrik_t > WRIK_NA ? ZeilTip::WRIKT_TEGEN
			: over(ZeilTip::DRIJFT_AF, drift, 0.7) ? ZeilTip::DRIJFT_AF : ZeilTip::GEEN;
	if (nieuw == tip || (tip != ZeilTip::GEEN && staat < BLIJFT)) return;
	tip = nieuw;
	staat = 0.0;
}

std::string zeiltip_tekst(const Meters& m, const MeterVraag& v) {
	const auto doe = [&](const std::string& wat, Actie a, const char* pad) { return wat + ": " + (v.controller ? *pad ? pad_tekst(pad) : "houd " + pad_naam(PAD_L3) + " vast" : toets_naam(a)); };
	switch (m.zeiltip) {
		case ZeilTip::GIEK: return doe("De giek sleept door het water. Schoot aantrekken", GROOT_AAN, "RT");
		case ZeilTip::HELLING: return doe("Je helt te veel. Grootschoot vieren", GROOT_VIER, "RB");
		case ZeilTip::BOEG_DIEP: return doe("De boeg ligt te diep. Bemanning naar achteren", BEM_ACHTER, "");
		case ZeilTip::SPIEGEL_DIEP: return doe("De achterkant ligt te diep. Bemanning naar voren", BEM_VOOR, "");
		case ZeilTip::DRIJFT_AF: return m.zwaard < 0.5 ? doe("Je drijft opzij weg. Zwaard omlaag", ZWAARD_OP_NEER, "B") : "Te weinig vaart: je drijft opzij weg";
		case ZeilTip::KLEM: 
			if (m.wrikt || m.roeit) return "Je ligt klem. Houd " + (v.controller ? pad_tekst("LT") : toets_naam(GROOT_VIER)) + " vast om af te duwen";
			return "Je ligt klem. Strijk de zeilen om af te duwen: " + (v.controller ? "houd " + pad_naam(PAD_L3) + " vast en kies Wrikken" : toets_naam(HIJS_GROOT) + " en " + toets_naam(HIJS_FOK));
		case ZeilTip::IN_WIND_LINKS:
		case ZeilTip::IN_WIND_RECHTS: {      // met de fok bak draait de boeg het snelst weg
			const bool links = m.zeiltip == ZeilTip::IN_WIND_LINKS;
			const std::string stuur = std::string("naar ") + (links ? "links" : "rechts") + (v.controller ? std::string() : ": " + toets_naam(links ? ROER_BB : ROER_SB));
			if (!m.fok_op || m.fok_bak) return "Je ligt stil in de wind. Stuur " + stuur;
			return "Je ligt stil in de wind. Fok bak: " + (v.controller ? pad_tekst("A") : toets_naam(FOK_OVER)) + ", en stuur " + stuur;
		}
		case ZeilTip::TE_LOS: return doe("Je zeil staat te los. Schoot aantrekken", GROOT_AAN, "RT");
		case ZeilTip::TE_STRAK: return doe("Je zeil staat te strak. Schoot vieren", GROOT_VIER, "RB");
		case ZeilTip::WRIKT_TEGEN:
			if (!m.brug.empty()) return "Tegen deze wind in wrik je niet onder de brug door. Minder wind: " + (v.controller ? "houd " + pad_naam(PAD_L3) + " vast" : toets_naam(WIND_MINDER));
			return "Tegen de wind in wrik je langzaam. Zeilen hijsen en kruisen: " + (v.controller ? "houd " + pad_naam(PAD_L3) + " vast" : toets_naam(HIJS_GROOT) + " en " + toets_naam(HIJS_FOK));
		case ZeilTip::GEEN: break;
	}
	return "";
}

std::string zeilstand_tekst(const Meters& m, const MeterVraag& v) {
	if (!m.grootzeil_op && !m.fok_op && m.vast == 0) {      // zonder zeilen drijf je maar wat, dus staat erbij hoe je verder komt
		if (m.roeit) return "";
		const std::string wrik = "Zeilen neer. Wrikken: " + (v.controller ? pad_tekst("RT") : toets_naam(GROOT_AAN)), houd = ": houd " + pad_naam(PAD_L3) + " vast";
		if (v.controller) return wrik + (m.kan_roeien ? ". Hijsen of roeien" : ". Hijsen") + houd;
		return wrik + ". Hijsen: " + toets_naam(HIJS_GROOT) + " en " + toets_naam(HIJS_FOK) + (m.kan_roeien ? ". Roeien: " + toets_naam(ROEIEN_OM) : "");
	}
	std::string uit;
	const auto erbij = [&](bool is_zo, const std::string& wat) {
		if (is_zo) uit += (uit.empty() ? "" : ", ") + wat;
	};
	erbij(m.zwaard < 0.5, "zwaard omhoog");
	erbij(!m.grootzeil_op, "grootzeil neer");
	erbij(m.grootzeil_op && m.rif > 0, "rif " + std::to_string(m.rif));
	erbij(!m.fok_op, "fok neer");
	erbij(m.fok_op && m.stormfok, "stormfok");
	if (!uit.empty()) uit[0] = static_cast<char>(uit[0] - 'a' + 'A');
	return uit;
}

}  // namespace vletspel
