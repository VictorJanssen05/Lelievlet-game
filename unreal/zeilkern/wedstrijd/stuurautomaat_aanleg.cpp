// De stuurautomaat bij een steiger of drenkeling. Hoger wal en drenkeling: in de wind uitschieten tot je stil ligt.
// Lager wal: grootzeil omlaag en langzaam naar de steiger drijven.
#include "aanlegkeuring.h"
#include "stuurautomaat.h"

namespace wedstrijd {

void Stuurautomaat::maak_plan(const Poort& g, const Vector2& plek, double wind) {
	plan = Plan();
	plan.er = true;
	plan.bij = g.midden;
	plan.aanloop.breed = 6.0;
	plan.aanloop.aanloop = 30.0;
	laatste = false;
	stil_t = 0.0;
	if (g.soort == Poort::AANLEG && g.wal != "hoger") {
		plan.drijven = true;
		plan.koers = kompas_van(g.richting);
		plan.doel = g.midden + g.normaal * (AanlegKeuring::HALF_BREED + 0.4);
		plan.aanloop.midden = g.midden + g.normaal * 4.0 - g.richting * 34.0;
		plan.aanloop.richting = g.richting;
		return;
	}
	const bool steiger = g.soort == Poort::AANLEG;
	double s = signf(wrapf(kompas_van(steiger ? g.richting : g.midden - plek) - wind, -GD_PI, GD_PI));
	if (s == 0.0) s = 1.0;
	plan.kant = s;
	plan.koers = fposmod(wind + s * deg_to_rad(12.0), GD_TAU);
	plan.max_hoek = deg_to_rad(steiger ? 60.0 : 45.0);
	if (steiger) {
		plan.doel = g.midden + g.normaal * (AanlegKeuring::HALF_BREED + 0.45);
		plan.aanloop.midden = g.midden + g.normaal * 2.5 - g.richting * 7.0;
		plan.aanloop.richting = richting_van(fposmod(kompas_van(g.richting) + s * deg_to_rad(35.0), GD_TAU));
	} else {
		const Vector2 op = richting_van(wind), voor = richting_van(plan.koers);
		plan.doel = g.midden + (op - voor * op.dot(voor)).normalized() * 1.5;      // iets bovenwinds, want je drijft af
		plan.aanloop.richting = richting_van(fposmod(wind + s * deg_to_rad(KRUIS), GD_TAU));
		plan.aanloop.midden = plan.doel - plan.aanloop.richting * 25.0;
	}
}

/// Nee zolang hij nog naar de aanloop zeilt.
bool Stuurautomaat::aanleg(const Poort& g, const Vector2& plek, double wind, double dt, Eind& uit) {
	if (!plan.er || !is_equal_approx(plan.bij.x, g.midden.x) || !is_equal_approx(plan.bij.y, g.midden.y)) maak_plan(g, plek, wind);
	const double ver = plek.distance_to(plan.doel);
	if (!laatste) {
		const Vector2 bij = plek - plan.aanloop.midden;
		const double langs = bij.dot(plan.aanloop.richting);
		if (plan.drijven) laatste = langs > -1.0 && absf(bij.dot(rechts_van(plan.aanloop.richting))) < 6.0;
		else laatste = bij.length() < 4.0 || ver < 7.0 || (langs > -0.5 && ver < 14.0);
		if (!laatste) return false;
	}
	if (ver < plan.beste - 0.3) {
		plan.beste = ver;
		stil_t = 0.0;
	} else if (ver > 3.0) {
		stil_t += dt;
	}
	if (stil_t > 8.0 || (vaart < 0.15 && ver > 4.5 && stil_t > 3.0)) {      // het schiet niet op: opnieuw aanvaren
		plan.beste = 1e9;
		laatste = false;
		stil_t = slag_t = 0.0;
		return false;
	}
	if (plan.drijven) {
		const double naar_wind = signf(wrapf(wind - plan.koers, -GD_PI, GD_PI));
		const double langs = (plek - g.midden).dot(g.richting), uit_de_wal = (plek - g.midden).dot(g.normaal) - AanlegKeuring::HALF_BREED;
		const double wil = clampf(0.08 * -langs + 0.2, 0.0, 0.9);
		uit = {0.0, 1.0, 1.0, "los", 0.25, 0.0};
		double hoek = 8.0;
		if (langs > 1.5 || vaart > wil + 0.12) {
			uit.fok_stand = "bak";
			uit.fok = 0.25;
			hoek = 18.0;
		} else if (langs < -1.0 && vaart < wil - 0.12) {
			uit.fok_stand = "normal";
			uit.fok = 0.55;
			hoek = 8.0 - clampf((uit_de_wal - 1.0) * 8.0, -10.0, 22.0);
		}
		uit.koers = fposmod(plan.koers + naar_wind * deg_to_rad(hoek), GD_TAU);
		return true;
	}
	const double s = plan.kant, mikpunt = kompas_van(plan.doel + richting_van(plan.koers) * 1.5 - plek);
	double rel = clampf(wrapf(mikpunt - wind, -GD_PI, GD_PI) * s, deg_to_rad(10.0), plan.max_hoek);
	const double nodig = clampf(std::sqrt(maxf(ver - 1.0, 0.0) / 3.5), 0.0, 1.3);
	double zeil = 1.0;
	if (vaart < minf(nodig - 0.1, 0.6) && rel > deg_to_rad(30.0)) zeil = schoot(rad_to_deg(rel));
	if (vaart > nodig || ver < 1.8) rel = deg_to_rad(14.0);      // te veel vaart of er al naast: in de wind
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
