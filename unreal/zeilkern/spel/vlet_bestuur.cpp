// Van toetsen naar roer, schoten en bemanning (scripts/main.gd, _boot_toetsen).
#include <algorithm>

#include "vlet_binnen.h"

namespace vletspel {

std::string windstreek(double graden) {
	static const char* const NAAM[] = {"noorden", "noordoosten", "oosten", "zuidoosten", "zuiden", "zuidwesten", "westen", "noordwesten"};
	return NAAM[((std::lround(graden / 45.0) % 8) + 8) % 8];
}

double VletSpel::Binnen::helmstok(const Invoer& in) {
	const double kr = clampf(in.roer + in.stick, -1.0, 1.0);
	if (kr != 0.0 || in.roer_midden || in.automaat) vast_roer = NAN;
	for (const Zet& z : in.zet) if (z.wat == Zet::ROER) vast_roer = clampf(z.w, -1.0, 1.0);
	return std::isnan(vast_roer) ? kr : vast_roer;
}

/// Wat met de muis verzet is; het roer gaat via helmstok().
static void neem_schuiven(const std::vector<Zet>& zet, Variant& invoer, int& scouts, bool les) {
	for (const Zet& z : zet) {
		switch (z.wat) {
			case Zet::ROER: break;
			case Zet::GROOT: invoer["sheet"] = clampf(z.w, 0.0, 1.0); break;
			case Zet::FOK: invoer["jib_sheet"] = clampf(z.w, 0.0, 1.0); break;
			case Zet::SCOUTS: if (!les) scouts = static_cast<int>(clampf(z.w, 2.0, 4.0)); break;
			case Zet::PLAATS: invoer["crew_trim_x"] = clampf(z.w, -1.0, 1.0); break;
			case Zet::UITZITTEN:
				invoer["auto_hike"] = false;
				invoer["crew_hike_z"] = clampf(z.w, -1.0, 1.0);
				break;
			case Zet::PIEKEVAL: invoer["piekeval"] = clampf(z.w, 0.0, 1.0); break;
			case Zet::ONDERLIJK: invoer["outhaul"] = clampf(z.w, 0.0, 1.0); break;
			case Zet::LEIOOG: invoer["jib_lead"] = clampf(z.w, 0.0, 1.0); break;
		}
	}
}

void VletSpel::Binnen::bestuur(double dt, const Invoer& in) {
	const auto schuif = [&](const char* k, double snelheid, double lo = 0.0) { invoer[k] = clampf(getal(invoer[k]) + dt * snelheid, lo, 1.0); };
	const auto wissel = [&](const char* k) { invoer[k] = getal(invoer[k]) > 0.5 ? 0.0 : 1.0; return getal(invoer[k]) > 0.5; };

	const double kr = helmstok(in);
	if (in.automaat) {
		double fout = deg_to_rad(in.koers_doel) - vlet.get_compass_heading();
		fout = std::atan2(std::sin(fout), std::cos(fout));
		koers_som = clampf(koers_som + fout * dt, -0.6, 0.6);
		invoer["player"] = vlet.pilot_helm(fout * 2.6 + koers_som * 1.1 + vlet.r * 1.4);
		invoer["free_helm"] = false;
	} else {
		if (in.roer_midden) invoer["player"] = 0.0;
		else invoer["player"] = lerpf(getal(invoer["player"]), kr, minf(1.0, dt * (in.stick != 0.0 || !std::isnan(vast_roer) ? 8.0 : kr != 0.0 ? 3.0 : 5.0)));
		const bool los = absf(kr) < 1e-5 && !in.roer_midden && std::isnan(vast_roer);      // niemand aan de helmstok: het roer zoekt zelf zijn stand
		invoer["free_helm"] = los;
		if (los) invoer["player"] = vlet.rudder;
	}
	invoer["rudder"] = getal(invoer["player"]);
	vlet.kies_fok_kant(invoer);

	const bool gestreken = getal(invoer["main_hoist"]) < 0.5 && getal(invoer["jib_hoist"]) < 0.5;
	const bool in_kolk = !landvasten.empty() && landvasten[0].vlak > 0.0;      // de toetsen van de grootschoot zijn dan voor de landvasten
	const double groot = in_kolk ? 0.0 : in.grootschoot, groot_trigger = in_kolk ? 0.0 : in.groot_trigger;
	lijn_haal = in_kolk ? clampf(in.grootschoot - in.groot_trigger, -1.0, 1.0) : 0.0;
	invoer["wrik"] = gestreken && !in_kolk ? clampf(-groot + groot_trigger - in.fok_trigger, -1.0, 1.0) : 0.0;
	invoer["wrikstand"] = gestreken;
	const double vlot = schoot.factor(vlet.boom, env.wind_from - vlet.get_compass_heading(), dt);
	double s = invoer["sheet"];
	if (groot != 0.0) s = SchootLoop::trek(s, dt * 0.3 * groot * (groot > 0.0 ? vlot : 1.0));
	if (groot_trigger > 0.0) s = SchootLoop::trek(s, -dt * 0.45 * groot_trigger);
	invoer["sheet"] = s;
	s = invoer["jib_sheet"];
	if (in.fokkenschoot != 0.0) s = SchootLoop::trek(s, dt * 0.3 * in.fokkenschoot);
	if (in.fok_trigger > 0.0) s = SchootLoop::trek(s, -dt * 0.45 * in.fok_trigger);
	invoer["jib_sheet"] = s;

	schuif("crew_trim_x", 0.8 * in.bemanning_voor, -1.0);
	if (in.uitzitten != 0.0) {
		invoer["auto_hike"] = false;
		schuif("crew_hike_z", 1.2 * in.uitzitten, -1.0);
	}
	schuif("piekeval", 0.4 * in.piekeval);
	schuif("outhaul", 0.4 * in.onderlijk);
	schuif("jib_lead", 0.4 * in.leioog);
	neem_schuiven(in.zet, invoer, scouts, bezig());

	std::string& zeg = meters.bericht;
	zeg.clear();
	if (in.fok_over) { vlet.wissel_fok(invoer); zeg = "Fok over"; }
	if (in.zwaard) zeg = wissel("board") ? "Zwaard omlaag" : "Zwaard omhoog";
	if (in.hijs_groot) zeg = wissel("main_hoist") ? "Grootzeil hijsen" : "Grootzeil strijken";
	if (in.hijs_fok) zeg = wissel("jib_hoist") ? "Fok hijsen" : "Fok strijken";
	if (in.wrikken) wissel_wrikken();
	if ((in.rif || in.rif_stap != 0) && vlet.rif_max > 0) {
		const int64_t nu = std::llround(getal(invoer["rif"])), r = in.rif ? (nu + 1) % (vlet.rif_max + 1) : std::max<int64_t>(0, std::min(nu + in.rif_stap, vlet.rif_max));
		invoer["rif"] = static_cast<double>(r);
		zeg = r == 0 ? "Alle riffen eruit" : "Rif " + std::to_string(r);
	}
	if (in.stormfok && vlet.heeft_stormfok()) {
		invoer["stormfok"] = !ja(invoer["stormfok"]);
		zeg = ja(invoer["stormfok"]) ? "Stormfok" : "Gewone fok";
	}
	if (in.stootwillen) {
		if (!schouw) stoot = stoot == 1 ? 2 : 1;
		zeg = schouw ? "Deze boot heeft geen stootwillen aan boord" : stoot == 1 ? "Stootwillen buitenboord" : "Stootwillen binnenboord";
	}
	if (in.hozen) {
		invoer["bailing"] = !ja(invoer["bailing"]);
		zeg = ja(invoer["bailing"]) ? "Hozen" : "Stoppen met hozen";
	}
	if (in.vanzelf_uitzitten) {
		invoer["auto_hike"] = !ja(invoer["auto_hike"]);
		zeg = ja(invoer["auto_hike"]) ? "Vanzelf uitzitten: aan" : "Zelf uitzitten";
	}
	if (in.scouts && !bezig()) {
		scouts = scouts >= 4 ? 2 : scouts + 1;
		zeg = "Met z'n " + std::string(scouts == 2 ? "tweeën" : scouts == 3 ? "drieën" : "vieren") + " aan boord";
	}
	if (!bezig()) invoer["crew_count"] = scouts;      // een les of wedstrijd kiest zelf
	if (in.vastmaken) wissel_vast();
}

/// In een keer klaar om te wrikken (zeilen neer en los van de kant), of weer onder zeil.
void VletSpel::Binnen::wissel_wrikken() {
	const bool terug = ja(invoer["wrikstand"]);
	if (!terug && sleper >= 0) {
		meters.bericht = "Gooi eerst de sleep los";
		return;
	}
	invoer["main_hoist"] = invoer["jib_hoist"] = terug ? 1.0 : 0.0;
	if (!terug) {
		vast = 0;
		landvasten.clear();
	}
	meters.bericht = terug ? "Zeilen hijsen" : "Wrikken";
}

/// Meer of minder wind, of uit een andere hoek. In een les of parkoers ligt de wind vast.
void VletSpel::Binnen::kies_wind(const Invoer& in) {
	if (in.windkracht == 0 && in.wind_draai == 0) return;
	windkracht = clampf(windkracht + in.windkracht, 0.0, 8.0);
	if (in.wind_draai != 0) env.wind_from = env.wind_base_from = fposmod(env.wind_base_from + in.wind_draai * GD_PI * 0.25, GD_TAU);
	zet_wind();
	meters.bericht = in.wind_draai != 0 ? "Wind uit het " + windstreek(rad_to_deg(env.wind_base_from)) : "Windkracht " + std::to_string(static_cast<int>(windkracht));
}

/// Een nieuwe tocht of les begint met de wind die bij de plek hoort, ook als hij onderweg gedraaid was.
void VletSpel::Binnen::gewone_wind() {
	const double hoort = deg_to_rad(getal(start["wind"]));
	if (is_equal_approx(env.wind_base_from, hoort)) return;
	env.wind_from = env.wind_base_from = hoort;
	zet_wind();
}

}  // namespace vletspel
