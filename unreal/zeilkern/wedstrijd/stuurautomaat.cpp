// De stuurautomaat onderweg: koers, kruisen, overstag en schoten.
#include "stuurautomaat.h"

namespace wedstrijd {

static constexpr double WEND_VERSCHIL = 22.0;     // graden, zo ver aan de andere kant van de wind voor een nieuwe slag
static constexpr double SLAG = 22.0;              // s, zo lang minstens over een boeg
static constexpr double LIJN_BIJ = 45.0;          // m, dichterbij alleen nog wenden als je het in een keer haalt
// zo hard moet hij gaan voor een wending, als deel van de windsnelheid: langzamer blijft hij in de wind steken
static constexpr double WEND_VAART = 0.15, WEND_DUUR = 18.0;
static constexpr double WEND_ZWAK = 0.24, WEND_GENOEG = 0.8;      // bij weinig wind een groter deel, tot zoveel m/s
static constexpr double BOEI_RUIMTE = 12.0;       // m

double Stuurautomaat::wend_vaart() const {
	const double gewoon = WEND_VAART * wind_ms;
	return zoals_godot ? gewoon : maxf(gewoon, minf(WEND_ZWAK * wind_ms, WEND_GENOEG));
}

double Stuurautomaat::schoot(double h) {
	static constexpr double T[][2] = {{40, 0.12}, {55, 0.16}, {90, 0.56}, {135, 0.85}, {160, 0.96}, {180, 0.98}};
	if (h <= T[0][0]) return T[0][1];
	for (int i = 1; i < 6; i++)
		if (h <= T[i][0]) return lerpf(T[i - 1][1], T[i][1], (h - T[i - 1][0]) / (T[i][0] - T[i - 1][0]));
	return 0.98;
}

Variant Stuurautomaat::stuur(const Poort* doel, const Vector2& plek, BoatPhysics& phys, const EnvState& env, double dt) {
	const double koers = phys.get_compass_heading();
	vaart = phys.u;
	verlijert = absf(phys.v);
	koers_nu = koers;
	wind_ms = maxf(2.0, env.wind_speed);
	if (doel && (doel->soort == Poort::AANLEG || doel->soort == Poort::DRENKELING)) {
		Eind e{};
		if (aanleg(*doel, plek, env.wind_from, dt, e)) return naar_steiger(e, koers, phys, dt);
		doel = &plan.aanloop;
	} else {
		plan = Plan();
		if (doel && doel->soort != Poort::BOEI && (boeien.empty() || boeien[0].distance_to(doel->links) > 0.1)) {
			vorige.swap(boeien);
			boeien = {doel->links, doel->rechts};
		}
	}
	Poort uitvaart;
	if (plan.er && plan.uit) {      // een punt, vanuit elke richting
		uitvaart = plan.aanloop;
		uitvaart.midden = plan.begin;
		uitvaart.richting = (plan.begin - plek).normalized();
		doel = &uitvaart;
	}
	const bool kruisen = doel && !plan.er && !zoals_godot && tegen_de_wind(*doel, env.wind_from);
	double wil = kruisen ? door_poort(*doel, plek, koers, env.wind_from, dt) : doel ? koers_naar(*doel, plek, koers, env.wind_from, dt) : koers;
	if (plan.er || (kruisen && !lijn.recht)) wil = langs_boeien(boeien, plek, wil, env.wind_from);
	if (kruisen) wil = langs_boeien(vorige, plek, wil, env.wind_from);
	const double rel = wrapf(koers - env.wind_from, -GD_PI, GD_PI), wil_rel = wrapf(wil - env.wind_from, -GD_PI, GD_PI);
	if (!wendt && absf(rel) > 0.1 && signf(wil_rel) != signf(rel) && absf(rel) + absf(wil_rel) < GD_PI) {
		if (vaart >= wend_vaart()) {
			wendt = true;
			wend_t = slag_t = 0.0;
			wendingen++;
			boeg_kant = signf(wil_rel);
		} else {      // eerst vaart maken
			wil = fposmod(env.wind_from + signf(rel) * maxf(absf(rel), deg_to_rad(KRUIS + 10.0)), GD_TAU);
		}
	}
	const double fout = wrapf(wil - koers, -GD_PI, GD_PI);
	fout_som = clampf(fout_som + fout * dt, -0.5, 0.5);
	double roer = clampf(fout * 2.2 + fout_som * 0.8 + phys.r * 1.4, -1.0, 1.0);
	std::string fok = "normal";
	if (wendt) {      // vol roer, en de fok bak zodra de boeg door de wind is
		wend_t += dt;
		const double voorbij = rel * boeg_kant;
		if (absf(fout) > 0.05) roer = signf(fout);
		if (voorbij > 0.0 && voorbij < deg_to_rad(40.0)) fok = "bak";
		if (voorbij > deg_to_rad(KRUIS * 0.75)) {
			wendt = false;
			fout_som = 0.0;
		} else if (wend_t > WEND_DUUR) {
			wendt = false;
			boeg_kant = -boeg_kant;
			slag_t = fout_som = 0.0;
		}
	}
	bool hangt = false;
	if (!wendt && absf(rel) < deg_to_rad(40.0) && phys.u < 0.5) {      // in de wind blijven hangen
		hangt = true;
		fok = "bak";
		if (boeg_kant != 0.0 && signf(rel) != boeg_kant) {
			boeg_kant = signf(rel);
			slag_t = 0.0;
		}
		roer = phys.u >= 0.0 ? signf(rel) : -signf(rel);
	}
	const double kant = signf(rel);
	if (vorige_kant != 0.0 && kant != vorige_kant && absf(rel) > deg_to_rad(120.0)) gijpen++;
	if (kant != 0.0) vorige_kant = kant;
	const double s = schoot(rad_to_deg(absf(rel)));
	return Variant::boek({{"rudder", phys.pilot_helm(roer)}, {"sheet", hangt ? 1.0 : s}, {"jib_sheet", s}, {"jib_mode", fok}, {"board", 1.0}, {"piekeval", 0.55}, {"outhaul", 0.5}, {"jib_lead", 0.45},
			{"crew_trim_x", 0.0}, {"crew_hike_z", 0.0}, {"crew_count", zoals_godot ? 2 : 3}, {"auto_hike", true}, {"bailing", false}});
}

double Stuurautomaat::koers_naar(const Poort& p, const Vector2& plek, double koers, double wind, double dt) {
	slag_t += dt;
	const double wil = kompas_van(mik(p, plek)), hoog = deg_to_rad(KRUIS), verschil = wrapf(wil - wind, -GD_PI, GD_PI);
	if (absf(verschil) >= hoog && !wendt) {
		boeg_kant = 0.0;
		return wil;
	}
	if (boeg_kant == 0.0) {
		const double nu = wrapf(koers - wind, -GD_PI, GD_PI);
		boeg_kant = absf(nu) > 0.05 ? signf(nu) : signf(verschil);
		slag_t = 0.0;
	}
	const double andere = -verschil * boeg_kant;
	const bool haalt = andere > hoog - deg_to_rad(6.0);
	const bool om = p.midden.distance_to(plek) < LIJN_BIJ || haalt ? haalt : andere > deg_to_rad(WEND_VERSCHIL) && slag_t > SLAG;
	if (om && !wendt && vaart >= wend_vaart()) {
		boeg_kant = -boeg_kant;
		slag_t = wend_t = 0.0;
		wendingen++;
		wendt = true;
	}
	return fposmod(wind + boeg_kant * hoog, GD_TAU);
}

/// Terug langs het poortje waar je net doorheen ging: met ruimte om de boeien heen.
double Stuurautomaat::langs_boeien(const std::vector<Vector2>& boeien, const Vector2& plek, double wil, double wind) const {
	static constexpr double RUIMTE = 5.0, KIJK = 22.0, TE_HOOG = 45.0;      // m, m en graden van de wind
	for (const Vector2& b : boeien) {
		const Vector2 naar = b - plek;
		const double ver = naar.length(), opzij = wrapf(kompas_van(naar) - wil, -GD_PI, GD_PI);
		if (ver > KIJK || ver < 0.1 || absf(opzij) > GD_PI * 0.5) continue;
		const double nodig = std::asin(minf(1.0, RUIMTE / ver));
		if (absf(opzij) >= nodig) continue;
		const double weg = opzij >= 0.0 ? -1.0 : 1.0, om = fposmod(wil + weg * (nodig - absf(opzij)), GD_TAU);
		if (zoals_godot || absf(wrapf(om - wind, -GD_PI, GD_PI)) > deg_to_rad(TE_HOOG)) return om;
		return fposmod(wil - weg * (nodig + absf(opzij)), GD_TAU);      // zo hoog kan hij niet varen: aan de andere kant langs de boei
	}
	return wil;
}

Vector2 Stuurautomaat::wijs(const Poort& p, const Vector2& plek) {
	if (p.soort == Poort::BOEI) return Stuurautomaat::mik(p, plek);
	if (p.soort == Poort::AANLEG) {      // niet dwars op de steiger af, maar naar een plek erachter en dan erlangs
		const double ver = plek.distance_to(p.midden);
		return (p.midden + p.normaal * clampf(ver * 0.2, 0.5, 1.5) - p.richting * clampf((ver - 3.0) * 0.7, -3.0, 6.0) - plek).normalized();
	}
	if (!p.is_lijn()) return (p.midden - plek).normalized();
	const Vector2 opzij = rechts_van(p.richting);
	const double langs = (plek - p.midden).dot(p.richting), naast = (plek - p.midden).dot(opzij), half = p.breed * 0.5;
	if (langs < 0.0) {      // recht ervoor erdoorheen; van opzij eerst naar een plek ervoor
		const double verder = absf(naast) < half ? 6.0 : -minf(6.0, -langs * 0.35);
		return (p.midden + opzij * clampf(naast, -half * 0.5, half * 0.5) + p.richting * verder - plek).normalized();
	}
	// er al voorbij, maar er niet doorheen: om de dichtste boei terug
	return (p.midden + opzij * signf(naast) * maxf(absf(naast), half + 8.0) - p.richting * 8.0 - plek).normalized();
}

/// Recht door een poortje; op een afstandje om een boei heen.
Vector2 Stuurautomaat::mik(const Poort& p, const Vector2& plek) {
	if (p.soort == Poort::BOEI) {
		const Vector2 r = plek - p.midden;
		const double d = r.length(), z = p.bakboord ? 1.0 : -1.0;
		if (d > BOEI_RUIMTE * 1.6) {
			const Vector2 heen = (p.midden - plek).normalized();
			return ((p.midden + rechts_van(heen) * BOEI_RUIMTE * z) - plek).normalized();
		}
		return (Vector2(r.y, -r.x).normalized() * z - r.normalized() * clampf((d - BOEI_RUIMTE) * 0.1, -0.7, 0.7)).normalized();
	}
	const double langs = (plek - p.midden).dot(p.richting);
	const Vector2 punt = langs < -1.0 ? p.midden - p.richting * clampf(-langs * (p.aanloop <= 12.0 ? 0.35 : 0.7), 0.0, p.aanloop) : p.midden + p.richting * 25.0;
	return (punt - plek).normalized();
}

}  // namespace wedstrijd
