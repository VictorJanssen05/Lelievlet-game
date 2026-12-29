// Links onder in beeld: welke toets en welke knop van de controller wat doet, bij het zeilen, lopen en in een motorboot.
#include <cmath>
#include <initializer_list>

#include "meterbeeld.h"
#include "pad_namen.h"
#include "toetsen.h"

namespace vletspel {

using namespace kleur;

namespace {

struct Regel {
	std::string toets, pad, wat;      // pad: de naam op een Xbox-controller
};

/// De toetsen van een paar acties naast elkaar: "A  D".
std::string samen(std::initializer_list<Actie> acties, const char* ertussen = "  ") {
	std::string uit;
	for (const Actie a : acties) uit += (uit.empty() ? "" : ertussen) + toets_naam(a);
	return uit;
}

void overal(std::vector<Regel>& r, const Meters& m, bool wiel = true) {
	if (m.samen) r.push_back({toets_naam(ROEPEN), wiel ? "L3" : "", "roepen naar de anderen"});
	r.push_back({toets_naam(CAMERA_TOETS), "Y", "camera"});
	r.push_back({toets_naam(KAART_TOETS), wiel ? "L3" : "", "kaartje"});
	r.push_back({"Esc", "Menu", "menu"});
	r.push_back({toets_naam(HULP_TOETS), "", "uitleg weg"});
}

std::vector<Regel> varen(const Meters& m) {
	std::vector<Regel> r = {{samen({ROER_BB, ROER_SB}), "stick", "sturen"}, {samen({GROOT_AAN, GROOT_VIER}), "RT  RB", "grootschoot strak, los"}, {samen({FOK_AAN, FOK_VIER}), "LT  LB", "fokkenschoot strak, los"}, {toets_naam(GROOT_VIER), "LT", "afduwen van de kant"},
			{toets_naam(FOK_OVER), "A", "fok over"}, {toets_naam(ZWAARD_OP_NEER), "B", "zwaard"}, {toets_naam(VASTMAKEN), "X", "vastmaken, los"}, {toets_naam(SLEPEN), "L3", "sleepboot roepen"}, {toets_naam(IN_UIT), "X", "uitstappen als je vastligt"},
			{toets_naam(OPNIEUW_TOETS), "L3", "opnieuw"}, {toets_naam(SCOUTS_OM), "L3", "scouts aan boord"}, {samen({ROEIEN_OM, WRIKKEN_OM}), "L3", "roeien, wrikken"}, {toets_naam(NAAR_MOTORBOOT), "L3", "naar een RIB, en terug"},
			{toets_naam(UITLEG_PIJLEN), "L3", "krachtpijlen (en " + samen({UITLEG_METEN, UITLEG_GRAFIEKEN, UITLEG_DRUK, UITLEG_STROOM, UITLEG_PUNTEN}, " ") + ")"}, {"", "L3", "vasthouden: alle knoppen"}};
	overal(r, m);
	return r;
}

std::vector<Regel> lopen(const Meters& m) {
	std::vector<Regel> r = {{samen({LOOP_VOOR, LOOP_LINKS, LOOP_ACHTER, LOOP_RECHTS}, ""), "stick", "lopen"}, {toets_naam(RENNEN), "B", "rennen"}, {toets_naam(SPRINGEN), "A", "springen"},
			{toets_naam(BUKKEN), "LT", "bukken"}, {toets_naam(IN_UIT), "X", "instappen bij je boot"}, {toets_naam(GEBRUIKEN), "RB", "deur, touw of kar"}, {toets_naam(VASTMAKEN), "LB", "landvast los, vast"}, {toets_naam(NAAR_MOTORBOOT), "", "naar een RIB, en terug"}, {"Muis", "R stick", "rondkijken"}};
	overal(r, m, false);      // te voet is er geen wiel
	return r;
}

std::vector<Regel> motor(const Meters& m) {
	const bool hendel = m.motor_soort != "rib", avontuur = m.motor_soort == "avontuur";      // hendel: hier blijft het gas staan
	std::vector<Regel> r;
	const Regel sturen{samen({STUUR_BB, STUUR_SB}), "stick", "sturen"};
	const std::string gas = samen({GAS_VOORUIT, GAS_ACHTERUIT});
	if (hendel) r = {{gas, "RT  LT", "vooruit, achteruit"}, {toets_naam(MOTOR_IN), "LB", "gas in het midden"}, sturen, {toets_naam(VASTMAKEN), "B", avontuur ? "landvasten of sleep los, vast" : "boot slepen, los"}, {toets_naam(SLEPEN), "L3", "nog een boot slepen"}};
	else r = {{gas, "RT  LT", "gas, achteruit"}, sturen, {samen({MOTOR_IN, MOTOR_UIT}), "LB  RB", "motor schuin zetten"}, {toets_naam(VASTMAKEN), "B", "boot slepen, los"}, {toets_naam(IN_UIT), "X", "uitstappen bij de kant"}};
	if (avontuur) {
		r.push_back({samen({LANDVAST_1, LANDVAST_2, LANDVAST_3, LANDVAST_4}, " "), "L3", "een landvast los, vast"});
		r.push_back({toets_naam(STUURHUT_TOETS), "L3", "stuurhut omlaag, omhoog"});
	}
	if (avontuur || m.motor_soort == "thor") r.push_back({toets_naam(HOORN_TOETS), "A", "scheepshoorn"});
	if (hendel) r.push_back({toets_naam(IN_UIT), "X", m.op_schip ? "stuurwiel loslaten" : "uitstappen bij de kant"});
	r.push_back({toets_naam(AFDUWEN), "pijltje omlaag", "afduwen van de kant"});
	r.push_back({toets_naam(OPNIEUW_TOETS), "L3", "terug naar zijn plek"});
	r.push_back({toets_naam(NAAR_MOTORBOOT), "L3", "terug in de vlet"});
	overal(r, m);
	return r;
}

}  // namespace

/// Toetsenbord en controller naast elkaar; waar je nu mee stuurt, is geel.
void toets_hulp(Doek& d, const Meters& m, bool controller) {
	const std::vector<Regel> regels = !m.motorboot.empty() ? motor(m) : m.te_voet ? lopen(m) : varen(m);
	const double n = static_cast<double>(regels.size()), boven = 1052.0 - n * 36.0 - 28.0;
	const auto kort = [&](double x, double y, const std::string& t, uint32_t k, double ruimte) {      // een lange naam wordt kleiner
		const double maat = std::fmin(25.0, 25.0 * ruimte / std::fmax(1.0, tekst_breed(t, 25.0)));
		d.tekst(x, y + (25.0 - maat) * 0.6, t, k, maat);
	};
	d.vak(28, boven, 550, n * 36.0 + 28.0, ACHTER);
	for (size_t i = 0; i < regels.size(); i++) {
		const double y = boven + 14.0 + static_cast<double>(i) * 36.0;
		kort(52, y, regels[i].toets, controller ? DIM : GEEL, 78.0);
		kort(136, y, pad_tekst(regels[i].pad), controller ? GEEL : DIM, 110.0);
		kort(252, y, regels[i].wat, WIT, 316.0);
	}
}

}  // namespace vletspel
