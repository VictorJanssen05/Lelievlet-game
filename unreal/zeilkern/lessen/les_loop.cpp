// Een les afwerken: opdracht na opdracht (scripts/academy/wsa/les_loop.gd).
#include "les_loop.h"

namespace lessen {

static constexpr double KLAP = 0.45;               // schoot verder uit dan dit terwijl de giek overkomt = klapgijp
static constexpr double STEIGER_BREED = 1.8;       // m
/// Wat het zwaarst weegt als er meer misging. "gemist" kost geen punt, maar je moest wel een keer overnieuw aanvaren.
static const char* const ZWAARTE[] = {"te_hard", "hard", "klapgijp", "mislukt", "zeil", "tik", "verkeerd", "lij", "marge", "plat", "traag", "in_wind", "tijd", "gemist"};
static int zwaarte(const std::string& f) {
	int i = 0;
	for (const char* z : ZWAARTE) {
		if (f == z) return i;
		i++;
	}
	return -1;
}

void OverstagMelder::stap(double wind_hoek, double dt, Gebeurtenissen& uit) {
	const double hoek = absf(wind_hoek);
	const int kant = wind_hoek >= 0.0 ? 1 : -1;
	if (begonnen) {
		if (kant != kant_was && hoek < 90.0 && hoek_was < 90.0 && !bezig) {
			bezig = true;
			van_kant = kant_was;
			duur = -dt;
		}
		if (bezig) {
			duur += dt;
			if (hoek >= 35.0) {
				bezig = false;
				uit.push_back({kant != van_kant ? "overstag" : "overstag_mislukt"});
			} else if (duur > 25.0) {      // langer in de wind hangen = mislukt
				bezig = false;
				uit.push_back({"overstag_mislukt"});
			}
		}
	}
	begonnen = true;
	kant_was = kant;
	hoek_was = hoek;
}

LesLoop::LesLoop(const Variant& l, const Oefenveld& v, const Variant& teksten) : les(l), veld(v), oorzaken(teksten), zoeker(LesOpdracht(l["opdrachten"][0])) {
	for (const Variant& d : l["opdrachten"]) opdrachten.emplace_back(d);
}

void LesLoop::begin(BoatPhysics& phys, EnvState& env, Variant& inp) {
	const Variant b = les["start"];
	leg_neer(phys, env, inp, {plek(b["op"]), getal(b["koers"]), getal(b.get("vaart", 1.2)), getal(b.get("groot", 1.0)), getal(b.get("fok", 1.0))});
	begin_opdracht();
}

void LesLoop::begin_hier(BoatPhysics& phys, EnvState& env, Variant& inp) {
	melder.reset();
	stoten.clear();
	stand.lees(phys, env, veld, inp);
	hulp.begin(inp);
	giek = stand.t = 0.0;
	begin_opdracht();
}

void LesLoop::leg_neer(BoatPhysics& phys, EnvState& env, Variant& inp, const Begin& waar) {
	const Vector2 w = veld.naar_wereld(waar.p);
	phys.reset_state(w.x, w.y, veld.kompas(waar.rel));
	phys.u = waar.u;
	phys.main_hoist = waar.groot;
	phys.jib_hoist = waar.fok;
	inp["sheet"] = inp["jib_sheet"] = waar.u > 0.3 ? LesStand::goede_schoot(absf(waar.rel)) : 1.0;
	inp["rif"] = 0.0;      // elke les begint met de gewone zeilen
	inp["stormfok"] = false;
	phys.zet_rif(0.0);
	phys.zet_stormfok(false);
	inp["main_hoist"] = waar.groot;
	inp["jib_hoist"] = waar.fok;
	inp["jib_mode"] = "normal";
	inp["player"] = inp["rudder"] = inp["crew_trim_x"] = 0.0;
	inp["board"] = 1.0;
	inp["auto_hike"] = true;
	inp["bailing"] = false;
	melder.reset();
	stoten.clear();
	stand.lees(phys, env, veld, inp);
	hulp.begin(inp);
	giek = stand.t = 0.0;
	terug = waar;
}

void LesLoop::begin_opdracht() {
	LesOpdracht& o = opdracht();
	if (o.soort == "drenkeling" && !o.d.has("bij")) {      // hij valt overboord waar de boot nu is
		const Vector2 waar = stand.p - stand.boeg * 4.0;
		o.d = o.d.duplicate();
		o.d["bij"] = Variant::lijst({waar.x, waar.y});
	}
	Variant h = Variant::boek({});
	for (const Variant& bron : {les.get("hulp"), o.d.get("hulp")})
		if (bron.soort == Variant::BOEK)
			for (const auto& [k, v] : *bron.bk) h[k.c_str()] = v;
	hulp.stel_in(h);
	hulp.laat_koers_los();
	zoeker = LesOorzaak(o);
	gezien.clear();
	dichtst = GD_INF;
	lag_stil = 0.0;
	was_bij = false;
	poging++;
}

std::vector<LesSteiger> LesLoop::steigers() const {
	std::vector<LesSteiger> uit;
	std::vector<Vector2> gehad;
	for (const Variant& rij : {les["opdrachten"], les.get("steigers", Variant::lijst({}))}) {
		for (const Variant& d : rij) {
			if (!d.has("wal")) continue;
			const Vector2 m = plek(d["bij"]);
			if (std::find(gehad.begin(), gehad.end(), m) != gehad.end()) continue;
			gehad.push_back(m);
			const bool lager = tekst(d["wal"]) != "hoger";
			const double kant = lager ? -1.0 : 1.0, half = getal(d.get("lengte", STEIGER)) * 0.5;
			const Vector2 hart = m + Vector2(0.0, kant * STEIGER_BREED * 0.5);
			uit.push_back({veld.naar_wereld(hart - Vector2(half, 0.0)), veld.naar_wereld(hart + Vector2(half, 0.0)), veld.naar_wereld(m), -veld.op * kant, lager});
		}
	}
	return uit;
}

double LesLoop::tot_steiger() const {
	const LesOpdracht& o = opdracht();
	return o.soort == "aanleg" && !o.gemist(stand) ? o.tot_steiger(stand) : GD_INF;
}

bool LesLoop::stil_mag() const {
	if (opdracht().soort == "aanleg") return tot_steiger() < 2.0;      // te vroeg stil: dan mag de computer de boot weer op gang helpen
	return opdracht().is_een_van({"stop", "deins", "drenkeling", "strijk", "hijs", "tempo", "anker"});
}

LesLoop::Nieuws LesLoop::stap(BoatPhysics& phys, EnvState& env, const Variant& inp, double dt) {
	if (af) return NIETS;
	LesOpdracht& o = opdracht();
	hulp.gijp_af = o.soort == "gijp";
	stand.lees(phys, env, veld, inp);
	stand.t += dt;
	Gebeurtenissen g;
	const double wind = env.wind_from + env.wind_dir_offset(phys.pos.x, phys.pos.z, env.sim_time);
	melder.stap(rad_to_deg(wrapf(wind - phys.get_compass_heading(), -GD_PI, GD_PI)), dt, g);
	gijpen(dt, g);
	g.insert(g.end(), stoten.begin(), stoten.end());
	stoten.clear();
	zoeker.neem(o, stand, phys, env, inp, dt);
	o.stap(stand, dt, g);
	zoek_oorzaak(o, env.wind_speed, dt);
	if (!o.mislukt && !o.klaar) return NIETS;
	nieuws_tip = o.tip;
	if (o.mislukt) return OPNIEUW;
	terug = {stand.p, stand.rel, maxf(0.0, stand.u), std::round(stand.groot_op), std::round(stand.fok_op)};
	nu++;
	af = nu >= static_cast<int>(opdrachten.size());
	if (!af) begin_opdracht();
	return af ? EINDE : KLAAR;
}

/// Gaat er iets mis bij een grote manoeuvre, zoek dan meteen waardoor. De zwaarste fout van de opdracht blijft staan.
void LesLoop::zoek_oorzaak(LesOpdracht& o, double wind, double dt) {
	if (!LesOorzaak::past_bij(o.soort)) return;
	for (const auto& f : o.gemeld) waardoor(o, f, wind);
	if (o.mislukt) {
		waardoor(o, "te_hard", wind);
	} else if (o.klaar) {
		if (o.soort == "overstag" && o.punten < 3 && o.fouten.empty()) waardoor(o, "traag", wind);
	} else if (o.soort == "overstag" && o.wending_t > 15.0) {      // wel door de wind, maar de vaart is eruit
		waardoor(o, "traag", wind);
	} else if (gemist(o, dt)) {
		waardoor(o, "gemist", wind);
	}
}

void LesLoop::waardoor(LesOpdracht& o, const std::string& f, double wind) {
	if (zwaarte(f) < 0 || std::find(gezien.begin(), gezien.end(), f) != gezien.end()) return;
	gezien.push_back(f);
	if (!o.oorzaak.leeg() && zwaarte(o.oorzaak.fout) <= zwaarte(f)) return;
	const Oorzaak w = zoeker.zoek(f, o, stand, wind, static_cast<int>(geheel(les["niveau"])), hulp, oorzaken);
	if (!w.leeg()) o.oorzaak = w;
}

/// Kwam je dichtbij maar niet goed uit? Dan moet je nog een keer aanvaren.
bool LesLoop::gemist(const LesOpdracht& o, double dt) {
	if (o.t < 12.0) return false;
	if (o.soort == "aanleg") {
		const double weg = o.tot_steiger(stand);
		lag_stil = weg > 2.0 && weg < 10.0 && stand.v < 0.25 && stand.hoek < 45.0 ? lag_stil + dt : 0.0;
		was_bij = was_bij || (weg < 7.0 && absf(stand.p.x - o.doel().x) < o.getal_uit("lengte", STEIGER) * 0.5 + 3.0);
		return lag_stil > 3.0 || (was_bij && o.gemist(stand));
	}
	if (o.soort == "drenkeling") {
		const double ver = o.doel().distance_to(stand.p);
		if (o.t > 20.0) dichtst = minf(dichtst, ver);
		return dichtst < 8.0 && ver > dichtst + 6.0;
	}
	return false;
}

/// Is de giek overgekomen met de wind van achteren? Netjes of niet hangt af van hoe ver de schoot nog uit stond. Met een
/// strakke schoot staat de giek bijna in het midden, dus telt of de schoot kort daarvoor binnen was.
void LesLoop::gijpen(double dt, Gebeurtenissen& uit) {
	strak = stand.schoot <= KLAP ? 0.0 : strak + dt;
	if (stand.groot_op < 0.5 || stand.t < 2.0) return;
	// met de schoot helemaal binnen blijft de giek in het midden: dan telt aan welke kant de wind nu duidelijk staat
	const bool midden = absf(stand.giek) < 4.0;
	if (midden && (stand.schoot > 0.15 || stand.hoek < 95.0 || stand.hoek > 165.0)) return;
	const double was = giek;
	giek = signf(midden ? stand.rel : stand.giek);
	if (was == 0.0 || was == giek || stand.hoek < 95.0) return;
	uit.push_back({strak > 4.0 ? "klapgijp" : "gijp"});
}

void LesLoop::opnieuw(BoatPhysics& phys, EnvState& env, Variant& inp) {
	LesOpdracht& oud = opdracht();
	if (oud.is_een_van({"aanleg", "drenkeling"}) && oud.t > 12.0 && oud.doel().distance_to(stand.p) < 25.0) waardoor(oud, "gemist", env.wind_speed);
	LesOpdracht vers(oud.d);
	vers.oorzaak = oud.oorzaak;      // ook als het daarna goed gaat, hoor je waardoor het eerst misging
	if (oud.mislukt) vers.fout("te_hard", "De eerste keer ging je te hard naar de steiger.");
	else if (!oud.fouten.empty() || oud.t > 5.0) vers.fout("opnieuw", "Je begon deze opdracht opnieuw.");
	oud = vers;
	leg_neer(phys, env, inp, terug);
	begin_opdracht();
}

double LesLoop::gemiddeld() const {
	double som = 0.0;
	for (const auto& o : opdrachten) som += o.punten;
	return som / static_cast<double>(opdrachten.size());
}

int LesLoop::sterren() const { return af ? std::clamp(static_cast<int>(std::lround(gemiddeld())), 1, 3) : 0; }

/// Examen: alles gedaan en gemiddeld netjes genoeg.
bool LesLoop::geslaagd() const { return af && gemiddeld() >= getal(les.get("eis", 0.0)) - 0.001; }

Oorzaak LesLoop::oorzaak() const {
	const LesOpdracht* minst = nullptr;
	for (const auto& o : opdrachten)
		if (!o.oorzaak.leeg() && (!minst || o.punten < minst->punten)) minst = &o;
	return minst ? minst->oorzaak : Oorzaak();
}

std::vector<std::string> LesLoop::tips(size_t n) const {
	std::vector<std::string> uit;
	for (const auto& o : opdrachten)
		if (!o.tip.empty() && o.punten < 3 && uit.size() < n && std::find(uit.begin(), uit.end(), o.tip) == uit.end()) uit.push_back(o.tip);
	return uit;
}

}  // namespace lessen
