// De stuurautomaat bij een steiger of drenkeling. Hoger wal en drenkeling: in de wind uitschieten tot je stil ligt.
// Lager wal: grootzeil omlaag en langzaam naar de steiger drijven.
#include "aanlegkeuring.h"
#include "stuurautomaat.h"

namespace wedstrijd {

static constexpr double REM = 0.024;              // zoveel van de windsnelheid verliest hij per meter met losse zeilen in de wind
static constexpr double DOORVAREN = 16.0;         // m na het poortje, voor hij omkeert naar de drenkeling
static constexpr double OPNIEUW = 28.0;           // m halve wind weg na een mislukte poging
static constexpr double HOGER = 4.0;              // m bovenwinds van de drenkeling mikken: zoveel zakt hij weg terwijl hij de wind in draait
// lager wal: grootzeil omlaag op AFSTAND, en dan langzamer naarmate hij dichterbij komt. UITLOOP: zoveel schuift hij nog door.
static constexpr double AFSTAND = 44.0, OPZIJ = 3.8, UITLOOP = 5.5, REMHOEK = 47.0;

void Stuurautomaat::maak_plan(const Poort& g, const Vector2& plek, double wind) {
	plan = Plan();
	plan.er = true;
	plan.bij = g.midden;
	plan.van = plek;
	plan.rechtdoor = koers_nu;
	plan.aanloop.breed = 6.0;
	plan.aanloop.aanloop = 30.0;
	laatste = false;
	stil_t = 0.0;
	if (g.soort == Poort::AANLEG && g.wal != "hoger") {
		plan.drijven = true;
		plan.koers = kompas_van(g.richting);
		plan.doel = g.midden + g.normaal * (AanlegKeuring::HALF_BREED + 0.4);
		plan.aanloop.midden = g.midden + g.normaal * OPZIJ - g.richting * AFSTAND;
		plan.aanloop.richting = g.richting;
		return;
	}
	const bool steiger = g.soort == Poort::AANLEG;
	double s = signf(wrapf(kompas_van(steiger ? g.richting : g.midden - plek) - wind, -GD_PI, GD_PI));
	if (s == 0.0) s = 1.0;
	plan.kant = s;
	plan.rest = steiger ? 0.38 : 0.23;
	plan.ruim = steiger ? 2.3 : 2.45;
	plan.koers = steiger ? fposmod(kompas_van(g.richting) - s * deg_to_rad(8.0), GD_TAU) : fposmod(wind + s * deg_to_rad(18.0), GD_TAU);
	plan.max_hoek = deg_to_rad(steiger ? 60.0 : 45.0);
	if (steiger) {
		plan.doel = g.midden + g.normaal * (AanlegKeuring::HALF_BREED + 0.9);
		plan.aanloop.richting = richting_van(fposmod(kompas_van(g.richting) + s * deg_to_rad(31.0), GD_TAU));
	} else {
		const Vector2 op = richting_van(wind), voor = richting_van(plan.koers);
		plan.doel = g.midden + (op - voor * op.dot(voor)).normalized() * 1.5;      // iets bovenwinds, want je drijft af
		plan.aanloop.richting = richting_van(fposmod(wind + s * deg_to_rad(KRUIS), GD_TAU));
	}
}

void Stuurautomaat::nog_eens(const Poort& g, const Vector2& plek, double wind) {
	plan.beste = 1e9;
	laatste = false;
	stil_t = slag_t = 0.0;
	if (g.soort != Poort::DRENKELING) return;
	plan.weg = false;
	plan.opnieuw = true;
	plan.van = plek;
	plan.rechtdoor = fposmod(wind + (wrapf(koers_nu - wind, -GD_PI, GD_PI) < 0.0 ? -1.0 : 1.0) * deg_to_rad(95.0), GD_TAU);
}

/// Nee zolang hij nog naar de aanloop zeilt.
bool Stuurautomaat::aanleg(const Poort& g, const Vector2& plek, double wind, double dt, Eind& uit) {
	if (!plan.er || !is_equal_approx(plan.bij.x, g.midden.x) || !is_equal_approx(plan.bij.y, g.midden.y)) maak_plan(g, plek, wind);
	if (g.soort == Poort::DRENKELING && !plan.weg) {      // eerst een eind doorvaren, anders draait hij tegen een boei van het poortje
		if (plek.distance_to(plan.van) > (plan.opnieuw ? OPNIEUW : DOORVAREN)) {
			maak_plan(g, plek, wind);      // vanaf hier de beste kant om hem aan te varen
			plan.weg = true;
		}
		const double zeil = schoot(rad_to_deg(absf(wrapf(plan.rechtdoor - wind, -GD_PI, GD_PI))));
		uit = {plan.rechtdoor, zeil, zeil, "normal"};
		return true;
	}
	const Vector2 mik = g.soort == Poort::DRENKELING ? plan.doel + richting_van(wind) * HOGER : plan.doel;
	const double ver = plek.distance_to(plan.doel);
	const double rem = REM * wind_ms;
	if (!laatste) {
		if (!plan.drijven) plan.aanloop.midden = mik - richting_van(plan.koers) * (maxf(vaart - plan.rest, 0.0) / rem + plan.ruim);
		const Vector2 bij = plek - plan.aanloop.midden;
		const double langs = bij.dot(plan.aanloop.richting);
		if (plan.drijven) laatste = langs > -1.0 && absf(bij.dot(rechts_van(plan.aanloop.richting))) < 6.0;
		else laatste = bij.length() < 1.5 || (langs > -0.5 && langs < 6.0 && absf(bij.dot(rechts_van(plan.aanloop.richting))) < 6.0);
		if (!laatste) return false;
	}
	if (!plan.drijven && vaart < 0.35 && ver > 3.0) {      // te vroeg stil
		nog_eens(g, plek, wind);
		return false;
	}
	if (ver < plan.beste - 0.3) {
		plan.beste = ver;
		stil_t = 0.0;
	} else if (ver > 3.0) {
		stil_t += dt;
	}
	if (stil_t > 8.0 || (vaart < 0.15 && ver > 4.5 && stil_t > 3.0)) {      // het schiet niet op: opnieuw aanvaren
		nog_eens(g, plek, wind);
		return false;
	}
	if (plan.drijven) {
		const double naar_wind = signf(wrapf(wind - plan.koers, -GD_PI, GD_PI));
		const double langs = (plek - g.midden).dot(g.richting) + UITLOOP, uit_de_wal = (plek - g.midden).dot(g.normaal) - AanlegKeuring::HALF_BREED;
		const double wil = clampf(0.069 * -langs + 0.276, 0.0, 0.9);
		uit = {0.0, 1.0, 1.0, "los", 0.25, 0.0};
		double hoek = 8.0;
		if (langs > 1.5 || vaart > wil + 0.12) {
			uit.fok_stand = "bak";
			uit.fok = 0.25;
			hoek = REMHOEK;
		} else if (langs < -1.0 && vaart < wil - 0.12) {
			uit.fok_stand = "normal";
			uit.fok = 0.55;
			hoek = 8.0 - clampf((uit_de_wal - 1.0) * 8.0, -10.0, 22.0);
		}
		uit.koers = fposmod(plan.koers + naar_wind * deg_to_rad(hoek), GD_TAU);
		return true;
	}
	const double s = plan.kant, mikpunt = kompas_van(mik + richting_van(plan.koers) * 1.5 - plek);
	double rel = clampf(wrapf(mikpunt - wind, -GD_PI, GD_PI) * s, deg_to_rad(10.0), plan.max_hoek);
	const double nodig = plan.rest + rem * maxf(plek.distance_to(mik) - 0.5, 0.0);
	double zeil = 1.0;
	if (vaart < nodig - 0.12 && rel > deg_to_rad(30.0)) zeil = schoot(rad_to_deg(rel));
	if (vaart > nodig || ver < 1.8) rel = deg_to_rad(16.0);      // te veel vaart of er al naast: in de wind
	uit = {fposmod(wind + rel * s, GD_TAU), zeil, zeil, "normal"};
	return true;
}

Variant Stuurautomaat::naar_steiger(const Eind& e, double koers, BoatPhysics& phys, double dt) {
	const double fout = wrapf(e.koers - koers, -GD_PI, GD_PI), k = phys.u >= 0.0 ? 1.0 : -1.0;
	fout_som = clampf(fout_som + fout * dt, -0.5, 0.5);
	return Variant::boek({{"rudder", phys.pilot_helm((fout * 2.2 + fout_som * 0.8) * k + phys.r * 1.4)}, {"sheet", e.groot}, {"jib_sheet", e.fok}, {"jib_mode", e.fok_stand}, {"board", e.zwaard},
			{"piekeval", 0.55}, {"outhaul", 0.5}, {"jib_lead", 0.45}, {"main_hoist", e.groot_op}, {"jib_hoist", 1.0}, {"crew_trim_x", 0.0}, {"crew_hike_z", 0.0}, {"crew_count", 2},
			{"auto_hike", true}, {"bailing", false}});
}

}  // namespace wedstrijd
