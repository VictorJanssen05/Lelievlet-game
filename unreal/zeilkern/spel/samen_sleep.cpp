// Slepen bij samen zeilen. De server houdt bij wat er achter wat hangt (net/server_boten.cpp). Een boot zonder schipper rekent de sleper uit, tot
// hij los is en stilligt; vaart er iemand in, dan rekent die hem zelf uit, en voelt de sleper een schaduw met zijn gewicht (Slepen::trek_lijn).
#include "helling.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"

namespace vletspel {

constexpr double ANTWOORD = 2.0;      // s: zo lang geldt een lijn die we zelf vast- of losmaakten, ook als de server iets anders zegt

BootStand boot_stand(const net::MotorStaat& s) {
	const Vector3 x(s.ax[0], s.ax[1], s.ax[2]), y(s.ay[0], s.ay[1], s.ay[2]);
	BootStand u;
	u.plek = Vector2(s.x, s.z);
	u.hoogte = s.y;
	u.yaw = std::atan2(-getal(x.z), getal(x.x));
	u.duik = std::asin(clampf(x.y, -1.0, 1.0));
	u.helling = std::atan2(-getal(x.cross(y).y), getal(y.y));
	return u;
}

const net::Vaartuig* VletSpel::Binnen::Samen::vaartuig(int slot) const {
	return aan() && slot >= 0 && slot < static_cast<int>(klant.vaartuigen.size()) ? &klant.vaartuigen[static_cast<size_t>(slot)] : nullptr;
}
bool VletSpel::Binnen::Samen::van_mij(int slot) const {
	const net::Vaartuig* v = vaartuig(slot);
	return v && (gevraagd.count(slot) > 0 || v->rekent == klant.welkom.id);
}
bool VletSpel::Binnen::Samen::van_ander(int slot) const {
	const net::Vaartuig* v = vaartuig(slot);
	return v && v->rekent != 0 && !van_mij(slot);
}

/// Van een nummer in Slepen naar het Vaartuig op de server en terug; -1 als die er niet is.
int VletSpel::Binnen::Samen::slot_van(int id) const {
	id %= Slepen::ACHTER;
	if (id >= Slepen::MOTOR && id < Slepen::VRIJ) return id - Slepen::MOTOR;
	if (id >= Slepen::LIGGER && id < Slepen::SPELER) return net::MOTORBOTEN + id - Slepen::LIGGER;
	const int wie = id == Slepen::EIGEN ? klant.welkom.id : id >= Slepen::SPELER ? id - Slepen::SPELER : 0;
	for (int i = net::ZEILERS; wie != 0 && i < static_cast<int>(klant.vaartuigen.size()); i++) if (klant.vaartuigen[static_cast<size_t>(i)].schipper == wie) return i;
	return -1;
}
int VletSpel::Binnen::Samen::id_van(int slot) const {
	const net::Vaartuig* v = vaartuig(slot);
	if (!v) return -1;
	if (slot < net::MOTORBOTEN) return Slepen::MOTOR + slot;
	if (slot < net::ZEILERS) return Slepen::LIGGER + slot - net::MOTORBOTEN;
	return v->schipper == 0 ? -1 : v->schipper == klant.welkom.id ? static_cast<int>(Slepen::EIGEN) : Slepen::SPELER + v->schipper;
}

/// Reken ik deze boot van Slepen uit? Alleen varen: altijd.
bool VletSpel::Binnen::Samen::reken_ik(int id) const {
	const int slot = slot_van(id);
	return !aan() || id == Slepen::EIGEN || (id < Slepen::SPELER && slot >= 0 && (slot == mijn_motor || van_mij(slot)));
}
bool VletSpel::Binnen::Samen::van_niemand(int id) const {
	const net::Vaartuig* v = vaartuig(slot_van(id));
	return v && v->rekent == 0;
}
bool VletSpel::Binnen::Samen::iemand_in(int id) const {
	const net::Vaartuig* v = vaartuig(slot_van(id));
	return v && v->schipper != 0 && v->schipper != klant.welkom.id;
}

bool VletSpel::Binnen::Samen::vaart_daar(int slot, net::MotorStaat& uit) const {
	const net::Vaartuig* v = vaartuig(slot);
	net::Staat q;
	if (!v || v->rekent == 0 || !klant.zien(v->rekent, b.env.sim_time + STAP, q)) return false;
	const net::MotorStaat* m = net::Klant::van(q, slot);
	return m && (uit = *m, true);
}

/// Waar de server zegt dat hij ligt, of vaart; nee als hij gewoon op zijn eigen plek ligt.
bool VletSpel::Binnen::Samen::stand_van(int slot, net::MotorStaat& uit) const {
	const net::Vaartuig* v = vaartuig(slot);
	if (!v) return false;
	if (vaart_daar(slot, uit)) return true;
	uit = v->staat;
	return v->bekend;
}

/// Zeg de server wat er nu achter deze boot hangt; id -1: niets meer. Tot hij antwoordt geldt wat wij al deden.
void VletSpel::Binnen::Samen::vraag_lijn(int voor, int id, bool achterkant, double lang) {
	const int slot = slot_van(voor), daar = slot_van(id);
	if (!vaartuig(slot) || (id >= 0 && daar < 0)) return;
	lijn_open[voor] = {id, nu() + ANTWOORD};
	lijn_vraag = klant.vaartuigen_versie;
	if (id >= 0 && (reken_ik(voor) || van_niemand(voor))) {
		if (van_niemand(voor)) gevraagd.insert(slot);
		for (int na = id, n = 0; na >= 0 && n < Slepen::KETEN; n++, na = b.slepen->erachter(na)) {
			const net::Vaartuig* v = vaartuig(slot_van(na));
			if (!v || v->schipper != 0 || (v->rekent != 0 && b.slepen->slepers(na).size() > 1)) break;
			gevraagd.insert(slot_van(na));
		}
	}
	klant.wens({net::Wens::LIJN, slot, static_cast<double>(daar), achterkant ? -lang : lang, 0});
}

void VletSpel::Binnen::Samen::duw_weg(int slot) {
	const net::Vaartuig* v = vaartuig(slot);
	if (!v || v->schipper != 0 || v->rekent != 0 || !gevraagd.insert(slot).second) return;
	lijn_vraag = klant.vaartuigen_versie;
	klant.wens({net::Wens::RAAK, slot, 0.0, 0.0, 0});
}

/// De lijnen zoals de server ze kent. Hing een ander je aan of gooide hij je los, dan zie je dat.
void VletSpel::Binnen::Samen::volg_lijnen() {
	if (race() || b.ligplaatsen->stapt_over()) return;      // de lijnen verhuizen mee zodra jij in je andere boot zit
	const int was = b.sleper;
	const std::string wie = was >= 0 ? b.slepen->naam(was) : "";
	b.slepen->neem_over(klant.vaartuigen);
	if (b.sleper == was) return;
	melding = b.sleper < 0 ? "Je boot is los van " + wie : "Je boot hangt achter " + b.slepen->naam(b.sleper) + ". Houd vastmaken in om los te gooien";
}

/// Ligt een boot van niemand stil, dan hoeven wij hem niet meer uit te rekenen.
void VletSpel::Binnen::Samen::meld_stil() {
	for (int slot = 0; slot < static_cast<int>(klant.vaartuigen.size()); slot++) {
		const net::Vaartuig& v = klant.vaartuigen[static_cast<size_t>(slot)];
		if (v.rekent != klant.welkom.id || v.schipper != 0 || v.na >= 0 || slot == mijn_motor || gevraagd.count(slot) > 0 || b.slepen->achter_wie(id_van(slot)) >= 0 || b.langszij->vast(id_van(slot))) continue;
		if (std::any_of(klant.vaartuigen.begin(), klant.vaartuigen.end(), [&](const net::Vaartuig& w) { return w.na == slot; })) continue;      // er zit nog een lijn aan
		const bool stil = slot >= net::MOTORBOTEN ? !b.slepen->drijft(slot - net::MOTORBOTEN) : slot >= static_cast<int>(b.motorboten.size()) || (!b.motorboten[slot].volgt && b.motorboten[slot].boot->vast && b.motorboten[slot].geduwd > Slepen::DUW_NA && !(b.motorboten[slot].wacht() && b.motorboten[slot].wacht()->anker.uit()));
		if (!stil || stil_gemeld[slot] == klant.vaartuigen_versie) continue;
		stil_gemeld[slot] = klant.vaartuigen_versie;
		klant.wens({net::Wens::LIGT, slot, 0.0, 0.0, 0});
	}
}

/// Alles zonder schipper dat ik uitreken.
void VletSpel::Binnen::Samen::mijn_sleep(net::Staat& s) const {
	for (int slot = 0; slot < static_cast<int>(klant.vaartuigen.size()) && s.mee.size() < net::MEE_MEEST; slot++) {
		if (!van_mij(slot) || slot == mijn_motor || slot >= net::ZEILERS) continue;
		if (slot < net::MOTORBOTEN) {
			if (slot < static_cast<int>(b.motorboten.size()) && !b.motorboten[slot].volgt && !b.motorboten[slot].weg) s.mee.push_back({slot, motor_staat(*b.motorboten[slot].boot)});
		} else if (b.ligplaatsen->te_zien(slot - net::MOTORBOTEN)) s.mee.push_back({slot, b.slepen->ligger_staat(slot - net::MOTORBOTEN)});
	}
	b.slepen->zeg_trek(s.trek);
}

Vector3 VletSpel::Binnen::Samen::trekt_aan(int voor) const {
	const int slot = slot_van(voor);
	const net::Vaartuig* v = vaartuig(slot);
	for (const Ander& a : anderen) {
		if (!v || a.id != v->rekent || !a.er) continue;
		for (const net::Staat::Trek& t : a.nu.trek) if (t.nr == slot) return Vector3(t.x, 0.0, t.z);
	}
	return Vector3();
}

// ------------------------------------------------------------------ in Slepen

/// Maakt alle lijnen gelijk aan die op de server, behalve waar we zelf net iets vroegen.
void VletSpel::Binnen::Slepen::neem_over(const std::vector<net::Vaartuig>& server) {
	struct Wil { int id; bool om; double lang; };
	std::map<int, Wil> wil;
	for (int slot = 0; slot < static_cast<int>(server.size()); slot++) {
		const net::Vaartuig& v = server[static_cast<size_t>(slot)];
		const int voor = b.samen->id_van(slot), id = b.samen->id_van(v.na);
		if (id >= 0 && voor >= 0) wil[voor] = {id, v.na_om, v.na_lang};
	}
	auto& open = b.samen->lijn_open;
	const auto wacht = [&](int voor) { return open.count(voor) > 0; };
	std::erase_if(open, [&](const auto& q) {
		const auto w = wil.find(q.first);
		return b.samen->nu() > q.second.tot || (w == wil.end() ? -1 : w->second.id) == q.second.id;
	});
	std::vector<int> weg;
	const auto kijk = [&](int voor) {
		const auto w = wil.find(voor);
		if (!leeg(voor) && !wacht(voor) && (w == wil.end() || w->second.id != erachter(voor))) weg.push_back(voor);
	};
	for (size_t i = 0; i < b.motorboten.size(); i++) kijk(MOTOR + static_cast<int>(i));
	for (const auto& [voor, s] : zeilers) kijk(voor);
	for (const int voor : weg) ontkoppel(voor);
	const auto is_er = [&](int id) { return id < MOTOR || id >= VRIJ || id - MOTOR < static_cast<int>(b.motorboten.size()); };
	for (const auto& [voor, w] : wil) {
		boten::Sleepling s;
		Vector3 v;
		if (wacht(voor) || !leeg(voor) || !is_er(voor) || !is_er(w.id)) continue;
		if (!haal(voor, s, v) || !haal(w.id + (w.om ? static_cast<int>(ACHTER) : 0), s, v)) continue;
		koppel(voor, w.id, w.om, w.lang);      // de lengte van de server: waar de boten nu lijken te liggen kan een tel achterlopen
		if (w.id == EIGEN || w.id == MOTOR + b.aan_stuur) maak_los(w.id);
		if (w.id == MOTOR + b.aan_stuur) b.samen->meld("Je hangt achter " + naam(voor) + ". Houd vastmaken in om los te gooien");
	}
}

void VletSpel::Binnen::Slepen::alleen_eigen() {
	const int was = b.sleper;
	for (Motorplek& m : b.motorboten) std::erase_if(m.sleep.links, [](const auto& l) { return l.id != EIGEN; });
	zeilers.clear();
	schaduw.clear();
	std::erase_if(omgekeerd, [&](int voor) { return leeg(voor); });
	b.samen->lijn_open.clear();
	b.langszij->paren.clear();
	b.langszij->open.clear();
	b.langszij->schimmen.clear();
	if (was < 0 || (was >= MOTOR && was < VRIJ)) return;
	b.sleper = -1;
	b.invoer["free_helm"] = false;
}

/// Een boot die een ander uitrekent achter een boot van jou. Zijn echte plek komt te laat binnen om een strakke lijn aan te hangen; daarom trekt de lijn
/// aan een schaduw met hetzelfde gewicht, die steeds naar de echte boot toe schuift. Wat de lijn dan trekt sturen we aan wie hem vaart.
void VletSpel::Binnen::Slepen::zet_schaduw(int voor, boten::Sleepling& s, const Vector3& v) {
	constexpr double BIJ = 1.0, SPRONG = 4.0;      // s; m
	const Vector3 oog = s.stand * s.boeg + s.plek;
	const Vector2 e(oog.x, oog.z), snel(v.x, v.z);
	auto [i, nieuw] = schaduw.try_emplace(voor, Schaduw{e, snel, Vector2()});
	Schaduw& q = i->second;
	if (nieuw || q.p.distance_to(e) > SPRONG) q = {e, snel, Vector2()};
	q.v += (snel - q.v) * (STAP / BIJ);
	q.p += q.v * STAP + (e - q.p) * (STAP / BIJ);
	s.plek += Vector3(q.p.x - e.x, 0.0, q.p.y - e.y);
}

void VletSpel::Binnen::Slepen::duw_schaduw(int voor, const Vector3& f) {
	const auto i = schaduw.find(voor);
	if (i == schaduw.end()) return;
	Schaduw& q = i->second;
	q.v += Vector2(f.x, f.z) * (STAP / kg(erachter(voor)));
	q.f += (Vector2(f.x, f.z) - q.f) * 0.15;      // gemiddeld over een tiende seconde, want zo vaak gaat het de deur uit
}

void VletSpel::Binnen::Slepen::zeg_trek(std::vector<net::Staat::Trek>& uit) const {
	for (const auto& [voor, q] : schaduw) if (const int slot = b.samen->slot_van(voor); slot >= 0) uit.push_back({slot, q.f.x, q.f.y});
}

net::MotorStaat VletSpel::Binnen::Slepen::ligger_staat(int nr) const {
	const auto z = zwervers.find(nr);
	const BootStand s = z == zwervers.end() ? b.ligplaatsen->stand_nu(nr) : z->second.nieuw;
	const Basis om = draai_y(s.yaw) * draai_z(s.duik) * Basis(Vector3(1.0, 0.0, 0.0), s.helling);
	const Vector3 x = om.kolom(0), y = om.kolom(1);
	net::MotorStaat u;
	u.x = s.plek.x;
	u.y = s.hoogte;
	u.z = s.plek.y;
	u.ax[0] = x.x, u.ax[1] = x.y, u.ax[2] = x.z;
	u.ay[0] = y.x, u.ay[1] = y.y, u.ay[2] = y.z;
	if (z != zwervers.end()) u.vx = z->second.boot.snelheid().x, u.vz = z->second.boot.snelheid().y;
	u.vast = z == zwervers.end();
	return u;
}

// ------------------------------------------------------------------ in Ligplaatsen

/// Samen zeilen: een lege boot van de club ligt in zijn box, of waar iemand hem heen sleepte.
void VletSpel::Binnen::Ligplaatsen::volg_server() {
	static_assert(AANTAL <= net::CLUBBOTEN, "elke boot aan de steiger heeft een nummer op de server");
	for (int i = 0; i < aantal(); i++) {
		const size_t k = static_cast<size_t>(i);
		const int slot = net::MOTORBOTEN + i;
		const auto& spelers = b.samen->klant.spelers;
		if (i == wil || b.samen->van_mij(slot) || std::any_of(spelers.begin(), spelers.end(), [&](const net::Speler& s) { return s.boot == i; })) continue;
		if (net::MotorStaat s; b.samen->van_ander(slot)) {
			if (!b.samen->vaart_daar(slot, s)) continue;      // bij het overgeven zegt even niemand waar hij is: dan blijft hij daar, want de plek die de server eerder noemde is oud
			const BootStand daar = boot_stand(s);
			drijf(i, daar);
			vaart[k] = Vector2(s.vx, s.vz);
			toon(i, daar);
		} else if (b.samen->stand_van(slot, s)) {
			const BootStand daar = boot_stand(s);
			if (const Ligt l = van_server(i, daar, s.vast); los[k] || !elders[k] || ligt[k].vast != l.vast || ligt[k].p.distance_to(l.p) > 0.02) {      // daar bleef hij liggen
				leg_neer(i, l);
				elders[k] = true;
				lig_stil(i);
			}
		} else if (elders[k]) {
			elders[k] = false;
			leg_neer(i, box(i));
			lig_stil(i);
		}
	}
}

}  // namespace vletspel
