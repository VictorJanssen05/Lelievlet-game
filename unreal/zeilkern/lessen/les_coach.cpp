// Wat de instructeur zegt (scripts/academy/wsa/les_coach.gd).
#include "les_coach.h"

namespace lessen {

static constexpr double SUPERSTRAK = 0.3;   // minder dan dit deel van de goede stand: het zeil staat veel te ver binnen
static constexpr double BLIJFT = 3.0;       // s
static constexpr double TE_VER = 130.0;     // m van het midden van het oefenveld; geen les heeft meer dan 110 nodig

using Zin = std::string;

static bool heeft(const Zin& z, const char* stuk) { return z.find(stuk) != Zin::npos; }
static bool begint(const Zin& z, const char* stuk) { return z.rfind(stuk, 0) == 0; }

static constexpr double VOOR_OVERSTAG = 0.95;      // m/s; met drie man blijft hij met minder in de wind steken

/// De kant waar je heen stuurt om naar de wind toe of van de wind af te draaien.
static Zin kant(const LesStand& s, bool naar_wind) { return (s.rel < 0.0) == naar_wind ? "rechts" : "links"; }
static Zin naar_de_wind(const LesStand& s) { return "naar " + kant(s, true); }
static Zin van_de_wind(const LesStand& s) { return "naar " + kant(s, false); }

/// Een volle fok trekt de punt van de wind af en houdt vaart in de boot.
static bool fok_vol(const LesStand& s, const ZeilHulp& h) { return h.zeilen == "los" && !s.bak && s.fok_op > 0.5 && s.fok < 0.7; }
static const char* const FOK_LOS = "Laat ook de fok los ({fok_los}).";

static Zin boei_wordt_steiger(Zin z) {
	const size_t i = z.find("boei");
	return i == Zin::npos ? z : z.replace(i, 4, "steiger");
}

/// Staat het zeil goed voor deze koers?
static Zin over_schoot(const LesStand& s, const ZeilHulp& h, int niveau) {
	const double ruim = niveau >= 3 ? 0.16 : niveau == 2 ? 0.22 : 0.32;
	const double goed = LesStand::goede_schoot(s.hoek);
	const Zin wat = h.zeilen == "samen" ? "Je zeilen staan" : "Je grootzeil staat";
	if (s.schoot > goed + ruim) return wat + " te los: trek aan ({schoot_aan}).";
	if (s.schoot < goed - ruim || s.schoot < goed * SUPERSTRAK) return wat + " te strak: laat wat los ({schoot_los}).";
	if (h.zeilen != "los") return "";
	if (s.fok > goed + ruim) return "Je fok staat te los: trek aan ({fok_aan}).";
	if (s.fok < goed - ruim || s.fok < goed * SUPERSTRAK) return "Je fok staat te strak: laat wat los ({fok_los}).";
	return "";
}

static Zin over_weg(const LesOpdracht& o, const LesStand& s, int niveau) {
	if (niveau < 2) return "";
	const double b = s.peiling(o.doel());
	const double naast = wrapf(b - s.rel, -180.0, 180.0);      // + = doel ligt rechts van de punt
	if (absf(b) < 50.0) {      // doel ligt in de wind
		if (s.hoek > 72.0) return "De boei ligt in de wind. Stuur naar de wind toe: " + naar_de_wind(s) + ".";
		if (-b * signf(s.rel) > 40.0 || absf(naast) > 88.0) return s.u < VOOR_OVERSTAG ? "Maak eerst vaart: even rechtdoor." : "Nu overstag: stuur " + naar_de_wind(s) + ", door de wind heen.";
		if (s.hoek < 46.0) return "Niet recht naar de boei: stuur een beetje " + kant(s, false) + ".";      // daar komt de wind vandaan
		return niveau >= 3 ? "Houd deze koers. Straks ga je overstag." : "";
	}
	if (b * s.rel < 0.0 && absf(b) < 100.0 && absf(b) + s.hoek < 170.0) {      // aan de andere kant van de wind: zonder vaart blijf je daar steken
		if (s.u >= VOOR_OVERSTAG) return "Nu overstag: stuur " + naar_de_wind(s) + ", door de wind heen.";
		return s.hoek < 50.0 ? "Maak eerst vaart. Stuur van de wind af: " + van_de_wind(s) + "." : "Maak eerst vaart: even rechtdoor.";
	}
	if (niveau >= 3 && absf(naast) > 12.0) return Zin("De boei ligt ") + (naast > 0.0 ? "rechts" : "links") + ".";
	return "";
}

static Zin over_aanleggen(const LesOpdracht& o, const LesStand& s, const ZeilHulp& h, double af, int niveau) {
	if (o.lagerwal()) {
		if (af < 26.0 && s.groot_op > 0.5) return "Strijk nu je grootzeil ({groot_strijk}).";
		if (s.groot_op < 0.5 && s.fok_op > 0.5 && af < 16.0) return "Strijk ook de fok ({fok_strijk}).";
		return "";
	}
	if (af > 22.0) {
		const Zin weg = boei_wordt_steiger(over_weg(o, s, niveau));
		return weg.empty() && s.v < 0.5 && s.hoek > 40.0 && h.zeilen != "auto" ? over_schoot(s, h, niveau) : weg;      // ver weg bijna stil: eerst weer vaart
	}
	if (o.gemist(s)) return "Je bent erlangs. Vaar terug, of begin opnieuw ({opnieuw}).";
	const double nog = (o.doel().x - s.p.x) * signf(s.boeg.x) - o.getal_uit("lengte", STEIGER) * 0.5;
	if (af < 8.0 && nog > 1.0) {
		if (s.hoek < 72.0) return "Nog niet bij de steiger. Stuur iets van de wind af: " + van_de_wind(s) + ".";
		return "Vaar eerst door tot de oranje streep.";
	}
	const double hard = 0.4 + af * 0.1;
	if (af >= 8.0 && niveau >= 2 && s.v < hard) {
		const Zin weg = over_weg(o, s, niveau);
		if (!weg.empty() && !begint(weg, "Houd deze")) return boei_wordt_steiger(weg);
	}
	if (af < 4.5 && s.hoek > 30.0) return "Nu de punt in de wind: stuur " + naar_de_wind(s) + ".";
	if (s.v > hard && s.schoot > 0.9 && fok_vol(s, h)) return FOK_LOS;
	if (s.v > hard) return "Te hard! Laat de zeilen los ({schoot_los}).";
	if (af < 3.0) return "Bijna! Houd de punt in de wind.";
	if (s.v < 0.3 && s.hoek < 40.0) return "Te vroeg gestopt. Stuur van de wind af en vaar verder.";
	const double goed = LesStand::goede_schoot(s.hoek);
	if (af > 4.0 && s.hoek > 40.0 && s.schoot < goed * SUPERSTRAK && h.zeilen != "auto") return "Te strak! Laat een klein beetje los ({schoot_los}).";
	// staan ze al goed, dan maakt aantrekken hem juist trager
	if (s.v < 0.45 && af > 4.0 && s.hoek > 40.0 && s.schoot > goed + 0.04) return "Een klein beetje schoot aan ({schoot_aan}).";
	return niveau >= 3 ? "Mooi tempo. Kijk naar de oranje streep." : "";
}

static Zin over_redden(const LesOpdracht& o, const LesStand& s, int niveau) {
	if (niveau < 1) return "";
	const double ver = o.doel().distance_to(s.p);
	if (s.p.y > o.doel().y - 8.0 && ver > 3.5 && s.hoek > 40.0 && s.hoek < 150.0 && ver < 14.0 && o.t < 25.0) return "Stuur van de wind af, tot ver onder hem.";
	if (o.doel().y - s.p.y > 25.0 && s.hoek > 95.0) return "Ver genoeg. Stuur nu naar de wind toe: " + naar_de_wind(s) + ".";
	if (ver < 14.0 && s.v > 0.3 + ver * 0.07 && s.hoek < 85.0) return "Rustig: zeilen los ({schoot_los}).";
	return "";
}

void LesCoach::reset() { *this = LesCoach(); }

const std::string& LesCoach::stap(const LesOpdracht& o, const LesStand& s, const ZeilHulp& h, double af, int niveau, double dt) {
	t += dt;
	door_t += dt;
	const Zin nieuw = niveau <= 0 ? "" : kies(o, s, h, af, niveau);
	if (nieuw != kandidaat) {
		kandidaat = nieuw;
		k_t = 0.0;
	}
	k_t += dt;
	// "trek aan" en "stuur naar links" gaan meteen weg als het goed is, anders gaat een kind te ver door
	const bool vlot = heeft(zin, "{schoot_") || heeft(zin, "{fok_") || heeft(zin, ": naar ");
	if (nieuw != zin && ((k_t > 0.7 && t > BLIJFT) || zin.empty() || (vlot && k_t > 0.15))) {
		zin = nieuw;
		t = 0.0;
	}
	return zin;
}

std::string LesCoach::kies(const LesOpdracht& o, const LesStand& s, const ZeilHulp& h, double af, int niveau) {
	if (s.helling > 20.0) return "Te scheef! Laat de schoot los ({schoot_los}).";
	if (s.p.length() > TE_VER) return "Je bent te ver weg. Begin opnieuw ({opnieuw}).";
	if (h.bezig == "loskomen") return "Je ligt stil in de wind. De computer helpt je los.";
	if (h.bezig == "wending") return "Goed zo! De computer maakt de draai af.";
	if (h.bezig == "gijp") return Zin("Pas op voor de gijp, hoofd laag!") + (h.gijp_af ? " De computer draait door." : "");
	if (h.bezig == "remmen" && (o.tot_steiger(s) >= 4.5 || o.gemist(s))) return "De computer laat de zeilen los om te remmen.";
	if (door != 0.0) {      // halverwege de draai niet roepen dat het zeil klappert: dan stuurt een kind weer terug
		if (s.rel * door < -42.0 || door_t > 15.0 || s.u < 0.15) door = 0.0;
		else if (s.hoek < 50.0) return Zin("Doorsturen naar ") + (door < 0.0 ? "rechts" : "links") + "!";
	}
	const bool stil_goed = o.is_een_van({"stop", "deins", "strijk", "hijs", "aanleg", "drenkeling", "afvaart", "tempo", "anker"});
	const bool los = h.zeilen == "los";
	const bool voor_steiger = o.soort == "aanleg" && !o.lagerwal() && af > 3.0;
	const bool drijft = (!stil_goed || voor_steiger) && s.u < -0.1 && s.hoek < 80.0;
	if (drijft && los && !s.bak && s.fok_op > 0.5) return "Je drijft achteruit. Fok bak ({fok_over}) duwt de punt weg.";
	if (drijft) return "Je drijft achteruit, dan stuur je andersom: " + naar_de_wind(s) + ".";      // zo draait de punt van de wind af
	if (!stil_goed && s.hoek < 35.0 && s.v < 0.45) return Zin("Je ligt in de wind. ") + (los ? "Druk op {fok_over} en stuur één kant op." : "Stuur rustig één kant op.");
	if (!stil_goed && o.soort != "overstag" && s.hoek < 38.0 && s.u > 0.4 && niveau >= 2) return "Je zeil klappert. Stuur van de wind af: " + van_de_wind(s) + ".";
	if (los && s.bak && s.hoek > 45.0 && s.u > 0.5 && o.soort != "afvaart") return "De fok staat verkeerd: fok over ({fok_over}).";
	const Zin eigen = bij(o, s, h, af, niveau);
	if (begint(eigen, "Nu overstag")) {
		door = signf(s.rel);
		door_t = 0.0;
	}
	if ((begint(eigen, "Houd deze") || begint(eigen, "Maak eerst")) && h.zeilen != "auto") {      // eerst het zeil goed, dan pas complimenten
		const Zin zeil = over_schoot(s, h, niveau);
		return zeil.empty() ? eigen : zeil;
	}
	if (!eigen.empty()) return eigen;
	return !stil_goed && h.zeilen != "auto" && s.hoek > 40.0 ? over_schoot(s, h, niveau) : "";
}

std::string LesCoach::bij(const LesOpdracht& o, const LesStand& s, const ZeilHulp& h, double af, int niveau) {
	const Zin naar = naar_de_wind(s), weg = van_de_wind(s);
	const double goed = LesStand::goede_schoot(s.hoek);
	if (o.soort == "vaar") return over_weg(o, s, niveau);
	if (o.soort == "aanleg") return over_aanleggen(o, s, h, af, niveau);
	if (o.soort == "drenkeling") return over_redden(o, s, niveau);
	if (o.soort == "koers") {
		if (s.hoek < o.getal_uit("van", 0.0)) return "Stuur van de wind af: " + weg + ".";
		if (s.hoek > o.getal_uit("tot", 180.0)) return "Stuur naar de wind toe: " + naar + ".";
	} else if (o.soort == "overstag") {
		if (s.hoek > 75.0) return "Stuur eerst wat dichter naar de wind: " + naar + ".";
		// eenmaal begonnen met draaien roept hij niet halverwege weer "maak eerst vaart"
		draait = s.u > (draait ? 0.45 : 1.0);
		if (s.hoek > 40.0 && !draait) return "Maak eerst vaart: even rechtdoor.";
		if (s.hoek > 40.0 && niveau >= 2) return "Vaart genoeg! Stuur " + naar + ", door de wind heen.";
		if (s.hoek <= 40.0) return "Doorsturen " + naar + "!";
	} else if (o.soort == "gijp") {
		if (s.hoek < 150.0 || gijp_kant == 0.0) gijp_kant = signf(s.rel);      // vlak na recht voor de wind blijft het dezelfde kant op
		if (s.hoek < 140.0 && !h.wending && s.schoot < goed * 0.5) return "Laat de schoot eerst los ({schoot_los}). Dan draait hij beter.";
		// met een losse fok duwt het grootzeil de punt naar de wind, en dan helpt sturen niet
		if (s.hoek < 120.0 && h.zeilen == "los" && !s.bak && s.fok > goed + 0.2) return "Trek de fok aan ({fok_aan}) en stuur van de wind af: " + weg + ".";
		if (s.hoek < 150.0) return "Stuur van de wind af: " + weg + ".";
		if (!h.wending && s.schoot > 0.1) return "Trek nu de schoot helemaal aan ({schoot_aan}).";
		return Zin("Stuur rustig door naar ") + (gijp_kant < 0.0 ? "links" : "rechts") + " tot het zeil overkomt.";
	} else if (o.soort == "stop") {
		if (s.schoot < 0.7) return "Laat de zeilen los ({schoot_los}).";
		if (fok_vol(s, h)) return FOK_LOS;
		if (s.hoek > (s.v > 0.35 ? 50.0 : 75.0) && std::isnan(h.stuur_vast)) return "Stuur naar de wind toe: " + naar + ".";
	} else if (o.soort == "vaart") {
		if (s.schoot > goed + 0.15) return "Trek de zeilen aan ({schoot_aan}).";
		if (s.schoot < goed - 0.12 || s.schoot < goed * SUPERSTRAK) return "Te strak! Laat een klein beetje los ({schoot_los}).";
		return "Zo staan ze goed. Voel hoe hij versnelt!";
	} else if (o.soort == "tempo") {
		if (s.u > o.getal_uit("tot", 9.0)) return "Te hard: beetje los ({schoot_los}).";
		if (s.u < o.getal_uit("van", 0.0)) return "Te langzaam: beetje aan ({schoot_aan}).";
	} else if (o.soort == "deins") {
		if (s.hoek > 14.0 && fok_vol(s, h)) return FOK_LOS;
		// bijna stil heeft het roer geen kracht: het grootzeil draait de punt naar de wind
		if (h.zeilen == "los" && s.hoek > 50.0 && s.v < 0.5 && s.schoot > 0.35) return "Trek het grootzeil aan ({schoot_aan}) en stuur " + (s.u > -0.05 ? naar : weg) + ".";
		if (h.zeilen == "los" && s.hoek < 30.0 && s.schoot < 0.7) return "Laat het grootzeil weer los ({schoot_los}).";
		if (s.u > (s.hoek < 25.0 ? 0.15 : -0.05)) return s.hoek < 25.0 ? "Punt in de wind en wachten tot je stilligt." : "Stuur de punt in de wind: " + naar + ".";
		if (s.hoek > 14.0) return "Punt terug in de wind. Achteruit stuur je andersom: " + weg + ".";      // achteruit werkt het roer andersom
	} else if (o.soort == "afvaart") {
		if (s.hoek < 45.0 && h.zeilen != "auto") return (h.fok_zelf || h.zeilen == "los") && !s.bak ? "Fok bak ({fok_over}) duwt de punt weg." : "Stuur één kant op en houd vol.";
		if (s.schoot > goed + 0.2) return "Schoot aan ({schoot_aan}) en wegvaren.";
	} else if (o.soort == "anker") {
		if (s.anker) return "Goed zo. Laat de boot achteruit drijven tot de lijn strak staat.";
		if (s.hoek > 25.0) return "Stuur de punt in de wind: " + (s.u > -0.05 ? naar : weg) + ".";
		return s.v < 0.4 ? "Laat nu het anker zakken ({anker})." : "Punt in de wind en wachten tot je stilligt.";
	} else if (o.soort == "strijk") {
		if (s.anker) return "";
		if (s.hoek > 70.0 && s.v > 0.4) return "Stuur eerst naar de wind toe: " + naar + ".";
	}
	return "";
}

}  // namespace lessen
