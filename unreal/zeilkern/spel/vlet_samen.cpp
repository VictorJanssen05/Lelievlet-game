// Samen zeilen: meedoen en weggaan, de klok en de wind van de server overnemen, een plek om te beginnen, en je eigen stand sturen.
#include "eigen.h"
#include "helling.h"
#include "loods.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"

#include "../boten/vuile_wind.h"
#include "gebied.h"

namespace vletspel {

namespace {
constexpr double WACHT_ANDEREN = 0.6;      // s: zo lang wachten we of we weten waar de anderen liggen
constexpr double VAN_WAL = 8.0, UIT_ELKAAR = 9.0;      // m
constexpr double SPRING = 0.5, MEER = 0.1;              // s verschil: dan springt de klok; anders loopt hij zoveel deel sneller of langzamer

net::Gastheer& gastheer() {      // blijft draaien als het spel een andere kaart laadt
	static net::Gastheer g;
	return g;
}
}

VletSpel::Binnen::Samen::~Samen() {
	klant.stop();
	if (!reis) gastheer().stop();
}

bool VletSpel::Binnen::Samen::hier_open() const { return gastheer().draait(); }

void VletSpel::Binnen::Samen::mee(const Doel& d) {
	weg("");
	verbind(d);
}

/// Zonder eerst weg te gaan: het spel dat we net zelf openzetten moet open blijven.
void VletSpel::Binnen::Samen::verbind(const Doel& d) {
	waarom.clear();
	doel = d;
	if (d.gebied >= 0 && d.gebied != gebied) {
		reis = d;
		return;
	}
	net::Hallo h;
	h.spelversie = net::SPELVERSIE;
	h.naam = net::nette_naam(keuze.naam);
	h.sleutel = d.sleutel;
	h.zelfde = zelfde;
	h.boot = b.loods->club_boot();
	had_vlet = b.eigen->p.vlet.er;
	met_eigen = had_vlet && gebied == 0 && h.boot == b.eigen->p.vlet.plek;
	begonnen = nu();
	stand = klant.verbind(d.ip, d.poort, h, begonnen) ? VERBINDEN : UIT;
	waarom = klant.waarom;
}

std::string VletSpel::Binnen::Samen::zet_open(net::Instellingen i) {
	weg("");
	i.sleutel = net::maak_sleutel();
	i.spelversie = net::SPELVERSIE;
	i.stop_zonder_beheerder = true;
	i.boten = GEBIEDEN[i.gebied].vloot->aantal;
	int poort = 0;
	if (!gastheer().start(i, poort, filter)) return "Het spel kan niet open. Er staan er al te veel open op deze computer.";
	verbind({"127.0.0.1", i.sleutel, poort, i.gebied});
	return "";
}

/// Terug naar alleen varen. Uit een wedstrijd ga je naar je startplek, anders vaar je gewoon verder waar je bent.
void VletSpel::Binnen::Samen::weg(const std::string& zin) {
	const bool was_aan = doet_mee(), was_race = race();
	stand = UIT;
	klant.stop();
	if (!reis) gastheer().stop();
	waarom = zin;
	if (!was_aan) return;
	anderen.clear();
	lopers.clear();
	b.slepen->alleen_eigen();
	volg_motorboten();
	mijn_motor = -1;
	b.helling->alleen();
	b.vlet.vuile_wind_cb = nullptr;
	b.vlet.obstacles = Variant::lijst({});
	b.gekozen = boot_was;
	eigen_terug();
	b.windkracht = kracht_was;
	b.env.wind_base_from = b.env.wind_from = wind_was;
	b.env.gust_enabled = true;
	b.zet_wind();
	if (was_race && b.baan.bezig()) b.baan.stop();
	if (!zin.empty()) melding = zin;
}

void VletSpel::Binnen::Samen::neem_wind() {
	wind_gezien = klant.wind_versie;
	const net::Wind& w = klant.welkom.wind;
	b.windkracht = clampf(w.bft, 0.0, net::HARDSTE_WIND);
	b.env.wind_base_from = b.env.wind_from = deg_to_rad(w.van);
	b.zet_wind();
}

bool VletSpel::Binnen::Samen::plek_vrij(const Vector2& p) const {
	if (b.plas.land_sdf(p.x, p.y) > -VAN_WAL || b.vormen_rond(p, 4.0).size() > 0) return false;
	for (const Ander& a : anderen) if (a.er && std::hypot(a.nu.boot.x - p.x, a.nu.boot.z - p.y) < UIT_ELKAAR - 2.0) return false;
	for (const Motorplek& m : b.motorboten) if (m.tot(p.x, p.y) < UIT_ELKAAR - 4.0) return false;
	return true;
}

/// Een vrije plek bij s, in rijen van vijf naast elkaar. over: zoveel vrije plekken laat je voor anderen.
Vector2 VletSpel::Binnen::Samen::naast(const Vector2& s, double koers, int over) const {
	const Vector2 langs(std::sin(koers), -std::cos(koers)), opzij(std::cos(koers), std::sin(koers));
	Vector2 p = s;
	for (int n = 0; n < 60; n++) {
		const int rij = n / 5, k = n % 5;
		const Vector2 q = s - langs * (rij * 1.5 * UIT_ELKAAR) + opzij * ((k % 2 ? 1.0 : -1.0) * ((k + 1) / 2) * UIT_ELKAAR);
		if (!plek_vrij(q)) continue;
		p = q;
		if (over-- <= 0) break;
	}
	return p;
}

/// Naast elkaar bij de startplek, ieder zijn eigen plaats.
void VletSpel::Binnen::Samen::ligplek() {
	const Variant toen = b.start["plek"], toen_koers = b.start["koers"];
	const bool toen_steiger = b.start.has("steiger") && ja(b.start["steiger"]), steiger = b.ligplaatsen->kan() && b.ligplaatsen->plek_voor_mij();
	b.start["steiger"] = steiger;
	if (steiger) {      // ieder op de steiger, naast de boot die hij kreeg
		b.begin();
		b.start["plek"] = toen;
		b.start["koers"] = toen_koers;
		b.start["steiger"] = toen_steiger;
		return;
	}
	// iedereen begint op dezelfde plek van de kaart, waar je zelf ook vandaan komt
	const Startplek& hier = *std::find_if(std::begin(STARTPLEKKEN), std::end(STARTPLEKKEN), [&](const Startplek& p) { return p.gebied == gebied; });
	const Vector3 s(hier.x, 0.0, hier.z);
	const double koers = deg_to_rad(hier.koers);
	const Vector2 p = naast(Vector2(s.x, s.z), koers, klant.ik() ? klant.ik()->plek : 0);
	b.start["plek"] = Variant::lijst({p.x, 0.0, p.y});
	b.start["koers"] = hier.koers;
	b.begin();
	b.start["plek"] = toen;
	b.start["koers"] = toen_koers;
	b.start["steiger"] = toen_steiger;
	b.op_nieuwe_plek();
}

void VletSpel::Binnen::Samen::welkom() {
	if (klant.welkom.gebied != gebied) {      // een spel op een adres dat je zelf intypte: nu pas weten we welke kaart
		if (klant.welkom.gebied >= static_cast<int>(std::size(GEBIEDEN))) return weg("Dit spel is op een kaart die jij niet hebt.");
		Doel d = doel;
		d.gebied = klant.welkom.gebied;
		reis = d;
		return weg("");
	}
	if (b.les.bezig()) b.les.stop();
	if (b.baan.bezig()) b.baan.stop();
	b.scherm.wat = LesScherm::VAART;
	b.baan_scherm.wat = BaanScherm::VAART;
	wind_was = b.env.wind_base_from;
	kracht_was = b.windkracht;
	b.loods->terug();      // de reservevlet doet niet mee
	nieuwe_sluizen();
	boot_was = b.gekozen;
	stand = AAN;
	wind_gezien = motor_gezien = sluis_gezien = spelers_gezien = race_gezien = 0;
	race_ronde = race_soort = -1;
	mijn_motor = motor_vraag = -1, gevraagd.clear(), stil_gemeld.clear();
	b.slepen->alleen_eigen();
	mijn_kar = false;
	kar_vraag = 0;
	kar_gezien = -1;
	b.helling->los();
	geplaatst = false;
	neem_wind();
	neem_boot();
	b.meet_tuigen();
	for (Motorplek& m : b.motorboten) b.leg_motorboot(m);
	b.vlet.vuile_wind_cb = [this](double wx, double wz) {      // de kern van de boten rekent met noord en oost
		std::vector<boten::Buur> buren;
		for (const Ander& a : anderen) if (a.er && a.nu.boot.groot_op) buren.push_back({a.nu.boot.x, a.nu.boot.z, a.nu.boot.yaw});
		const Vector2 w = boten::vuile_wind(-wz, wx, -b.vlet.pos.z, b.vlet.pos.x, b.vlet.get_compass_heading(), buren);
		return Vector2(w.y, -w.x);
	};
	scherm.dicht();
	melding = "Je doet mee met " + klant.welkom.spelnaam;
}

void VletSpel::Binnen::Samen::voor(double dt) {
	beeld_nu = nu();
	scherm.werk();
	if (stand == UIT) return;
	klant.verder(beeld_nu);
	if (stand == TERUG) return probeer_terug();
	if (klant.stand == net::Klant::UIT) return viel_weg() ? begin_terug() : weg(klant.waarom);
	if (stand == VERBINDEN && klant.stand == net::Klant::BINNEN && klant.klok_klaar()) {
		// even wachten tot we weten waar de anderen liggen, dan beginnen we niet boven op iemand
		kijk(0.0);
		bool allen = klant.ik() != nullptr;
		for (const Ander& a : anderen) allen = allen && a.er;
		if (allen || beeld_nu - begonnen > WACHT_ANDEREN + 1.0) welkom();
	}
	if (!aan()) return;
	if (klant.wind_versie != wind_gezien) {
		neem_wind();
		melding = "De wind is nu windkracht " + std::to_string(static_cast<int>(std::lround(b.windkracht)));
	}
	if (klant.spelers_versie != spelers_gezien) {
		spelers_gezien = klant.spelers_versie;
		neem_boot();
	}
	if (!klant.meldingen.empty()) {
		melding = klant.meldingen.front();
		klant.meldingen.pop_front();
	}
	kijk(dt);
	passen();
	neem_sluizen();
	std::erase_if(gevraagd, [&](int slot) { const net::Vaartuig* v = vaartuig(slot); return !v || v->rekent != 0 || (klant.vaartuigen_versie > lijn_vraag && lijn_open.empty()); });
	volg_motorboten();
	volg_lijnen();
	volg_kar();
	if (race()) race_beeld();
	else if (!geplaatst) ligplek();
	geplaatst = true;
}

double VletSpel::Binnen::Samen::tik(double achter) {
	const double fout = klant.klok(beeld_nu) - achter - (b.env.sim_time + STAP);
	if (absf(fout) > SPRING) return STAP + fout;
	return STAP * (1.0 + clampf(fout * 2.0, -MEER, MEER));
}

void VletSpel::Binnen::Samen::na(double dt) {
	if (!melding.empty()) b.meters.bericht = melding;      // nu pas: het besturen maakt de regel elk beeld eerst leeg
	melding.clear();
	b.meters.samen = aan();
	b.meters.roept = roep_keus.nu();
	if (!aan()) return;
	// uitgestapt: de motorboot is weer voor iedereen, behalve als hij nog drijft met jou op het dek
	if (mijn_motor >= 0 && b.aan_stuur != mijn_motor && b.motorboten[mijn_motor].boot->vast) laat_motor();
	meld_kar();
	meld_stil(), volg_ankers();
	klant.stuur(mijn(), nu());
	maak_lopers();
	teken_overstap(dt);
	lopers.insert(lopers.end(), b.helling->helpers.begin(), b.helling->helpers.end());
}

void VletSpel::Binnen::Samen::kies_wind(double bft, double van) {
	if (!beheerder()) melding = "De wind kiest wie het spel opende";
	else klant.wens({net::Wens::WIND, 0, clampf(bft, 0.0, net::HARDSTE_WIND), van, 0});
}

// ---- VletSpel naar buiten toe ----

bool VletSpel::samen() const { return b->samen->doet_mee(); }
void VletSpel::sluit_scherm() { b->samen->scherm.dicht(); }
std::string VletSpel::samen_zet_open() { return b->samen->scherm.openen(0); }
const std::vector<AndereLoper>& VletSpel::andere_lopers() const { return b->samen->aan() ? b->samen->lopers : b->helling->helpers; }
std::string VletSpel::samen_keuze() const { return b->samen->keuze.regel(); }
void VletSpel::zet_samen_keuze(const std::string& regel) { b->samen->keuze.lees(regel); }
void VletSpel::ook_server(const std::string& adres, const std::string& naam) { b->samen->scherm.ook(adres, naam); }
void VletSpel::samen_klok(std::function<double()> klok) { b->samen->klok = std::move(klok); }
void VletSpel::sluit_samen() {
	b->samen->reis.reset();
	b->samen->weg("");
}
void VletSpel::samen_blijf(const std::string& reden) {
	sluit_samen();
	b->samen->waarom = reden;
}

bool VletSpel::typt() const { return b->samen->scherm.typt() || b->baan_scherm.typt() || b->eigen->scherm.typt() || b->eigen->zeiler.typt() || b->instel.vraagt_toets(); }

bool VletSpel::samen_reis(int& gebied, std::string& doel) {
	std::optional<Binnen::Samen::Doel>& r = b->samen->reis;
	if (!r) return false;
	gebied = r->gebied;
	doel = r->ip + "," + std::to_string(r->poort) + "," + r->sleutel;
	// reis blijft staan: het spel dat je zelf openzette mag niet dicht als deze kaart weggaat
	return true;
}

void VletSpel::samen_verder(const std::string& doel) {
	const size_t i = doel.find(','), k = doel.find(',', i + 1);
	if (i == std::string::npos || k == std::string::npos) return;
	Binnen::Samen::Doel d;
	d.ip = doel.substr(0, i);
	d.poort = std::atoi(doel.substr(i + 1, k - i - 1).c_str());
	d.sleutel = doel.substr(k + 1);
	d.gebied = b->samen->gebied;
	b->samen->verbind(d);
	b->samen->scherm.wacht(d);
}

}  // namespace vletspel
