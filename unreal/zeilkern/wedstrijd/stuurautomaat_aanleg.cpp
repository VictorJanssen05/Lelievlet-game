// De stuurautomaat bij een steiger of drenkeling. Hoger wal en drenkeling: in de wind uitschieten tot je stil ligt.
// Lager wal: grootzeil omlaag en langzaam naar de steiger drijven.
#include "aanlegkeuring.h"
#include "stuurautomaat.h"

namespace wedstrijd {

static constexpr double REM = 0.024;              // zoveel van de windsnelheid verliest hij per meter met losse zeilen in de wind
static constexpr double DOORVAREN = 16.0;         // m na het poortje, voor hij omkeert naar de drenkeling
static constexpr double OPNIEUW = 28.0;           // m halve wind weg na een mislukte poging
static constexpr double UITVAREN = 32.0;          // m, zo lang is de rechte aanloop schuin naar een steiger
static constexpr double HOGER = 4.0;              // m bovenwinds van de drenkeling mikken: zoveel zakt hij weg terwijl hij de wind in draait
// lager wal: grootzeil omlaag op AFSTAND, en dan langzamer naarmate hij dichterbij komt. UITLOOP: zoveel schuift hij nog door.
static constexpr double AFSTAND = 44.0, OPZIJ = 3.8, UITLOOP = 5.5, REMHOEK = 47.0;

/// Vaart die hij langs een steiger met losse zeilen per meter verliest; schuin op de wind remt hij minder.
double Stuurautomaat::remming(double wind) const {
	return plan.manier.remt * REM * wind_ms * 1.15 * pow(std::cos(minf(absf(wrapf(plan.koers - wind, -GD_PI, GD_PI)), 1.2)), 2.0);
}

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
	if (g.soort == Poort::AANLEG && g.wal != "hoger" && absf(wrapf(kompas_van(g.richting) - wind, -GD_PI, GD_PI)) > deg_to_rad(50.0)) {
		plan.drijven = true;
		plan.koers = kompas_van(g.richting);
		plan.doel = g.midden + g.normaal * (AanlegKeuring::HALF_BREED + 0.4);
		plan.aanloop.midden = g.midden + g.normaal * OPZIJ - g.richting * AFSTAND;
		plan.aanloop.richting = g.richting;
		plan.aanloop_hoek = absf(wrapf(plan.koers - wind, -GD_PI, GD_PI));
		return;
	}
	const bool steiger = g.soort == Poort::AANLEG;
	double s = signf(wrapf(kompas_van(steiger ? g.richting : g.midden - plek) - wind, -GD_PI, GD_PI));
	if (s == 0.0) s = 1.0;
	plan.kant = s;
	plan.ruim = steiger ? 2.3 : 2.45;
	const double hoek = rad_to_deg(absf(wrapf(kompas_van(g.richting) - wind, -GD_PI, GD_PI)));      // steiger: hoe ver hij van de wind af ligt
	if (steiger) plan.manier = Aanlegmanier::kies(hoek, wind_ms);
	plan.rest = steiger ? plan.manier.rest : 0.23;
	plan.koers = steiger ? fposmod(kompas_van(g.richting) - s * deg_to_rad(clampf(hoek - 55.0, 8.0, 18.0)), GD_TAU) : fposmod(wind + s * deg_to_rad(18.0), GD_TAU);
	plan.max_hoek = deg_to_rad(steiger ? maxf(60.0, hoek) : 45.0);
	if (steiger) {
		// hoe verder van de wind af, hoe langer hij doorschuift en hoe meer hij van de steiger af drijft
		plan.doel = g.midden + g.normaal * (AanlegKeuring::HALF_BREED + clampf(1.4 - hoek * 0.016 - 0.1 * maxf(wind_ms - 4.5, 0.0), 0.3, 0.9) + plan.manier.opzij)
				+ g.richting * (plan.manier.langs + clampf(1.8 - 0.27 * plan.rest / remming(wind), -2.0, clampf((50.0 - hoek) * 0.05, -1.5, 1.0)));
		const double erbij = clampf(61.0 - hoek, -20.0, 31.0);
		plan.aanloop_hoek = deg_to_rad(hoek + erbij);
		plan.aanloop.richting = richting_van(fposmod(kompas_van(g.richting) + s * deg_to_rad(erbij), GD_TAU));
	} else {
		const Vector2 op = richting_van(wind), voor = richting_van(plan.koers);
		plan.doel = g.midden + (op - voor * op.dot(voor)).normalized() * 1.5;      // iets bovenwinds, want je drijft af
		plan.aanloop.richting = richting_van(fposmod(wind + s * deg_to_rad(KRUIS), GD_TAU));
	}
}

void Stuurautomaat::nog_eens(const Poort& g, const Vector2& plek, double wind) {
	plan.beste = 1e9;
	plan.uit = g.soort == Poort::AANLEG;
	laatste = false;
	stil_t = slag_t = 0.0;
	if (g.soort != Poort::DRENKELING) return;
	plan.weg = false;
	plan.opnieuw = true;
	plan.van = plek;
	plan.rechtdoor = fposmod(wind + (wrapf(koers_nu - wind, -GD_PI, GD_PI) < 0.0 ? -1.0 : 1.0) * deg_to_rad(95.0), GD_TAU);
}

/// Naar het begin van de aanloop, met een boog om de steiger heen. Vanaf daar gaat het in een rechte lijn.
bool Stuurautomaat::vaar_uit(const Poort& g, const Vector2& plek, double wind) {
	const Vector2 heen = plan.aanloop.richting, bij = plek - plan.aanloop.midden;
	const double langs = bij.dot(heen), opzij = bij.dot(rechts_van(heen));
	const double lij = opzij * (rechts_van(heen).dot(richting_van(wind)) <= 0.0 ? 1.0 : -1.0);      // m aan de kant waar hij niet tegen de wind in terug kan
	const double hoger = rad_to_deg(plan.aanloop_hoek) - KRUIS;                           // graden die hij nog hoger kan sturen
	const double ruim = plan.drijven ? 0.0 : maxf(-langs, 0.0) * std::tan(deg_to_rad(clampf(hoger, 0.0, 20.0)));
	if (!plan.uit) plan.uit = langs > 6.0 || (langs > -UITVAREN * 0.7 && (lij > 6.0 + ruim || -lij > 6.0 - 0.4 * minf(langs, 0.0)));      // zo komt hij er niet recht in
	else if (langs < -UITVAREN * 0.6 && lij < 2.5 + ruim * 0.7 && -lij < -langs * 0.35) plan.uit = false;
	if (!plan.uit) return false;
	plan.begin = plan.aanloop.midden - heen * UITVAREN;
	const double uit_de_wal = (plek - g.midden).dot(g.normaal);
	if (!g.heeft_steiger) return true;
	// ligt de steiger ertussen, dan om het eind met de kortste weg
	const double lang = g.steiger.a.distance_to(g.steiger.b) * 0.5 + 5.0;
	const auto in_vak = [&](const Vector2& p) { return absf((p - g.midden).dot(g.richting)) < lang && absf((p - g.midden).dot(g.normaal)) < 6.0; };
	bool ertussen = false;
	for (int i = 0; i <= 20; i++) ertussen = ertussen || in_vak(plek + (plan.begin - plek) * (i / 20.0));
	if (!ertussen) return true;
	const Vector2 kant = g.midden + g.normaal * ((plek - g.midden).dot(g.normaal) >= 0.0 ? 9.0 : -9.0);
	const Vector2 een = kant + g.richting * (lang + 3.0), twee = kant - g.richting * (lang + 3.0);
	plan.begin = plek.distance_to(een) + een.distance_to(plan.begin) < plek.distance_to(twee) + twee.distance_to(plan.begin) ? een : twee;
	return true;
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
	const double rem = g.soort == Poort::AANLEG ? remming(wind) : REM * wind_ms;
	if (!laatste) {
		if (!plan.drijven) plan.aanloop.midden = mik - richting_van(plan.koers) * (maxf(vaart - plan.rest, 0.0) / rem + plan.ruim) - g.normaal * plan.manier.binnen;
		const Vector2 bij = plek - plan.aanloop.midden;
		const double langs = bij.dot(plan.aanloop.richting);
		if (plan.drijven) laatste = !plan.uit && langs > -1.0 && absf(bij.dot(rechts_van(plan.aanloop.richting))) < 6.0;
		else if (!plan.uit) laatste = bij.length() < 1.5 || (langs > -0.5 && langs < 6.0 && absf(bij.dot(rechts_van(plan.aanloop.richting))) < 6.0);
		if (!laatste) {
			if (g.soort == Poort::AANLEG) vaar_uit(g, plek, wind);
			return false;
		}
	}
	if (!plan.drijven && vaart < (g.soort == Poort::AANLEG ? 0.12 : 0.35) && ver > 3.0) {      // te vroeg stil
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
		const double langs = (plek - g.midden).dot(g.richting) + UITLOOP * clampf(vaart / 0.35, 0.0, 1.0), uit_de_wal = (plek - g.midden).dot(g.normaal) - AanlegKeuring::HALF_BREED;
		const double wil = clampf(0.069 * -langs + 0.276, 0.0, 0.9);
		uit = {0.0, 1.0, 1.0, "los", 0.25, 0.0};
		if (Drijfmanier::nodig(wind_ms)) {
			const Drijfmanier m = Drijfmanier::kies(rad_to_deg(plan.aanloop_hoek));
			const double rustig = clampf(0.05 * -langs + m.vaart, 0.0, 1.2);
			const bool vlakbij = langs > -m.fok_neer, trekt = !vlakbij && vaart < rustig;
			uit = {fposmod(plan.koers + naar_wind * deg_to_rad(clampf(m.hoger - (uit_de_wal - 1.5) * 6.0, -20.0, 30.0)), GD_TAU), 1.0, trekt ? 0.5 : 1.0, "normal", vlakbij ? 0.25 : m.zwaard, 0.0,
					vlakbij || vaart > rustig + 0.25 ? 0.0 : 1.0};
			return true;
		}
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
	const Aanlegmanier& m = plan.manier;
	if (m.drift > 0.0) rel = maxf(rel - m.drift * std::atan2(verlijert, maxf(vaart, 0.3)), deg_to_rad(10.0));
	const double nodig = plan.rest + rem * maxf(plek.distance_to(mik) - 0.5, 0.0);
	double zeil = 1.0;
	if (g.soort == Poort::AANLEG) {      // vaart regelen met de schoten, en vlak ervoor evenwijdig aan de steiger draaien
		const double evenwijdig = absf(wrapf(plan.koers - wind, -GD_PI, GD_PI)), te_gaan = (plan.doel - plek).dot(g.richting);
		if (rel > deg_to_rad(m.macht)) zeil = lerpf(schoot(rad_to_deg(rel)), 1.0, clampf((vaart - nodig) / 0.25 + 0.6, 0.0, 1.0));
		if (ver < 3.0 || vaart > nodig + 0.35) rel = maxf(evenwijdig, deg_to_rad(16.0));
		if (m.hoek > 0.0 && (ver < m.houdt_vanaf || te_gaan < 0.0)) {      // stilhouden: zo hoog dat hij niet wegwaait, en de schoten geven net genoeg vaart
			rel = maxf(evenwijdig, deg_to_rad(m.hoek));
			zeil = lerpf(1.0, schoot(rad_to_deg(rel)), clampf((clampf(te_gaan * 0.25, 0.0, 0.5) - vaart) / 0.25, 0.0, 1.0));
		}
	} else {
		if (vaart < nodig - 0.12 && rel > deg_to_rad(30.0)) zeil = schoot(rad_to_deg(rel));
		if (vaart > nodig || ver < 1.8) rel = deg_to_rad(16.0);      // te veel vaart of er al naast: in de wind
	}
	uit = {fposmod(wind + rel * s, GD_TAU), zeil, zeil, "normal", 1.0, ver < m.groot_neer ? 0.0 : 1.0, ver < m.fok_neer ? 0.0 : 1.0};
	return true;
}

Variant Stuurautomaat::naar_steiger(const Eind& e, double koers, BoatPhysics& phys, double dt) {
	const double fout = wrapf(e.koers - koers, -GD_PI, GD_PI), k = phys.u >= 0.0 ? 1.0 : -1.0;
	fout_som = clampf(fout_som + fout * dt, -0.5, 0.5);
	return Variant::boek({{"rudder", phys.pilot_helm((fout * 2.2 + fout_som * 0.8) * k + phys.r * 1.4)}, {"sheet", e.groot}, {"jib_sheet", e.fok}, {"jib_mode", e.fok_stand}, {"board", e.zwaard},
			{"piekeval", 0.55}, {"outhaul", 0.5}, {"jib_lead", 0.45}, {"main_hoist", e.groot_op}, {"jib_hoist", e.fok_op}, {"crew_trim_x", 0.0}, {"crew_hike_z", 0.0}, {"crew_count", zoals_godot ? 2 : 3},
			{"auto_hike", true}, {"bailing", false}});
}

}  // namespace wedstrijd
