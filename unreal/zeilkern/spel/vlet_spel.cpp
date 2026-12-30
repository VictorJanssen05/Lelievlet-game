// VletSpel naar buiten toe: verder rekenen in vaste stappen, en de getallen voor het scherm.
#include <utility>

#include "botser.h"
#include "eigen.h"
#include "golfburen.h"
#include "frituur.h"
#include "helling.h"
#include "klus.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "meevaren.h"
#include "ole.h"
#include "slepen.h"
#include "sloepen.h"
#include "sluisgast.h"
#include "vrij.h"

namespace vletspel {

static constexpr double TOETER_S = 1.2;      // zo lang klinkt de toeter bij de start van een wedstrijd
static constexpr int MAX_STAPPEN = 4;      // op een trage computer gaat het spel langzamer in plaats van te haperen

ZeilKoers VletSpel::Binnen::zeil_koers() {
	ZeilKoers k;
	// in een parkoers alleen de tip om uit de wind te komen, en niet waar stilliggen de opdracht is
	const wedstrijd::Poort* doel = baan.bezig() && baan.gestart() && !baan.voordoen ? baan.verloop().doel() : nullptr;
	const bool onderweg = doel && doel->soort != wedstrijd::Poort::AANLEG && doel->soort != wedstrijd::Poort::DRENKELING;
	k.er = (!bezig() || onderweg) && !ponton.bezig() && meters.grootzeil_op;
	k.wrikt = !bezig() && !ponton.bezig() && meters.wrikt && klemmen.hier.is_empty() && meters.sluis.empty() && (plat <= 0.0 || !meters.brug.empty());
	k.rel = rad_to_deg(wrapf(vlet.get_compass_heading() - vlet.wind_van, -GD_PI, GD_PI));
	k.schoot = meters.grootschoot;
	k.ruimte = !bezig() && klemmen.hier.is_empty();
	return k;
}

void VletSpel::Binnen::lees_meters() {
	const auto graden = [](double r) { return rad_to_deg(wrapf(r, -GD_PI, GD_PI)); };
	const double koers = vlet.get_compass_heading();
	meters.vaart_kn = std::sqrt(vlet.u * vlet.u + vlet.v * vlet.v) * 1.943844;
	meters.koers = fposmod(rad_to_deg(koers), 360.0);
	meters.helling = rad_to_deg(vlet.phi);
	meters.wind_van = fposmod(rad_to_deg(vlet.wind_van), 360.0);
	meters.wind_uit = fposmod(rad_to_deg(env.wind_base_from), 360.0);
	meters.windkracht = bezig() ? std::round(std::pow(env.wind_speed / 0.836, 2.0 / 3.0)) : windkracht;
	meters.wind_hoek = graden(vlet.wind_van - koers);
	meters.wind_schijn = graden(vlet.schijn_hoek);
	meters.grootschoot = invoer["sheet"];
	meters.fokkenschoot = invoer["jib_sheet"];
	meters.zeiltip = tips.nu();
	meters.vlaag = tips.vlaag();
	meters.toeter = baan.bezig() && baan.na_toeter() >= 0.0 && baan.na_toeter() < TOETER_S;
	meters.zwaard = vlet.board;
	meters.water_kg = vlet.hydro.water_in_boat_kg;
	meters.giek = vlet.boom * clampf(vlet.main_hoist, 0.0, 1.0);      // gestreken ligt hij midscheeps, net als in beeld (vlet_beeld.cpp)
	meters.fok_z = vlet.jib_cloth.pos[vlet.jib_cloth.nu].z;
	meters.rif = static_cast<int>(std::llround(vlet.rif));
	meters.rif_max = static_cast<int>(vlet.rif_max);
	meters.heeft_stormfok = vlet.heeft_stormfok();
	meters.roer = vlet.rudder;
	meters.piekeval = invoer["piekeval"];
	meters.onderlijk = invoer["outhaul"];
	meters.leioog = invoer["jib_lead"];
	meters.plaats = invoer["crew_trim_x"];
	meters.uitzitten = invoer["crew_hike_z"];
	meters.wrikt = ja(invoer["wrikstand"]);
	meters.roeit = ja(invoer["roeistand"]);
	meters.kan_roeien = !schouw && !bezig();
	meters.in_les = bezig();
	meters.in_race = samen->race() || (baan.bezig() && baan.tegen());
	meters.oefent = ponton.bezig();
	meters.ponton = kan_oefenen() ? lessen::Pontons::LIJST[ponton.bezig() ? ponton.ponton : ponton.bij].naam : "";
	meters.grootzeil_op = getal(invoer["main_hoist"]) > 0.5;
	meters.fok_op = getal(invoer["jib_hoist"]) > 0.5;
	meters.fok_bak = vlet.fok_over;
	meters.stormfok = vlet.stormfok;
	meters.heeft_stootwillen = !schouw;
	meters.stootwillen = !schouw && stoot == 1;
	meters.hoost = ja(invoer["bailing"]);
	meters.vanzelf_uitzitten = ja(invoer["auto_hike"]);
	meters.aan_de_grond = vlet.on_land;
	meters.vol = vlet.flooded;
	meters.toon = uitleg.toon;
	meters.scouts = bezig() ? 3 : scouts;
	meters.scouts_min = minst();
	meters.vast = vast;
	meters.kan_vast = kan_vast();
	double x = 0.0, z = 0.0;
	meters.te_voet = te_voet;
	meters.zwemt = te_voet && loper.zwemt;
	meters.kan_in = kan_in();
	meters.kan_uit = !te_voet && !bezig() && uitstap(x, z);
	meters_motorboot();
	if (loods->bij_boot()) {
		meters.kan_motorboot = loods->naam(loods->tweede.nr);
		meters.kan_in = false;
	}
	if (ligplaatsen->kan() && meters.kan_in && !ligplaatsen->liever_motor(kan_motorboot(), tot_boot(), Vector2(vlet.pos.x, vlet.pos.z))) meters.kan_motorboot.clear();
	if (const int nr = ligplaatsen->bij_boot(); nr >= 0) {
		meters.kan_motorboot = ligplaatsen->naam(nr);
		meters.kan_in = false;
	}
	mee->meters();
}

void VletSpel::zet_start(double x, double z, double koers) {
	b->start["plek"] = Variant::lijst({x, 0.0, z});
	b->start["koers"] = koers;
	b->start["steiger"] = false;
	b->gewone_wind();
	b->begin();
	b->meng_beeld(1.0, 0.0);
	b->lees_meters();
}

void VletSpel::zet_windkracht(double bft) {
	if (samen()) return b->samen->kies_wind(bft, rad_to_deg(b->env.wind_base_from));
	b->windkracht = clampf(bft, 0.0, net::HARDSTE_WIND);
	b->zet_wind();
	b->lees_meters();
}

void VletSpel::verder(double dt, const Invoer& speler) {
	dt = clampf(dt, 0.0, 0.25);
	b->meters.stap = 0.0;
	Binnen::Samen& samen = *b->samen;
	Invoer in = speler;
	b->botser->duw = 0.0;
	samen.voor(dt);
	samen.roep(dt, in);
	b->klus->neem_invoer(in);
	if (samen.doet_mee() && (in.windkracht != 0 || in.wind_draai != 0)) {      // de wind is van iedereen
		if (!samen.race()) samen.kies_wind(b->windkracht + in.windkracht, rad_to_deg(b->env.wind_base_from) + 45.0 * in.wind_draai);
		in.windkracht = in.wind_draai = 0;
	}
	if (!lessen_open()) b->neem_boot(b->gekozen);      // na een les weer in je eigen schouw
	b->ligplaatsen->verder(dt);
	if (scherm_open() && b->bezig() && !samen.aan()) dt = 0.0;      // tijdens het lezen staat alles stil
	if (in.oefenen) open_oefenen();
	const bool oefent = b->ponton.bezig() && dt > 0.0 && b->aan_stuur < 0 && !b->te_voet;
	const bool les = b->les.bezig() && dt > 0.0, baan = b->baan.bezig() && dt > 0.0;
	if (b->bezig()) {
		b->te_voet = false;
		b->aan_stuur = -1;
		Invoer mee = in;      // wind en lijnen horen bij de les of het parkoers
		mee.vastmaken = mee.opnieuw = mee.in_uit = false;
		mee.windkracht = 0;
		if (in.opnieuw && les) b->les.opnieuw();
		if (in.opnieuw && baan) {
			if (samen.aan()) samen.race_opnieuw();
			else if (b->baan.tegen()) b->baan.zeg("let_op", "In een wedstrijd kun je niet opnieuw beginnen. Vaar verder.");
			else b->baan.opnieuw();
		}
		if (les) b->les.voor();
		if (dt > 0.0) b->bestuur(dt, mee);
		if (les) b->les.na(b->helmstok(in), dt);
	} else if (dt > 0.0) {
		if (in.opnieuw && oefent) {
			b->ponton.opnieuw();
			in.opnieuw = false;
		}
		if (oefent) b->ponton.voor();
		if (in.opnieuw && b->aan_stuur >= 0) b->leg_motorboot(b->motorboten[b->aan_stuur]);
		else if (in.opnieuw) samen.aan() ? samen.ligplek() : b->begin();
		in.vastmaken = b->slepen->knop(dt, in.vastmaken, in.vast_houd);
		if (b->aan_stuur >= 0) b->vaar_motorboot(in);
		else if (b->te_voet) b->loop(dt, in);
		else b->bestuur(dt, in);
		if (oefent && b->ponton.bezig()) b->ponton.na(b->helmstok(in), dt, b->vast != 0);
		b->gids(dt, in.sluis);
		if (in.in_uit) b->in_uit();
		if (in.roep_motorboot) b->roep_motorboot();
		if (in.slepen) b->slepen->bedien();
		if (in.sleep != 0) b->slepen->wiel(in.sleep);
		if (!b->slepen->zegt.empty()) b->meters.bericht = std::exchange(b->slepen->zegt, "");
		b->kies_wind(in);
	}
	if (in.opnieuw && dt > 0.0 && !(baan && b->baan.tegen())) b->meters.bericht = "Opnieuw";
	if (in.toon != 0) b->wissel_uitleg(in.toon);
	b->draai_pontons();
	b->vrij->verder(dt);
	b->gast->verder();
	b->sloepen->verder(dt);
	b->rest += dt;
	b->stappen = 0;
	b->meters.klap_ms = 0.0;
	for (Binnen::Motorplek& m : b->motorboten) m.boot->klap_ms = 0.0;
	while (b->rest >= STAP - 1e-6 && b->stappen < MAX_STAPPEN) {
		b->rest = maxf(0.0, b->rest - STAP);
		b->stappen++;
		b->zoek_vormen();
		b->trek_lijnen();
		b->slepen->trek(), b->langszij->trek(), b->botser->neem_duw();
		const int64_t botsingen = b->vlet.impact_count;
		if (baan) b->baan.voor(STAP);
		b->golfburen->til();
		b->botser->onthoud();
		if (!b->helling->stap(STAP)) {      // op de kar of in de loods rekent de boot niet mee
			const Variant uit = b->vlet.step(b->invoer, b->env, &b->plas, STAP);
			b->meters.schijn_ms = getal(uit["apparent"]);
			b->meters.vaart_ms = getal(uit["speed"]);
			b->eigen->na_stap(true);
		} else b->eigen->na_stap(false);
		b->vrij->stap();
		b->gast->stap();
		b->sloepen->stap();
		b->slepen->stap();
		if (!b->bezig()) {      // in een les of parkoers zijn dit de steigers daarvan
			b->stap_motorboten();
			b->vlet.obstacles = Variant::lijst({});
			b->plas.deuren(b->vlet.pos.x, b->vlet.pos.z, b->env.sim_time, b->vlet.obstacles);
		}
		b->botser->reken();
		if (b->vlet.impact_count > botsingen) b->meters.klap_ms = maxf(b->meters.klap_ms, b->vlet.impact_speed);
		if (b->film) b->film->stap(STAP, Vector2(b->vlet.pos.x, b->vlet.pos.z), Vector2(b->vlet.get_world_velocity().x, b->vlet.get_world_velocity().z), b->env, b->plas);
		b->env.sim_time += samen.aan() ? samen.tik(b->rest) : STAP;
		std::swap(b->vorig, b->nieuw);
		b->maak(b->nieuw);
		if (samen.race()) samen.race_stap(b->vlet.impact_count > botsingen);
		if (baan) b->baan.stap(STAP, b->vlet.impact_count > botsingen);
		if (oefent && b->ponton.bezig()) b->ponton.stap(STAP, b->vlet.impact_count > botsingen ? b->vlet.impact_speed : 0.0);
		if (les && !b->les.stap(STAP, b->vlet.impact_count > botsingen ? b->vlet.impact_speed : 0.0)) break;
	}
	if (les) b->les.verder(dt);
	b->ponton.verder(dt, b->aan_stuur < 0 && !b->te_voet);
	if (!b->ponton.bericht.empty()) b->meters.bericht.swap(b->ponton.bericht);
	b->ponton.bericht.clear();
	if (baan) b->baan.verder(dt);
	if (b->stappen == MAX_STAPPEN) b->rest = 0.0;
	b->meng_beeld(clampf(b->rest / STAP, 0.0, 1.0), dt);
	b->draag(clampf(b->rest / STAP, 0.0, 1.0), dt);
	b->ole->stap(dt);
	b->meng_motorboten(clampf(b->rest / STAP, 0.0, 1.0), dt);
	b->sloepen->teken(clampf(b->rest / STAP, 0.0, 1.0), dt);
	b->mee->volg();
	b->teken_overboord(dt);
	const bool zeilt = !b->te_voet && b->aan_stuur < 0 && b->vast == 0 && b->meters.sleper.empty() && !b->vlet.flooded && !b->helling->droog();
	const zeil::RibPhysics* const rib = b->aan_stuur >= 0 && b->motorboten[b->aan_stuur].sleutel == "rib" ? b->motorboten[b->aan_stuur].boot->romp() : nullptr;
	if (rib) b->rib_gevoel.stap(*rib, b->motorboten[b->aan_stuur].boot->gas(), dt);
	else b->rib_gevoel.stop();
	b->rib_gevoel.vul(b->meters);
	if (b->aan_stuur >= 0) {
		const Binnen::Motorplek& m = b->motorboten[b->aan_stuur];
		b->motor_tips.stap(m.boot->gas(), m.boot->vaart(), m.boot->planeert(), !m.boot->vast && b->sleper < 0, m.sleutel == "avontuur", dt);
		b->motor_tips.begin(m.boot->gas(), m.sleutel != "avontuur" || !m.boot->vast, dt);
	} else b->motor_tips.stop();
	b->vrij->vul(b->meters);
	b->kaart_verder(in.kaart);
	b->tips.stap(b->vlet, zeilt, b->env.gust_at(b->vlet.pos.x, b->vlet.pos.z, b->env.sim_time), dt, !b->bezig(), b->zeil_koers());
	b->lees_meters();
	b->helling->kijk_rond(dt);
	b->helling->maak_beeld(clampf(b->rest / STAP, 0.0, 1.0), dt);
	b->eigen->verder(dt);
	b->klus->verder(dt);
	b->loods->verder(dt);
	b->frituur->verder(dt);
	int versie = 0;
	b->teken_drenkeling(dt, voorwerpen(versie));
	b->zoek_wegen(in.lopen.kijk);
	b->maak_uitleg(dt);
	samen.na(dt);
	for (const auto* wie : {&klussers(), &andere_lopers()})
		for (const AndereLoper& l : *wie) if (l.zegt) b->wolken.zeg(l.lijf, {l.plek.x, l.plek.y + Wolken::HOOFD, l.plek.z}, l.naam, l.hoorbaar);
	b->sloepen->praten(dt), b->sloepen->meld();
	b->wolken.verder(dt, b->mijn_plek());
}

const std::vector<Wolk>& VletSpel::wolken() const { return b->wolken.nu(); }

Houding VletSpel::boot() const { return b->beeld.boot; }
Houding VletSpel::deel(Deel d) const { return b->beeld.deel[d]; }
const std::vector<Houding>& VletSpel::lijnen() const { return b->beeld.lijnen; }
const Touw& VletSpel::schoot(int i) const { return b->beeld.schoot[i]; }
const std::vector<Houding>& VletSpel::leuvers() const { return b->beeld.leuvers; }
const RifRol& VletSpel::rif_rol() const { return b->rol; }
const Houding& VletSpel::fok_stand() const { return b->beeld.fokpak; }
const Zeil& VletSpel::zeil(int nr) const { return b->beeld.zeil[nr]; }
const ZeilVorm& VletSpel::zeilvorm(int nr) const { return b->vorm[nr]; }
const ZeilVorm& VletSpel::zeilvorm(int nr, bool schouw) const { return b->tuigen[schouw ? 1 : 0].vorm[nr]; }
const std::vector<Opvarende>& VletSpel::opvarenden() const { return b->mensen.wie; }
bool VletSpel::aan_stuurboord() const { return b->beeld.kant == 1; }
const Meters& VletSpel::meters() const { return b->meters; }
const Uitleg& VletSpel::uitleg() const { return b->uitleg; }
double VletSpel::waterhoogte(double x, double z) const { return b->plas.water_y(b->env, x, z, b->beeld.tijd); }
double VletSpel::tijd() const { return b->beeld.tijd; }
int VletSpel::laatste_stappen() const { return b->stappen; }

}  // namespace vletspel
