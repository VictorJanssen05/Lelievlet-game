// De robot die een les voordoet (scripts/academy/wsa/les_robot.gd).
#include "les_robot.h"

namespace lessen {

static constexpr double KRUIS = 54.0;      // graden van de wind bij opkruisen
static constexpr double AANLEG_DOOR = 66.0;      // graden van de wind waar de steiger ligt als hij overstag gaat
static constexpr double WENDT = 0.95;      // m/s die je minstens nodig hebt voor een overstag

double LesRobot::stuur(Variant& inp, int nr, const LesOpdracht& o, const LesStand& s, const BoatPhysics& phys, double dt) {
	if (nr != bezig_met) {
		bezig_met = nr;
		fase = 0;
		t = wend = som = 0.0;
		weg = false;
		over = o.is_een_van({"aanleg", "drenkeling"}) ? 66.0 : KRUIS - 5.0;      // wie langzaam aankomt, verlijert meer
		kant = s.rel != 0.0 ? signf(s.rel) : 1.0;
	}
	t += dt;
	rak += dt;
	inp["jib_mode"] = "normal";
	if (!o.is_een_van({"strijk", "aanleg", "anker"})) inp["main_hoist"] = inp["jib_hoist"] = 1.0;
	const Vaart w{inp, o, s, phys, dt};
	const double boeg = signf(s.rel);
	if (o.soort == "vaar") return gijpend(w, ga(w, o.doel(), o.getal_uit("geul", GD_INF), o.getal_uit("geul_x", 0.0)));
	if (o.soort == "overstag") return overstag(w);
	if (o.soort == "gijp") return gijp(w);
	if (o.soort == "aanleg") return aanleg(w);
	if (o.soort == "drenkeling") return drenkeling(w);
	if (o.soort == "afvaart") return afvaart(w);
	if (o.soort == "deins") return deins(w);
	if (o.soort == "koers") {
		const double k = o.d.has("boeg") ? (o.tekst_uit("boeg") == "links" ? 1.0 : -1.0) : kant;
		trim(w);
		return houd(w, k * clampf((o.getal_uit("van", 0.0) + o.getal_uit("tot", 0.0)) * 0.5, KRUIS, 165.0));
	}
	if (o.soort == "vaart") {
		trim(w);
		return houd(w, boeg * clampf(s.hoek, 60.0, 130.0));
	}
	if (o.soort == "tempo") {
		regel(w, (o.getal_uit("van", 0.0) + o.getal_uit("tot", 0.0)) * 0.5);
		return houd(w, boeg * 62.0);
	}
	if (o.soort == "vlaag") {
		trim(w);
		if (s.helling > o.getal_uit("max_helling", 20.0) * 0.6) inp["sheet"] = move_toward(getal(inp["sheet"]), 0.8, dt * 0.9);
		return houd(w, boeg * 60.0);
	}
	if (o.soort == "anker") {      // de punt in de wind houden; het anker laten zakken doet wie de robot gebruikt
		schoten(w, 1.0, 1.0, 2.0);
		return houd(w, 0.0);
	}
	// stoppen, strijken en hijsen: zeilen los en de punt schuin in de wind
	const std::string z = o.tekst_uit("zeil");
	if (o.soort == "strijk" && z != "fok") inp["main_hoist"] = 0.0;
	if (o.soort == "strijk" && z != "groot") inp["jib_hoist"] = 0.0;
	schoten(w, 1.0, 1.0, 2.0);
	return houd(w, boeg * (o.soort == "stop" ? (s.u > 0.5 ? 35.0 : 55.0) : o.soort == "strijk" ? 45.0 : 50.0));
}

void LesRobot::schoten(const Vaart& w, double groot, double fok, double snel) {
	const double stap = w.dt * snel * 0.5;
	w.inp["sheet"] = move_toward(getal(w.inp["sheet"]), clampf(groot, 0.0, 1.0), stap);
	w.inp["jib_sheet"] = move_toward(getal(w.inp["jib_sheet"]), clampf(fok, 0.0, 1.0), stap);
}

void LesRobot::trim(const Vaart& w) {
	const double g = LesStand::goede_schoot(w.s.hoek);
	schoten(w, g, g);
}

/// Vaart regelen met de schoot: te hard = los, te langzaam = aan.
void LesRobot::regel(const Vaart& w, double wil) {
	const double doe = w.s.u < wil ? LesStand::goede_schoot(w.s.hoek) : 1.0;
	schoten(w, doe, doe, 1.4);
}

/// Roer om op koers rel (graden van de wind) te komen, zonder door de wind te draaien.
double LesRobot::houd(const Vaart& w, double rel) {
	const double f = deg_to_rad(wrapf(rel - w.s.rel, -180.0, 180.0));
	som = clampf(som + f * w.dt, -0.4, 0.4);
	return clampf((f * 2.2 + som * 0.7) * (w.s.u > -0.05 ? 1.0 : -1.0) + w.phys.r * 1.4, -1.0, 1.0) * ROBOT_ROER;
}

/// Ga door de wind naar de andere boeg. Geeft het roer terug, of NAN als hij klaar is.
double LesRobot::wending(const Vaart& w) {
	wend_t += w.dt;
	const double voorbij = w.s.rel * wend;
	if (voorbij > 46.0) {
		kant = wend;
		wend = rak = som = 0.0;
		return NAN;
	}
	if (wend_t > 22.0) {
		kant = signf(w.s.rel);
		wend = rak = 0.0;
		return NAN;
	}
	schoten(w, 0.16, 0.2);
	if (voorbij > 0.0 && voorbij < 38.0) w.inp["jib_mode"] = "bak";
	if (voorbij > 30.0) return houd(w, wend * 58.0);
	return wend * ROBOT_ROER * (w.s.u > -0.02 ? 1.0 : -1.0);
}

/// Vaar naar een punt; kruist op als het in de wind ligt.
double LesRobot::ga(const Vaart& w, const Vector2& naar, double half, double hx) {
	const LesStand& s = w.s;
	if (wend != 0.0) {
		const double r = wending(w);
		if (!std::isnan(r)) return r;
	}
	const double b = s.peiling(naar);
	trim(w);
	if (s.hoek < 40.0 && s.u < 0.4) {      // stil in de wind: fok bak
		w.inp["jib_mode"] = "bak";
		w.inp["sheet"] = 1.0;
		return signf(s.rel) * ROBOT_ROER * (s.u >= 0.0 ? 1.0 : -1.0);
	}
	if (absf(b) < KRUIS) {
		const bool haalt = -b * kant > over;      // op de andere boeg haal je hem
		const bool rand = (s.p.x - hx) * kant > half - 7.0;
		if ((haalt || rand || (over < 60.0 && rak > 40.0 && -b * kant > 25.0)) && s.u > WENDT && rak > 4.0) {
			wend = -kant;
			wend_t = 0.0;
		}
		return houd(w, kant * KRUIS);
	}
	if (b * s.rel < 0.0 && absf(b) + s.hoek < 180.0) {      // aan de andere kant van de wind
		const bool redt = w.o.soort == "drenkeling", legt_aan = w.o.soort == "aanleg";
		const double door = redt ? 70.0 : legt_aan ? AANLEG_DOOR : 0.0;      // een zware boot verlijert veel als hij langzaam aankomt: iets verder doorvaren
		if (s.u > (redt ? 1.12 : WENDT) && s.hoek < 75.0 && absf(b) > door) {
			wend = signf(b);
			wend_t = 0.0;
		}
		return houd(w, signf(s.rel) * 58.0);
	}
	kant = signf(b);
	return houd(w, b);
}

/// Komt de wind bijna recht van achteren, dan de schoot eerst binnen.
double LesRobot::gijpend(const Vaart& w, double r) const {
	if (w.s.hoek > 163.0 && wend == 0.0) {
		w.inp["sheet"] = move_toward(getal(w.inp["sheet"]), 0.12, w.dt * 0.9);
		if (getal(w.inp["sheet"]) > 0.35) return r * 0.25;
	}
	return r;
}

double LesRobot::overstag(const Vaart& w) {
	if (wend != 0.0) {
		const double r = wending(w);
		if (!std::isnan(r)) return r;
	}
	trim(w);
	if ((w.s.u > 1.25 || (w.s.u > WENDT && rak > 14.0)) && w.s.hoek < 65.0 && rak > 7.0 && w.o.gedraaid < static_cast<int>(w.o.getal_uit("keer", 1))) {
		wend = -signf(w.s.rel);
		wend_t = 0.0;
	}
	return houd(w, signf(w.s.rel) * (KRUIS + 2.0));
}

double LesRobot::gijp(const Vaart& w) {
	const LesStand& s = w.s;
	if (fase == 0) {      // afvallen tot bijna voor de wind, schoot erbij
		mik_kant = signf(s.rel);
		trim(w);
		if (s.hoek > 160.0) fase = 1;
		return houd(w, mik_kant * 166.0);
	}
	if (fase == 1) {
		w.inp["sheet"] = move_toward(getal(w.inp["sheet"]), 0.1, w.dt * 0.45);
		if (getal(w.inp["sheet"]) < 0.13) {
			fase = 2;
			t = 0.0;
		}
		return houd(w, mik_kant * 168.0);
	}
	// schoot binnen houden tot de giek over is, dan pas vieren
	const bool is_over = s.giek * mik_kant < -2.0;
	if (is_over) w.inp["sheet"] = move_toward(getal(w.inp["sheet"]), LesStand::goede_schoot(s.hoek), w.dt * 0.4);
	w.inp["jib_sheet"] = LesStand::goede_schoot(s.hoek);
	if (t > 25.0) fase = 0;      // niet gelukt: nog eens
	return houd(w, -mik_kant * (is_over ? (ja(w.o.d.get("plat", false)) ? 160.0 : 145.0) : 146.0));
}

/// Punt in de wind tot je stil ligt, dan achteruit, punt recht in de wind houden (roer werkt andersom).
double LesRobot::deins(const Vaart& w) const {
	schoten(w, 0.06, 1.0, 2.0);      // grootzeil strak werkt als een windvaan, een strakke fok duwt de punt weg
	return clampf((deg_to_rad(-w.s.rel) * 2.5) * (w.s.u > 0.0 ? 1.0 : -1.0) + w.phys.r * 1.6, -1.0, 1.0) * 0.6;
}

double LesRobot::afvaart(const Vaart& w) {
	if (fase == 0) {
		if (w.s.hoek > 62.0) fase = 1;
		w.inp["jib_mode"] = w.s.hoek < 50.0 ? "bak" : "normal";
		schoten(w, 1.0, 0.2, 2.0);
		return signf(w.s.rel) * ROBOT_ROER * (w.s.u >= 0.0 ? 1.0 : -1.0);
	}
	trim(w);
	return houd(w, signf(w.s.rel) * w.o.getal_uit("koers", 95.0));
}

}  // namespace lessen
