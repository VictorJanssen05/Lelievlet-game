// Een oefening bij een ponton varen, ronde na ronde (scripts/academy/wsa/ponton_oefening.gd). De opdrachten zelf: lessen/les_opdracht.cpp.
#include "ponton_spel.h"

namespace vletspel {

using namespace zeil;
using namespace lessen;

static constexpr double DICHTBIJ = 75.0;     // m: zo ver van een ponton kun je een oefening kiezen
static constexpr double WEG = 190.0;         // m: zo ver weg stopt de oefening
static constexpr double WAAROM = 9.0;        // s dat de tip na een mislukte poging blijft staan
static constexpr double UITSLAG = 8.0;       // s dat de uitslag blijft staan voor de volgende ronde
static constexpr double VAN_BOORD = 30.0;    // s: zo lang mag je van boord zijn
static constexpr double AAN_KANT = 16.0;     // m van het midden: dan lig je bij het ponton
static constexpr double MIKPUNT_HOOG = 0.64; // m boven het water: zo hoog zit de onderkant van het mikpunt in het model

static bool reis(const LesOpdracht& o) { return ja(o.d.get("reis", false)); }      // alleen erheen varen, telt niet mee

void PontonSpel::kies(int nr, const std::string& id, bool met_robot) {
	for (const Variant& o : oefeningen) {
		if (tekst(o["id"]) != id) continue;
		if (bezig()) voor();
		de_oefening = o;
		ponton = nr;
		waarom_t = van_boord = 0.0;
		voordoen = met_robot;
		if (met_robot) gekozen = static_cast<int>(geheel(o["wsa"]));
		env.gust_enabled = !met_robot;      // de robot kan geen vlagen aan, net als in de lessen
		robot = LesRobot();
		was_beurt = true;
		ronde();
		if (meld) meld();
		return;
	}
}

void PontonSpel::stop(const std::string& tekst) {
	if (!bezig()) return;
	voor();      // je krijgt je eigen schoten terug
	loop.reset();
	env.gust_enabled = true;
	de_oefening = Variant();
	ponton = -1;
	zin.clear();
	uitslag.clear();
	spullen.clear();
	spullen_versie++;
	bericht = tekst;
	if (meld) meld();
}

int PontonSpel::oefening_nr() const {
	for (int i = 0; bezig() && i < oefeningen.size(); i++) if (tekst(oefeningen[i]["id"]) == tekst(de_oefening["id"])) return i;
	return -1;
}

void PontonSpel::opnieuw() {
	if (!bezig()) return;
	voor();
	ronde();
	roep("Opnieuw!");
}

void PontonSpel::zet_niveau(int n) {
	gekozen = n;
	if (!bezig()) return;
	voor();
	ronde();
}

void PontonSpel::leg_veld() {
	veld = Oefenveld(Pontons::LIJST[ponton].plek(), env.wind_base_from, 100.0);
}

void PontonSpel::ronde() {
	uitslag_t = -1.0;
	uitslag.clear();
	leg_veld();
	pas = passend(de_oefening, veld, vrij);
	de_les = als_les(de_oefening, lijn, niveau(), ponton, pas);
	kop = tekst(de_les["titel"]);
	loop = std::make_unique<LesLoop>(de_les, veld, lijn.oorzaken);
	loop->begin_hier(phys, env, inp);
	coach.reset();
	leg_spullen();
}

void PontonSpel::na(double kr, double dt, bool vast) {
	if (!is_equal_approx(veld.wind_van, env.wind_base_from)) {      // de wind draait en het ponton draait mee
		leg_veld();
		loop->veld = veld;
		if (passend(de_oefening, veld, vrij) != pas) ronde();      // de boeien moeten ergens anders liggen
		leg_spullen();
	}
	loop->stand.lees(phys, env, veld, inp);
	if (voordoen) kr = laat_robot(dt);
	const bool gestreken = loop->stand.groot_op < 0.5 && loop->stand.fok_op < 0.5;
	loop->hulp.na(inp, kr, loop->stand, phys, dt, loop->tot_steiger(), loop->stil_mag() || gestreken || loop->af || vast);
}

double PontonSpel::laat_robot(double dt) {
	const LesStand& s = loop->stand;
	if (s.anker ? reis(loop->opdracht()) : wil_anker() && s.v < 0.3 && s.hoek < 25.0) anker_om();
	const double kr = robot.stuur(inp, loop->poging, loop->opdracht(), s, phys, dt);
	inp["player"] = inp["rudder"] = kr;
	inp["free_helm"] = false;
	return kr;
}

void PontonSpel::stap(double dt, double klap) {
	if (uitslag_t >= 0.0) return;
	const Ponton& p = Pontons::LIJST[ponton];
	if (klap > 0.0 && phys.impact_point.distance_to(p.plek()) < p.lang * 0.5 + 1.5) loop->stoot(klap);
	switch (loop->stap(phys, env, inp, dt)) {
		case LesLoop::KLAAR:
			if (!reis(loop->opdrachten[static_cast<size_t>(loop->nu - 1)])) roep("Goed zo!");
			coach.reset();
			leg_spullen();
			break;
		case LesLoop::OPNIEUW: mislukt(); break;
		case LesLoop::EINDE: klaar(); break;
		default: break;
	}
}

/// Te hard aangelegd: probeer het daarna nog eens.
void PontonSpel::mislukt() {
	const LesOpdracht& o = loop->opdracht();
	const std::string beter = o.oorzaak.leeg() ? o.tip : o.tip + " Nu beter: " + o.oorzaak.beter;
	voor();
	ronde();
	waarom = beter;
	waarom_t = WAAROM;
}

/// De uitslag staat bovenin terwijl je doorvaart, en daarna begint vanzelf de volgende ronde.
void PontonSpel::klaar() {
	double som = 0.0;
	int tel = 0;
	std::string tip;
	for (const LesOpdracht& o : loop->opdrachten) {
		if (reis(o)) continue;
		som += o.punten;
		tel++;
		if (tip.empty() && o.punten < 3) tip = o.tip;
	}
	const int n = std::clamp(static_cast<int>(std::lround(som / std::max(1, tel))), 1, 3);
	lijn.bewaar(de_les, n, true);
	static const char* const NAAM[] = {"", "Gelukt!", "Goed gedaan!", "Netjes gevaren!"};
	uitslag = std::string(NAAM[n]) + " " + std::to_string(n) + " van de 3 sterren";
	const Oorzaak w = loop->oorzaak();
	zin = !w.leeg() ? "Volgende keer: " + w.beter : !tip.empty() ? tip : "Alles ging goed.";
	roep("Klaar!");
	uitslag_t = UITSLAG;
	spullen.clear();
	spullen_versie++;
	if (meld) meld();      // de volgende is aan de beurt
}

void PontonSpel::roep(const std::string& tekst) {
	geroepen = tekst;
	geroepen_t = 2.4;
}

void PontonSpel::verder(double dt, bool aan_boord) {
	geroepen_t = maxf(0.0, geroepen_t - dt);
	const Vector2 hier(phys.pos.x, phys.pos.z);
	bij = Pontons::welke(hier, DICHTBIJ);
	if (!bezig()) return;
	van_boord = aan_boord ? 0.0 : van_boord + dt;
	if (hier.distance_to(Pontons::LIJST[ponton].plek()) > WEG) return stop("Ver van het ponton: de oefening is gestopt");
	if (van_boord > VAN_BOORD) return stop();
	if (uitslag_t < 0.0) {
		zin = wat_nu(dt);
		return;
	}
	uitslag_t -= dt;
	if (uitslag_t < 0.0) {
		voor();
		ronde();
	}
}

std::string PontonSpel::beurt() {
	kop = tekst(de_les["titel"]);
	const std::vector<OefenPlek> r = rij ? rij() : std::vector<OefenPlek>();
	std::string voor_jou;
	size_t mijn = 0;
	while (mijn < r.size() && !r[mijn].jij) mijn++;
	if (mijn > 0 && mijn < r.size()) voor_jou = r[0].naam;
	if (r.size() > 1) {
		constexpr size_t PAST = 4;      // namen naast elkaar in de balk
		kop += "     Volgorde: ";
		for (size_t i = 0; i < std::min(r.size(), PAST); i++) kop += (i ? ", " : "") + (r[i].jij ? std::string("jij") : r[i].naam);
		if (r.size() > PAST) kop += " en nog " + std::to_string(r.size() - PAST);
	}
	if (voor_jou.empty() && !was_beurt) roep("Jij bent aan de beurt!");
	was_beurt = voor_jou.empty();
	return voor_jou;
}

std::string PontonSpel::wat_nu(double dt) {
	const LesOpdracht& o = loop->opdracht();
	const LesStand& s = loop->stand;
	std::string uit = coach.stap(o, s, loop->hulp, loop->tot_steiger(), static_cast<int>(geheel(de_les["tips"])), dt);
	const std::string voor_jou = beurt();
	const bool aan_kant = s.p.length() < AAN_KANT;
	if (waarom_t > 0.0) {
		waarom_t -= dt;
		uit = waarom;
	} else if (reis(o) && s.anker) {
		uit = "Je ligt nog voor anker. Haal het op ({anker}).";
	} else if (reis(o) && s.groot_op < 0.5) {
		uit = aan_kant ? "Wrik eerst weg van het ponton: {schoot_aan} = vooruit, {schoot_los} = achteruit." : "Hijs je zeilen ({groot_strijk} en {fok_strijk}).";
	} else if (!voor_jou.empty() && !aan_kant && !reis(o)) {
		uit = voor_jou + " is aan de beurt. Wacht even bij de boei en kijk mee.";
	}
	const size_t i = uit.find("{opnieuw}");      // met de controller zit dat hier in het actiewiel
	return i == std::string::npos ? uit : uit.replace(i, 9, "{oefen_opnieuw}");
}

/// Alleen het doel van nu.
void PontonSpel::leg_spullen() {
	spullen.clear();
	spullen_versie++;
	const LesOpdracht& o = loop->opdracht();
	if (!o.heeft_doel()) return;
	Vector2 w = veld.naar_wereld(o.doel());
	const bool aanleg = o.soort == "aanleg";
	if (aanleg) w = w + veld.op * (o.lagerwal() ? -0.18 : 0.18);
	spullen.push_back({aanleg ? Voorwerp::MIKPUNT : o.soort == "drenkeling" ? Voorwerp::DRENKELING : Voorwerp::BOEI_GEEL,
			{w.x, aanleg ? Pontons::LIJST[ponton].dek - MIKPUNT_HOOG : 0.0, w.y}, aanleg ? Pontons::yaw(env.wind_base_from) : 0.0, 1.0, true});
}

}  // namespace vletspel
