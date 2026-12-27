// VletSpel naar buiten toe: laden, verder rekenen in vaste stappen, en de getallen voor het scherm.
#include "eigen.h"
#include "gebied.h"
#include "helling.h"
#include "klus.h"
#include "loods.h"
#include "samen.h"
#include "vlet_binnen.h"

namespace vletspel {

static constexpr int MAX_STAPPEN = 4;      // op een trage computer gaat het spel langzamer in plaats van te haperen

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
	meters.zwaard = vlet.board;
	meters.water_kg = vlet.hydro.water_in_boat_kg;
	meters.giek = vlet.boom;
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
	meters.in_les = bezig();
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
}

VletSpel::Binnen::Binnen() : samen(new Samen(*this)), eigen(new Eigen(*this)), helling(new Helling(*this)), klus(new Klus(*this)), loods(new Loods(*this)) {}
VletSpel::Binnen::~Binnen() { samen.reset(); }

VletSpel::VletSpel(bool zoals_godot) : b(new Binnen) { b->zoals_godot = zoals_godot; }
VletSpel::~VletSpel() = default;

std::string VletSpel::laad(const std::function<std::string(const char*)>& lees_pad, int gebied) {
	const Gebied& hier = GEBIEDEN[gebied];
	const std::function<std::string(const char*)> lees = [&](const char* naam) { return lees_pad(gebied_pad(hier, naam).c_str()); };
	b->vloot = hier.vloot;
	b->samen->gebied = gebied;
	b->boot_nr = b->gekozen = hier.vloot->eerste;
	bool goed = false;
	const auto json = [&](const char* naam) {
		const Variant v = Variant::lees_json(lees(naam), &goed);
		goed = goed && v.soort == Variant::BOEK;
		return v;
	};
	static const char* const BESTAND[2][4] = {{"lelievlet.json", "vlet_physics.json", "vlet.json", "stuurman.bin"}, {"lelieschouw.json", "schouw_physics.json", "schouw.json", "schouw_stuurman.bin"}};
	for (int i = 0; i < 2; i++) {
		Tuig& t = b->tuigen[i];
		if (!t.model.lees(lees(BESTAND[i][0]))) return BESTAND[i][0];
		t.maten = json(BESTAND[i][1]);
		if (!goed) return BESTAND[i][1];
		const Variant delen = json(BESTAND[i][2]);
		if (!goed) return BESTAND[i][2];
		t.lees(delen);
		if (!b->zoals_godot) t.verfijn(DOEK_NU, DOEK_NV);
		if (!t.man.lees(lees(BESTAND[i][3]))) return BESTAND[i][3];
	}
	Tuig& sch = b->tuigen[1];
	sch.half_lang = 2.98;
	sch.half_breed = 1.10;
	sch.boeg = Vector3(2.80, 0.66, 0.0);
	sch.hek_oog = Vector3(-2.90, 0.62, 0.0);
	static_cast<Tuig&>(*b) = b->tuigen[0];
	const Variant scene = json("scene.json");
	if (!goed || !scene.has("start")) return "scene.json";
	if (!b->plas.lees(lees("plas.json"))) return "plas.json";
	if (!b->plas.lees_route(json("route.json"), lees("route.bin"))) return "route.json";
	const Variant kop = json("kielzog.json");
	if (!goed) return "kielzog.json";
	const std::string golf = lees("kielzog.bin");
	const auto lees_hek = [&](Hekgolf& h, const char* boot) {
		const Variant& hv = kop["boten"][boot];
		return h.lees(golf, static_cast<int>(geheel(kop["nx"])), static_cast<int>(geheel(kop["ny"])), getal(kop["x0"]), getal(kop["dx"]), getal(kop["stap"]),
				static_cast<int>(geheel(hv["laag"])), static_cast<int>(geheel(hv["lagen"])), getal(hv["v0"]));
	};
	if (!lees_hek(b->hek, "vlet")) return "kielzog.bin";
	b->start = scene["start"];
	if (scene.has("obstakels")) {
		for (const Variant& v : scene["obstakels"]) b->vormen.push_back({Vector2(getal(v[0]), getal(v[1])), Vector2(getal(v[2]), getal(v[3])), getal(v[4]), v.size() > 5 && getal(v[5]) > 0.5});
	}
	for (const Variant& v : scene["haven_vletten"]) b->deining.erbij(getal(v[1]), getal(v[3]), deg_to_rad(getal(v[4])));
	if (scene.has("haven_schepen")) for (const Variant& v : scene["haven_schepen"]) b->schepen.push_back({v[0].tekst(), houding({draai_y(deg_to_rad(getal(v[4]))), Vector3(getal(v[1]), getal(v[2]), getal(v[3]))})});
	b->vlaggen.begin(gebied);
	b->liggers.resize(b->deining.liggers().size());
	const Variant motor = json("motorboot_beeld.json"), motormaten = json("motorboten.json");
	if (!b->lees_motorboten(motor, motormaten)) return "motorboot_beeld.json";
	for (Binnen::Motorplek& m : b->motorboten) if (!lees_hek(m.hek, m.sleutel.c_str())) return "kielzog.bin";
	if (!b->kaart.lees(lees("loopkaart.bin"))) return "loopkaart.bin";
	if (!b->groei.lees(lees("groeikaart.bin"), b->kaart)) return "groeikaart.bin";
	if (!b->groei.lees_gras(lees("graskaart.bin"))) return "graskaart.bin";
	if (gebied == 0 && !b->groei.lees_strook(lees("grasstrook.bin"))) return "grasstrook.bin";
	if (hier.pontons && !b->laad_pontons(lees("ponton.json"))) return "ponton.json";
	const std::string te_voet = b->lijf.lees(lees("te_voet.json"), lees("te_voet.bin"));
	if (!te_voet.empty()) return te_voet;
	b->env.wind_from = b->env.wind_base_from = deg_to_rad(getal(b->start["wind"]));
	b->zet_wind();
	b->vlet.load_config(b->maten);
	b->vlet.init_geometry(b->model);
	b->helling->begin(motor);
	b->eigen->begin(lees("vlet_huid.json"));
	b->klus->begin(lees("vlet_huid.json"));
	b->loods->begin();
	b->minikaart.begin(b->plas, gebied == 0 ? "minikaart_plas" : "minikaart_harderhaven", gebied == 0 ? 760.0 : 1180.0);
	b->begin();
	b->loods->zet_boot();
	b->meng_beeld(1.0, 0.0);
	b->meng_motorboten(1.0);
	b->lees_meters();
	b->koppel_les();
	const auto filter = std::make_shared<net::NaamFilter>();
	const std::string lijst = filter->laad(lees);
	if (!lijst.empty()) return lijst;
	b->samen->filter = filter;
	const std::string mis = b->les.lijn.laad(lees);
	return mis.empty() ? b->baan.laad(lees) : mis;
}

void VletSpel::zet_start(double x, double z, double koers) {
	b->start["plek"] = Variant::lijst({x, 0.0, z});
	b->start["koers"] = koers;
	b->gewone_wind();
	b->begin();
	b->meng_beeld(1.0, 0.0);
	b->lees_meters();
}

void VletSpel::zet_windkracht(double bft) {
	if (samen()) return b->samen->kies_wind(bft, rad_to_deg(b->env.wind_base_from));
	b->windkracht = clampf(bft, 0.0, 8.0);
	b->zet_wind();
	b->lees_meters();
}

void VletSpel::verder(double dt, const Invoer& speler) {
	dt = clampf(dt, 0.0, 0.25);
	b->meters.stap = 0.0;
	Binnen::Samen& samen = *b->samen;
	Invoer in = speler;
	samen.voor(dt);
	b->klus->neem_invoer(in);
	if (samen.aan() && in.windkracht != 0) {      // de wind is van iedereen
		if (!samen.race()) samen.kies_wind(b->windkracht + in.windkracht, rad_to_deg(b->env.wind_base_from));
		in.windkracht = 0;
	}
	if (!lessen_open()) b->neem_boot(b->gekozen);      // na een les weer in je eigen schouw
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
		if (in.opnieuw && baan) samen.aan() ? samen.race_opnieuw() : b->baan.opnieuw();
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
		if (b->aan_stuur >= 0) b->vaar_motorboot(in);
		else if (b->te_voet) b->loop(dt, in);
		else b->bestuur(dt, in);
		if (oefent && b->ponton.bezig()) b->ponton.na(b->helmstok(in), dt, b->vast != 0);
		b->gids(dt, in.sluis);
		if (in.in_uit) b->in_uit();
		if (in.roep_motorboot) b->roep_motorboot();
		b->kies_wind(in);
	}
	if (in.opnieuw && dt > 0.0) b->meters.bericht = "Opnieuw";
	if (in.toon != 0) b->wissel_uitleg(in.toon);
	b->draai_pontons();
	b->rest += dt;
	b->stappen = 0;
	b->meters.klap_ms = 0.0;
	for (Binnen::Motorplek& m : b->motorboten) m.boot->klap_ms = 0.0;
	while (b->rest >= STAP - 1e-6 && b->stappen < MAX_STAPPEN) {
		b->rest = maxf(0.0, b->rest - STAP);
		b->stappen++;
		b->zoek_vormen();
		b->trek_lijnen();
		b->trek_sleep();
		const int64_t botsingen = b->vlet.impact_count;
		if (baan) b->baan.voor(STAP);
		if (!b->helling->stap(STAP)) {      // op de kar of in de loods rekent de boot niet mee
			const Variant uit = b->vlet.step(b->invoer, b->env, &b->plas, STAP);
			b->meters.schijn_ms = getal(uit["apparent"]);
			b->meters.vaart_ms = getal(uit["speed"]);
			b->eigen->na_stap(true);
		} else b->eigen->na_stap(false);
		if (b->vlet.impact_count > botsingen) b->meters.klap_ms = maxf(b->meters.klap_ms, b->vlet.impact_speed);
		if (!b->bezig()) b->stap_motorboten();
		else if (samen.aan()) {
			Variant om = Variant::lijst({});
			samen.hinder(Vector2(b->vlet.pos.x, b->vlet.pos.z), om);
			b->vlet.obstacles = om;
		}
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
	b->meng_motorboten(clampf(b->rest / STAP, 0.0, 1.0));
	const bool zeilt = !b->te_voet && b->aan_stuur < 0 && b->vast == 0 && b->meters.sleper.empty() && !b->vlet.flooded && !b->helling->droog();
	const zeil::RibPhysics* const rib = b->aan_stuur >= 0 && b->motorboten[b->aan_stuur].sleutel == "rib" ? b->motorboten[b->aan_stuur].boot->romp() : nullptr;
	if (rib) b->rib_gevoel.stap(*rib, b->motorboten[b->aan_stuur].boot->gas(), dt);
	else b->rib_gevoel.stop();
	b->rib_gevoel.vul(b->meters);
	b->kaart_verder(in.kaart);
	b->tips.stap(b->vlet, zeilt, b->env.gust_at(b->vlet.pos.x, b->vlet.pos.z, b->env.sim_time), dt);
	b->lees_meters();
	b->helling->maak_beeld(clampf(b->rest / STAP, 0.0, 1.0), dt);
	b->eigen->verder(dt);
	b->klus->verder(dt);
	b->loods->verder(dt);
	b->maak_uitleg(dt);
	samen.na();
}

Houding VletSpel::boot() const { return b->beeld.boot; }
Houding VletSpel::deel(Deel d) const { return b->beeld.deel[d]; }
const std::vector<Houding>& VletSpel::lijnen() const { return b->beeld.lijnen; }
const std::vector<Houding>& VletSpel::leuvers() const { return b->beeld.leuvers; }
const Zeil& VletSpel::zeil(int nr) const { return b->beeld.zeil[nr]; }
const ZeilVorm& VletSpel::zeilvorm(int nr) const { return b->vorm[nr]; }
const ZeilVorm& VletSpel::zeilvorm(int nr, bool schouw) const { return b->tuigen[schouw ? 1 : 0].vorm[nr]; }
const Stuurman& VletSpel::stuurman() const { return b->man; }
bool VletSpel::stuurman_nieuw() const { return b->man_nieuw; }
const Meters& VletSpel::meters() const { return b->meters; }
const Uitleg& VletSpel::uitleg() const { return b->uitleg; }
double VletSpel::waterhoogte(double x, double z) const { return b->plas.water_y(b->env, x, z, b->beeld.tijd); }
double VletSpel::tijd() const { return b->beeld.tijd; }
int VletSpel::laatste_stappen() const { return b->stappen; }

}  // namespace vletspel
