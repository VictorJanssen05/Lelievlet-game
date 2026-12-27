// De hulp bij sturen en zeilen in de WSA-lessen (scripts/academy/wsa/zeil_hulp.gd).
#include "zeil_hulp.h"

namespace lessen {

static constexpr double TREK = 0.45;      // per s: zo snel haalt de computer een schoot aan of laat hij hem vieren

static bool nul(double x) { return absf(x) < 1e-5; }

void ZeilHulp::stel_in(const Variant& h) {
	const auto aan = [&](const char* k) { return ja(h.get(k, false)); };
	zeilen = tekst(h.get("zeilen", "los"));
	koers = aan("koers");
	stuur_vast = h.has("stuur_vast") ? getal(h["stuur_vast"]) : NAN;
	wending = aan("wending");
	loskomen = aan("loskomen");
	remmen = aan("remmen");
	fok_zelf = aan("fok_zelf");
	roer = getal(h.get("roer", 1.0));
}

void ZeilHulp::begin(const Variant& inp) {
	schoot = uit_groot = getal(inp["sheet"]);
	fok = uit_fok = getal(inp["jib_sheet"]);
	vast = NAN;
	kant = stil_t = los = 0.0;
	gijpt = false;
	bezig.clear();
}

void ZeilHulp::voor(Variant& inp) const {
	inp["sheet"] = schoot;
	inp["jib_sheet"] = fok;
}

void ZeilHulp::na(Variant& inp, double kr, const LesStand& s, BoatPhysics& phys, double dt, double af, bool stil_mag) {
	schoot = getal(inp["sheet"]);
	bezig.clear();
	fok = zeilen == "samen" || zeilen == "auto" ? schoot : getal(inp["jib_sheet"]);
	double wil_groot = schoot, wil_fok = fok;
	const double goed = LesStand::goede_schoot(s.hoek);
	if (zeilen == "auto") {
		wil_groot = wil_fok = goed;
		bezig = "zeilen";
	} else if (zeilen == "fok") {
		// laat je het grootzeil helemaal los om te stoppen, dan gaat de fok mee los; anders trekt die de boot door
		wil_fok = schoot > maxf(0.85, goed + 0.25) ? 1.0 : goed;
	}
	if (zeilen != "los" && !fok_zelf && tekst(inp.get("jib_mode", "normal")) != "normal") inp["jib_mode"] = "normal";

	double stuur = kr * roer;
	if (!std::isnan(stuur_vast)) {
		stuur = naar(stuur_vast, s, phys);
		bezig = "sturen";
	} else if (nul(kr)) {
		if (koers && s.v > 0.25) {
			if (std::isnan(vast)) vast = phys.get_compass_heading() - phys.r * 0.8;      // waar hij op uitkomt als je loslaat
			stuur = clampf((wrapf(vast - phys.get_compass_heading(), -GD_PI, GD_PI) * 2.2 + phys.r * 1.4) * signf(s.u + 0.01), -0.47, 0.47);
		}
	} else {
		vast = NAN;
	}

	if (wending && af > 9.0) stuur = wend(inp, kr, stuur, s, phys, dt);      // vlak bij de steiger wil je juist in de wind blijven liggen
	if (loskomen && !stil_mag) stuur = kom_los(inp, stuur, s, dt);
	if (kant != 0.0 || los != 0.0) {
		wil_fok = minf(wil_fok, 0.3);
		if (los != 0.0) wil_groot = 1.0;
	}
	if (wending && zeilen != "los") {
		// gijpen: schoot binnen zolang de wind recht van achteren komt, daarna weer uit
		if (s.hoek > 158.0 && absf(phys.r) > 0.05) gijpt = true;
		else if (s.hoek < 150.0 || absf(phys.r) < 0.02) gijpt = false;      // gewoon rechtdoor voor de wind
		if (gijpt) {
			wil_groot = minf(wil_groot, 0.05);      // bijna in het midden, dan komt hij al vlak na recht voor de wind over
			bezig = "gijp";
			if (gijp_af && nul(kr) && absf(phys.r) > 0.03) {      // losgelaten: de computer draait rustig door
				stuur = -signf(phys.r) * 0.3;
				vast = NAN;
			}
		}
	}
	if (remmen && af < 18.0 && s.v > clampf(0.35 + 0.1 * maxf(0.0, af), 0.35, 1.6)) {
		wil_groot = wil_fok = 1.0;
		bezig = "remmen";
	}

	const bool remt = bezig == "remmen";
	if (zeilen == "los") {
		const bool zelf = !remt && los == 0.0;
		uit_groot = zelf ? schoot : wil_groot;
		uit_fok = zelf ? fok : wil_fok;
	} else {
		const double tempo = TREK * dt * (gijpt || remt ? 1.6 : 1.0);
		const bool langzaam = zeilen == "auto" || gijpt || remt || los != 0.0 || absf(uit_groot - wil_groot) > 0.05;
		uit_groot = langzaam ? move_toward(uit_groot, wil_groot, tempo) : wil_groot;
		uit_fok = move_toward(uit_fok, wil_fok, tempo);
	}
	inp["sheet"] = uit_groot;
	inp["jib_sheet"] = uit_fok;
	if (stuur != kr) {
		inp["player"] = lerpf(getal(inp["player"]), stuur, minf(1.0, dt * 8.0));
		inp["rudder"] = getal(inp["player"]);
		inp["free_helm"] = false;
	}
}

/// Overstag: draait de speler de punt de wind in, dan maakt de computer de draai af.
double ZeilHulp::wend(Variant& inp, double kr, double stuur, const LesStand& s, BoatPhysics& phys, double dt) {
	if (kant == 0.0) {
		if (!(s.hoek < 40.0 && s.u > 0.4 && kr != 0.0 && signf(kr) == -signf(s.rel) && phys.r * kr < 0.0)) return stuur;
		kant = signf(kr);
		kant_t = 0.0;
	}
	kant_t += dt;
	bezig = "wending";
	const double voorbij = s.rel * kant;
	if (voorbij > 48.0 || kant_t > 20.0 || (kr != 0.0 && signf(kr) == -kant && voorbij < 0.0)) {
		kant = 0.0;
		vast = NAN;
		return stuur;
	}
	if (voorbij > 0.0 && voorbij < 40.0) inp["jib_mode"] = "bak";
	return clampf(voorbij > 25.0 ? naar(kant * 58.0, s, phys) : kant * 0.47 * (s.u > -0.02 ? 1.0 : -1.0), -0.47, 0.47);
}

/// Stil in de wind: fok bak en grootzeil los, tot de zeilen weer vol staan.
double ZeilHulp::kom_los(Variant& inp, double stuur, const LesStand& s, double dt) {
	if (los == 0.0) {
		stil_t = s.hoek < 40.0 && s.u < 0.35 && kant == 0.0 ? stil_t + dt : 0.0;
		if (stil_t < 2.5) return stuur;
		los = s.rel != 0.0 ? signf(s.rel) : 1.0;
	}
	bezig = "loskomen";
	if (s.rel * los > 62.0 || s.rel * los < -20.0) {
		los = stil_t = 0.0;
		vast = NAN;
		return stuur;
	}
	if (s.hoek < 50.0) inp["jib_mode"] = "bak";
	return los * 0.47 * (s.u >= 0.0 ? 1.0 : -1.0);
}

/// Roerstand om op een koers ten opzichte van de wind te komen (graden).
double ZeilHulp::naar(double rel, const LesStand& s, const BoatPhysics& phys) {
	const double fout = deg_to_rad(wrapf(rel - s.rel, -180.0, 180.0));
	return clampf((fout * 2.2) * (s.u > -0.05 ? 1.0 : -1.0) + phys.r * 1.4, -1.0, 1.0) * 0.47;
}

}  // namespace lessen
