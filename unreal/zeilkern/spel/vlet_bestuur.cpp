// Van toetsen naar roer, schoten en bemanning (scripts/main.gd, _boot_toetsen).
#include "vlet_binnen.h"

namespace vletspel {

void VletSpel::Binnen::bestuur(double dt, const Invoer& in) {
	const auto schuif = [&](const char* k, double snelheid, double lo = 0.0) { invoer[k] = clampf(getal(invoer[k]) + dt * snelheid, lo, 1.0); };
	const auto wissel = [&](const char* k) { invoer[k] = getal(invoer[k]) > 0.5 ? 0.0 : 1.0; return getal(invoer[k]) > 0.5; };

	if (in.automaat) {
		double fout = deg_to_rad(in.koers_doel) - vlet.get_compass_heading();
		fout = std::atan2(std::sin(fout), std::cos(fout));
		koers_som = clampf(koers_som + fout * dt, -0.6, 0.6);
		invoer["player"] = vlet.pilot_helm(fout * 2.6 + koers_som * 1.1 + vlet.r * 1.4);
		invoer["free_helm"] = false;
	} else {
		const double kr = clampf(in.roer + in.stick, -1.0, 1.0);
		if (in.roer_midden) invoer["player"] = 0.0;
		else invoer["player"] = lerpf(getal(invoer["player"]), kr, minf(1.0, dt * (in.stick != 0.0 ? 8.0 : kr != 0.0 ? 3.0 : 5.0)));
		const bool los = absf(kr) < 1e-5 && !in.roer_midden;      // niemand aan de helmstok: het roer zoekt zelf zijn stand
		invoer["free_helm"] = los;
		if (los) invoer["player"] = vlet.rudder;
	}
	invoer["rudder"] = getal(invoer["player"]);
	vlet.kies_fok_kant(invoer);

	const bool gestreken = getal(invoer["main_hoist"]) < 0.5 && getal(invoer["jib_hoist"]) < 0.5;
	invoer["wrik"] = gestreken ? clampf(-in.grootschoot + in.groot_trigger - in.fok_trigger, -1.0, 1.0) : 0.0;
	invoer["wrikstand"] = gestreken;
	const double vlot = schoot.factor(vlet.boom, env.wind_from - vlet.get_compass_heading(), dt);
	double s = invoer["sheet"];
	if (in.grootschoot != 0.0) s = SchootLoop::trek(s, dt * 0.3 * in.grootschoot * (in.grootschoot > 0.0 ? vlot : 1.0));
	if (in.groot_trigger > 0.0) s = SchootLoop::trek(s, -dt * 0.45 * in.groot_trigger);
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

	std::string& zeg = meters.bericht;
	zeg.clear();
	if (in.fok_over) { vlet.wissel_fok(invoer); zeg = "Fok over"; }
	if (in.zwaard) zeg = wissel("board") ? "Zwaard omlaag" : "Zwaard omhoog";
	if (in.hijs_groot) zeg = wissel("main_hoist") ? "Grootzeil hijsen" : "Grootzeil strijken";
	if (in.hijs_fok) zeg = wissel("jib_hoist") ? "Fok hijsen" : "Fok strijken";
	if (in.zeil_knop) {      // één knop op de controller: eerst het grootzeil omlaag, dan de fok, dan weer allebei omhoog
		const bool groot = getal(invoer["main_hoist"]) > 0.5, fok = getal(invoer["jib_hoist"]) > 0.5;
		if (groot || fok) wissel(groot ? "main_hoist" : "jib_hoist");
		else invoer["main_hoist"] = invoer["jib_hoist"] = 1.0;
		zeg = groot ? "Grootzeil strijken" : fok ? "Fok strijken" : "Zeilen hijsen";
	}
	if (in.rif && vlet.rif_max > 0) {
		const int64_t r = (std::llround(getal(invoer["rif"])) + 1) % (vlet.rif_max + 1);
		invoer["rif"] = static_cast<double>(r);
		zeg = r == 0 ? "Alle riffen eruit" : "Rif " + std::to_string(r);
	}
	if (in.stormfok && vlet.heeft_stormfok()) {
		invoer["stormfok"] = !ja(invoer["stormfok"]);
		zeg = ja(invoer["stormfok"]) ? "Stormfok" : "Gewone fok";
	}
	if (in.hozen) {
		invoer["bailing"] = !ja(invoer["bailing"]);
		zeg = ja(invoer["bailing"]) ? "Hozen" : "Stoppen met hozen";
	}
	if (in.vanzelf_uitzitten) {
		invoer["auto_hike"] = !ja(invoer["auto_hike"]);
		zeg = ja(invoer["auto_hike"]) ? "Vanzelf uitzitten: aan" : "Zelf uitzitten";
	}
	if (in.vastmaken) wissel_vast();
	if (in.windkracht != 0) {
		windkracht = clampf(windkracht + in.windkracht, 0.0, 8.0);
		zet_wind();
		zeg = "Windkracht " + std::to_string(static_cast<int>(windkracht));
	}
}

}  // namespace vletspel
