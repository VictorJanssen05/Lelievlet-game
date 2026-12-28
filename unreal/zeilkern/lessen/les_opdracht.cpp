// Wanneer is een opdracht klaar, en hoe netjes ging het? (scripts/academy/wsa/les_opdracht.gd)
#include "les_opdracht.h"

namespace lessen {

static constexpr double HALF_BREED = 1.0;
static constexpr double STIL = 0.35;       // m/s
static constexpr double HARD = 0.8;        // m/s, zo hard mag je de steiger niet raken

LesOpdracht::LesOpdracht(const Variant& def) : d(def), soort(tekst(def["soort"])) {}

Vector2 LesOpdracht::doel() const { return d.has("naar") ? plek(d["naar"]) : d.has("bij") ? plek(d["bij"]) : Vector2(); }

bool LesOpdracht::is_een_van(std::initializer_list<const char*> soorten) const {
	for (const char* x : soorten)
		if (soort == x) return true;
	return false;
}

bool LesOpdracht::is_gemeld(const std::string& id) const { return std::find(gemeld.begin(), gemeld.end(), id) != gemeld.end(); }

void LesOpdracht::fout(const std::string& id, const std::string& zin) {
	if (klaar || is_gemeld(id)) return;
	gemeld.push_back(id);
	fouten.push_back(zin);
}

void LesOpdracht::stap(const LesStand& s, double dt, const Gebeurtenissen& g) {
	if (klaar || mislukt) return;
	if (t == 0.0) begin = s.p;
	t += dt;
	let_op(s, dt, g);
	if (soort == "vaar") vaar(s);
	else if (soort == "koers") koers(s, dt);
	else if (soort == "overstag") overstag(s, dt, g);
	else if (soort == "gijp") gijp(s, dt, g);
	else if (soort == "vaart") vaart(s, dt);
	else if (soort == "tempo") tempo(s, dt);
	else if (soort == "stop") stop(s, dt);
	else if (soort == "deins") deins(s, dt);
	else if (soort == "vlaag") vlaag(s, dt);
	else if (soort == "aanleg") aanleg(s, dt, g);
	else if (soort == "afvaart") afvaart(s, g);
	else if (soort == "drenkeling") drenkeling(s);
	else if (soort == "anker") anker(s, dt);
	else zeilen(s, soort == "strijk");
}

/// Fouten die bij elke opdracht tellen.
void LesOpdracht::let_op(const LesStand& s, double dt, const Gebeurtenissen& g) {
	for (const auto& e : g)
		if (e.soort == "klapgijp") fout("klapgijp", "Klapgijp: haal eerst de schoot in.");
	if (s.helling > 27.0) fout("scheef", "De boot ging te scheef: laat de schoot los in een vlaag.");
	if (is_een_van({"stop", "deins", "aanleg", "drenkeling", "strijk", "hijs", "afvaart", "anker"})) return;
	in_wind = s.hoek < 35.0 && s.v < 0.4 ? in_wind + dt : 0.0;
	if (in_wind > 6.0) fout("in_wind", "Je bleef stil in de wind liggen: maak eerst vaart.");
}

void LesOpdracht::af(int basis, const std::string& wat) {
	klaar = true;
	deel = 1.0;
	punten = std::clamp(basis - static_cast<int>(fouten.size()), 1, 3);
	tip = fouten.empty() ? wat : fouten[0];
}

void LesOpdracht::vaar(const LesStand& s) {
	const double ver = maxf(1.0, begin.distance_to(doel()));
	const double nog = s.p.distance_to(doel());
	deel = maxf(deel, clampf(1.0 - nog / ver, 0.0, 1.0));
	if (d.has("geul") && absf(s.p.x - getal_uit("geul_x", 0.0)) > getal_uit("geul", 0.0)) fout("geul", "Je kwam buiten de vaargeul: ga eerder overstag.");
	if (nog < getal_uit("straal", 8.0)) {
		const bool traag = t > getal_uit("tijd", 9999.0);
		af(traag ? 2 : 3, traag ? "Het kan sneller: houd de zeilen bol en vaar niet te dicht bij de wind." : "");
	}
}

void LesOpdracht::koers(const LesStand& s, double dt) {
	bool goed = s.hoek >= getal_uit("van", 0.0) && s.hoek <= getal_uit("tot", 0.0) && s.u > 0.5;
	if (d.has("boeg")) goed = goed && (s.rel > 0.0) == (tekst_uit("boeg") == "links");      // "links" = wind van links (bakboord)
	if (goed) {
		houd += dt;
	} else if (houd > 1.5) {
		houd = maxf(0.0, houd - dt * 0.5);
		fout("koers", "Je week van je koers af: kijk naar een punt op de wal.");
	}
	deel = houd / getal_uit("sec", 1.0);
	if (deel >= 1.0) af(3);
}

void LesOpdracht::overstag(const LesStand& s, double dt, const Gebeurtenissen& g) {
	if (s.hoek < 45.0 || wending_t > 0.0) laagste = minf(laagste, s.v);
	for (const auto& e : g) {
		if (e.soort == "overstag") {
			gedraaid++;
			wending_t = 0.001;
		} else if (e.soort == "overstag_mislukt") {
			fout("mislukt", "Je kwam niet door de wind: maak meer vaart en draai door.");
		}
	}
	if (wending_t > 0.0) wending_t += dt;
	const int nodig = static_cast<int>(getal_uit("keer", 1));
	deel = (gedraaid + (s.hoek > 45.0 ? 0.0 : 0.5)) / (nodig + 0.5);
	// klaar als de boot na de laatste wending weer vaart
	if (gedraaid >= nodig && wending_t > 1.0 && s.hoek > 40.0 && s.u > 0.7) {
		const bool net = laagste >= getal_uit("min_vaart", 0.0) && wending_t < getal_uit("vlot", 99.0);
		af(net ? 3 : 2, net ? "" : "Je verloor veel vaart: draai rustig en houd de zeilen strak.");
	}
}

void LesOpdracht::gijp(const LesStand& s, double dt, const Gebeurtenissen& g) {
	for (const auto& e : g) {
		if (e.soort == "gijp" || e.soort == "klapgijp") {
			gedraaid++;
			wending_t = 0.001;
		} else if (e.soort == "overstag") {
			fout("verkeerd", "Dat was overstag. Gijpen doe je met de wind van achteren.");
		}
	}
	const int nodig = static_cast<int>(getal_uit("keer", 1));
	if (wending_t > 0.0) {
		wending_t += dt;
		if (wending_t < 6.0 && ja(d.get("plat", false)) && s.hoek < 135.0) fout("plat", "Je draaide te ver door: houd de wind recht achter.");
	}
	deel = gedraaid / (nodig + 0.3);
	if (gedraaid >= nodig && wending_t > 3.0) af(3);
}

void LesOpdracht::vaart(const LesStand& s, double dt) {
	const double ms = getal_uit("ms", 1.0), sec = getal_uit("sec", 3.0);
	houd = s.u >= ms ? houd + dt : maxf(0.0, houd - dt);
	deel = clampf(s.u / ms * 0.6 + 0.4 * houd / sec, 0.0, 1.0);
	if (houd >= sec) af(3);
}

void LesOpdracht::tempo(const LesStand& s, double dt) {
	if (s.u >= getal_uit("van", 0.0) && s.u <= getal_uit("tot", 0.0) && s.hoek < 100.0) {
		houd += dt;
	} else if (houd > 1.0) {
		houd = maxf(0.0, houd - dt * 0.5);
		fout("tempo", "De vaart ging op en neer: doe kleine beetjes schoot.");
	}
	deel = houd / getal_uit("sec", 1.0);
	if (deel >= 1.0) af(3);
}

void LesOpdracht::stop(const LesStand& s, double dt) {
	houd = s.v < STIL ? houd + dt : maxf(0.0, houd - dt);
	deel = clampf(houd / getal_uit("sec", 1.0), 0.0, 1.0);
	if (deel >= 1.0) {
		const bool bij = (heeft_doel() ? s.p.distance_to(doel()) : 0.0) < getal_uit("straal", 15.0);
		af(bij ? 3 : 2, bij ? "" : "Je lag wat ver van de boei.");
	}
}

void LesOpdracht::deins(const LesStand& s, double dt) {
	if (s.u < -0.05) houd += -s.u * dt;
	if (houd > 1.0 && s.u > 0.5) {
		fout("deins", "Je ging weer vooruit: houd de punt recht in de wind.");
		houd = 0.0;
	}
	deel = clampf(houd / (getal_uit("lengtes", 1.0) * LENGTE), 0.0, 1.0);
	if (deel >= 1.0) af(3);
}

void LesOpdracht::vlaag(const LesStand& s, double dt) {
	if (s.helling > getal_uit("max_helling", 20.0)) fout("vlaag", "In een vlaag ging je te scheef: laat meteen wat schoot los.");
	if (s.v > 0.8) houd += dt;
	deel = houd / getal_uit("sec", 1.0);
	if (deel >= 1.0) af(3);
}

bool LesOpdracht::gemist(const LesStand& s) const {
	const double x = s.p.x - doel().x;
	return absf(x) > getal_uit("lengte", STEIGER) * 0.5 + 3.0 && signf(x) * s.boeg.x > -0.35 && tot_steiger(s) < 9.0;
}

/// De steiger ligt dwars op de wind; bij hogerwal lig je eronder.
double LesOpdracht::tot_steiger(const LesStand& s) const {
	const double kant = lagerwal() ? -1.0 : 1.0;
	const double steekt = BOEG * absf(s.boeg.y) + HALF_BREED * absf(s.boeg.x);
	return (doel().y - s.p.y) * kant - steekt;
}

void LesOpdracht::aanleg(const LesStand& s, double dt, const Gebeurtenissen& g) {
	const double weg = tot_steiger(s);
	const double opzij = absf((s.p.x + s.boeg.x * BOEG * 0.8) - doel().x);
	const bool langs = opzij < getal_uit("lengte", STEIGER) * 0.5;
	deel = maxf(deel, clampf(1.0 - s.p.distance_to(doel()) / maxf(1.0, begin.distance_to(doel())), 0.0, 0.95));
	if (weg > 3.0 && weg < 25.0 && s.hoek > 75.0) ruim = true;
	for (const auto& e : g) {
		if (e.soort != "stoot" || !langs) continue;
		aankomst = maxf(aankomst, e.v);
		if (e.v >= HARD) {
			mislukt = true;
			tip = "Te hard! Laat de zeilen eerder los.";
			return;
		}
	}
	if (!langs || weg > 1.3 || weg < -2.5) {
		houd = 0.0;
		return;
	}
	if (aankomst < 0.0) aankomst = 0.0;
	if (s.v < STIL) houd += dt;
	if (houd < 1.0) return;
	if (lagerwal() && s.groot_op > 0.5) fout("zeil", "Aan lagerwal strijk je het grootzeil voordat je aanlegt.");
	if (tekst_uit("manier") == "opschieter" && !ruim) fout("manier", "Bij een opschieter kom je met halve wind en draai je op het laatst de wind in.");
	if (aankomst > getal_uit("zacht", 0.5)) fout("tik", "Je tikte de steiger flink aan: iets eerder remmen.");
	if (opzij > getal_uit("marge", 99.0)) fout("marge", "Je lag naast de plek: mik eerder op de oranje streep.");
	af(3);
}

void LesOpdracht::afvaart(const LesStand& s, const Gebeurtenissen& g) {
	for (const auto& e : g)
		if (e.soort == "stoot" && t > 4.0 && e.v > 0.25) fout("steiger", "Je raakte de steiger: wacht tot de punt goed weg wijst.");
	const double ver = s.p.distance_to(begin), weg = getal_uit("weg", 1.0);
	deel = clampf(ver / weg, 0.0, 1.0);
	if (ver >= weg && s.u > 0.5) af(3);
}

void LesOpdracht::drenkeling(const LesStand& s) {
	const Vector2 r = doel() - s.p;
	const double langs = clampf(r.dot(s.boeg), -BOEG, BOEG);
	const double weg = (r - s.boeg * langs).length() - HALF_BREED;
	deel = t > 15.0 ? clampf(1.0 - r.length() / 40.0, 0.0, 0.95) : 0.0;
	if (weg > 2.2) {
		te_hard_nu = false;
		return;
	}
	if (s.v > 0.75) {
		if (!te_hard_nu && s.v > 1.0 && t > 12.0) {
			te_hard_nu = true;
			fout("hard", "Je kwam te hard langs: laat de zeilen eerder los.");
		}
		return;
	}
	if (t < 8.0) return;      // net overboord
	const Vector2 dwars(s.boeg.y, -s.boeg.x);      // rechts van de boot
	if (r.dot(dwars) * -signf(s.rel) <= -0.4) fout("lij", "Haal iemand binnen aan loef, dus waar de wind vandaan komt, vlak achter de stag.");
	if (t > getal_uit("tijd", 9999.0)) fout("tijd", "Het duurde lang: draai meteen en houd je rondje klein.");
	af(3);
}

/// Zeilen strijken of hijsen.
void LesOpdracht::zeilen(const LesStand& s, bool strijken) {
	const std::string z = tekst_uit("zeil");
	if (strijken) {
		const double nog = maxf(z != "fok" ? s.groot_op : 0.0, z != "groot" ? s.fok_op : 0.0);
		deel = 1.0 - nog;
		if (nog < 0.05) af(3);
	} else {
		deel = minf(z != "fok" ? s.groot_op : 1.0, z != "groot" ? s.fok_op : 1.0);
		if (deel > 0.95) af(3);
	}
}

/// Punt in de wind, stilliggen, anker laten zakken, achteruit drijven tot de lijn strak staat.
void LesOpdracht::anker(const LesStand& s, double dt) {
	if (!s.anker) {
		if (ligt) fout("los", "Het anker ging te vroeg op: wacht tot de lijn strak staat.");
		ligt = false;
		houd = 0.0;
		deel = (s.hoek < 30.0 ? 0.2 : 0.0) + (s.v < STIL ? 0.2 : 0.0);
		return;
	}
	if (!ligt) {
		ligt = true;
		if (s.u > 0.5) fout("vaart", "Je voer nog. Laat het anker pas zakken als je stilligt.");
		if (s.hoek > 40.0) fout("hoek", "Leg eerst de punt in de wind, en laat dan het anker zakken.");
	}
	if (s.lijn_strak && s.v < 0.7) houd += dt;
	const double sec = getal_uit("sec", 6.0);
	deel = 0.5 + 0.5 * minf(1.0, houd / sec);
	if (houd >= sec) af(3);
}

}  // namespace lessen
