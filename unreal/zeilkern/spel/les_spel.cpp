// Een les varen (scripts/academy/wsa/wsa_mode.gd). De les zelf zit in lessen/les_loop.cpp.
#include "les_spel.h"

namespace vletspel {

using namespace zeil;
using namespace lessen;

static constexpr double RUIMTE = 100.0;      // m open water rond het midden van het veld
static constexpr double WAAROM = 8.0;        // s dat de tip na een mislukte poging blijft staan

void LesSpel::klaarzetten(const Variant& l) {
	de_les = l;
	voordoen = false;
	env.wind_from = env.wind_base_from;
	env.gust_enabled = ja(l.get("vlagen", false));
	env.reset_rng(7);
	zet_wind(getal(l["wind"]));
	if (veld.straal <= 0.0 || !is_equal_approx(veld.wind_van, env.wind_base_from)) veld = Oefenveld::zoek(plas, thuis, env.wind_base_from, RUIMTE);
	leg_klaar();
}

void LesSpel::begin(bool met_robot) {
	voordoen = met_robot;
	telt_mee = false;
	waarom_t = 0.0;
	leg_klaar();
}

void LesSpel::leg_klaar() {
	robot = LesRobot();
	coach.reset();
	klaar_t = -1.0;
	zin.clear();
	loop = std::make_unique<LesLoop>(de_les, veld, lijn.oorzaken);
	phys.obstacles = Variant::lijst({});
	for (const auto& s : loop->steigers()) phys.obstacles.append(Variant::boek({{"a", s.a}, {"b", s.b}, {"r", 0.9}}));
	loop->begin(phys, env, inp);
	leg_spullen();
	verplaatst();
}

void LesSpel::opnieuw() {
	if (loop->af) return;
	loop->opnieuw(phys, env, inp);
	coach.reset();
	leg_spullen();
	const Oorzaak& w = loop->opdracht().oorzaak;
	if (!w.leeg()) {
		waarom = "Nu beter: " + w.beter;
		waarom_t = WAAROM;
	}
	verplaatst();
}

void LesSpel::stop() {
	loop.reset();
	phys.obstacles = Variant::lijst({});
	env.gust_enabled = true;
	spullen.clear();
	spullen_versie++;
	gestopt();
}

void LesSpel::na(double kr, double dt) {
	if (voordoen) {
		loop->stand.lees(phys, env, veld, inp);
		kr = robot.stuur(inp, loop->poging, loop->opdracht(), loop->stand, phys, dt);
		inp["player"] = inp["rudder"] = kr;
		inp["free_helm"] = false;
	}
	loop->hulp.na(inp, kr, loop->stand, phys, dt, loop->tot_steiger(), loop->stil_mag());
}

bool LesSpel::stap(double dt, double klap) {
	if (klap > 0.0) loop->stoot(klap);
	switch (loop->stap(phys, env, inp, dt)) {
		case LesLoop::KLAAR:
			roep("Goed zo!");
			gelukt++;
			coach.reset();
			leg_spullen();
			return true;
		case LesLoop::OPNIEUW:
			roep(loop->nieuws_tip);
			opnieuw();
			return false;
		case LesLoop::EINDE:
			roep("Klaar!");
			gehaald++;
			klaar_t = loop->opdracht().soort == "drenkeling" ? 15.5 : 2.8;      // dan zie je hem nog aan boord klimmen
			leg_spullen();
			return true;
		default: return true;
	}
}

void LesSpel::roep(const std::string& tekst) {
	geroepen = tekst;
	geroepen_t = 2.4;
}

void LesSpel::verder(double dt) {
	geroepen_t = maxf(0.0, geroepen_t - dt);
	if (klaar_t > 0.0) klaar_t = maxf(0.0, klaar_t - dt);
	zin = loop->af ? "" : coach.stap(loop->opdracht(), loop->stand, loop->hulp, loop->tot_steiger(), static_cast<int>(geheel(de_les["tips"])), dt);
	if (voordoen) {
		zin = "Kijk goed hoe het gaat. Straks mag jij.";
	} else if (waarom_t > 0.0) {
		waarom_t -= dt;
		zin = waarom;
	}
}

/// Boeien, steigers en de drenkeling. nu = het doel van deze opdracht, dat krijgt de lichtkolom.
void LesSpel::leg_spullen() {
	spullen.clear();
	spullen_versie++;
	const auto leg = [&](Voorwerp::Soort soort, const Vector2& w, bool nu, double draai = 0.0, double lengte = 1.0) {
		spullen.push_back({soort, {w.x, 0.0, w.y}, draai, lengte, nu});
	};
	const double dwars = std::atan2(-veld.rechts.y, getal(veld.rechts.x));      // langs de steiger
	for (const auto& s : loop->steigers()) leg(Voorwerp::STEIGER, (s.a + s.b) * 0.5, false, dwars, s.a.distance_to(s.b));
	for (size_t i = 0; i < loop->opdrachten.size(); i++) {
		const LesOpdracht& o = loop->opdrachten[i];
		const bool nu = static_cast<int>(i) == loop->nu;
		if (o.d.has("geul")) {      // rode en groene boeien langs de vaargeul; tegen de wind in: rood links
			const double x = o.getal_uit("geul_x", 0.0), g = o.getal_uit("geul", 10.0);
			for (int y = -70; y < 56; y += 25) {
				leg(Voorwerp::BOEI_ROOD, veld.naar_wereld(Vector2(x - g, y)), false);
				leg(Voorwerp::BOEI_GROEN, veld.naar_wereld(Vector2(x + g, y)), false);
			}
		}
		if (!o.heeft_doel() || ((!nu || loop->af) && o.is_een_van({"drenkeling", "stop"}))) continue;
		const Vector2 w = veld.naar_wereld(o.doel());
		if (o.soort == "aanleg") leg(Voorwerp::MIKPUNT, w + veld.op * (o.lagerwal() ? -0.18 : 0.18), nu, dwars);
		else leg(o.soort == "drenkeling" ? Voorwerp::DRENKELING : Voorwerp::BOEI_GEEL, w, nu);
	}
}

}  // namespace vletspel
