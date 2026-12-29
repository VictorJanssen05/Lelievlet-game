// Slepen bij samen zeilen. De server houdt bij wat er achter wat hangt (net/server_boten.cpp). Een boot zonder schipper rekent de sleper uit, tot
// hij los is en stilligt; vaart er iemand in, dan rekent die hem zelf uit, en voelt de sleper een schaduw met zijn gewicht (Slepen::trek).
#include "helling.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"

namespace vletspel {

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

/// Een zeilboot die sleept heet op het net MOTORBOTEN + het nummer van de speler; bij Slepen is die van jezelf altijd ZEIL.
int VletSpel::Binnen::Samen::naar_net(int sleper) const { return sleper == Slepen::ZEIL ? Slepen::ZEIL + klant.welkom.id : sleper; }
int VletSpel::Binnen::Samen::van_net(int sleper) const { return sleper == Slepen::ZEIL + klant.welkom.id ? Slepen::ZEIL : sleper; }

/// Reken ik deze boot van Slepen uit? Alleen varen: altijd.
bool VletSpel::Binnen::Samen::reken_ik(int id) const {
	const int slot = Slepen::slot_van(id);
	return !aan() || id == Slepen::EIGEN || (slot >= 0 && (slot == mijn_motor || van_mij(slot)));
}

/// Waar de server zegt dat hij ligt, of vaart; nee als hij gewoon op zijn eigen plek ligt.
bool VletSpel::Binnen::Samen::stand_van(int slot, net::MotorStaat& uit) const {
	const net::Vaartuig* v = vaartuig(slot);
	if (!v) return false;
	net::Staat q;
	if (v->rekent != 0 && klant.zien(v->rekent, b.env.sim_time + STAP, q)) if (const net::MotorStaat* m = net::Klant::van(q, slot)) return uit = *m, true;
	uit = v->staat;
	return v->bekend;
}

void VletSpel::Binnen::Samen::vraag_lijn(int id, int motor, bool achterkant) {
	const int slot = Slepen::slot_van(id);
	const net::Vaartuig* v = vaartuig(slot);
	if (!v) return;
	lijn_vraag = klant.vaartuigen_versie;
	if (motor >= 0 && v->schipper == 0) gevraagd.insert(slot);
	klant.wens({net::Wens::LIJN, slot, static_cast<double>(naar_net(motor)), achterkant ? 1.0 : 0.0, 0});
}

void VletSpel::Binnen::Samen::duw_weg(int slot) {
	const net::Vaartuig* v = vaartuig(slot);
	if (!v || v->schipper != 0 || v->rekent != 0 || !gevraagd.insert(slot).second) return;
	lijn_vraag = klant.vaartuigen_versie;
	klant.wens({net::Wens::RAAK, slot, 0.0, 0.0, 0});
}

/// Een lijn naar de zeilboot van een ander, of die weer los. Hij haakt zelf aan.
void VletSpel::Binnen::Samen::gooi_naar(int speler, int motor) { klant.wens({net::Wens::LIJN, net::Wens::EEN_SPELER, static_cast<double>(naar_net(motor)), 0.0, speler}); }

/// De lijnen zoals de server ze kent, en wat er tegen jou gezegd wordt. Zolang er een vraag van ons open staat wachten we het antwoord af.
void VletSpel::Binnen::Samen::volg_lijnen() {
	if (klant.vaartuigen_versie > lijn_vraag) {
		for (const int i : b.slepen->slepers()) b.slepen->neem_over(i, klant.vaartuigen);
	}
	for (; !klant.lijnen.empty(); klant.lijnen.pop_front()) {
		const auto [id, wie] = klant.lijnen.front();
		const int motor = van_net(wie);
		const net::Speler* s = klant.zoek(id);
		if (!s || race() || (motor < Slepen::ZEIL && motor >= static_cast<int>(b.motorboten.size()))) continue;
		if (motor < 0) {
			b.slepen->laat_los(Slepen::EIGEN);
			melding = s->naam + " gooide je boot los";
		} else if (b.sleper < 0) {
			b.slepen->haak(motor, Slepen::EIGEN);
			if (b.sleper >= 0) melding = s->naam + " sleept je boot. Vastmaken gooit de lijn los";
		}
	}
}

/// Ligt een boot van niemand stil, dan hoeven wij hem niet meer uit te rekenen.
void VletSpel::Binnen::Samen::meld_stil() {
	for (int slot = 0; slot < static_cast<int>(klant.vaartuigen.size()); slot++) {
		const net::Vaartuig& v = klant.vaartuigen[static_cast<size_t>(slot)];
		if (v.rekent != klant.welkom.id || v.schipper != 0 || v.achter >= 0 || slot == mijn_motor || gevraagd.count(slot) > 0 || b.slepen->achter_wie(Slepen::id_van(slot)) >= 0) continue;
		if (std::any_of(klant.vaartuigen.begin(), klant.vaartuigen.end(), [&](const net::Vaartuig& w) { return w.achter == slot; })) continue;      // er hangt nog iets achter
		const bool stil = slot >= net::MOTORBOTEN ? !b.slepen->drijft(slot - net::MOTORBOTEN) : slot >= static_cast<int>(b.motorboten.size()) || (!b.motorboten[slot].volgt && b.motorboten[slot].boot->vast && b.motorboten[slot].geduwd > Slepen::DUW_NA && !(b.motorboten[slot].wacht() && b.motorboten[slot].wacht()->anker.uit()));
		if (!stil || stil_gemeld[slot] == klant.vaartuigen_versie) continue;
		stil_gemeld[slot] = klant.vaartuigen_versie;
		klant.wens({net::Wens::LIGT, slot, 0.0, 0.0, 0});
	}
}

/// Alles zonder schipper dat ik uitreken.
void VletSpel::Binnen::Samen::mijn_sleep(net::Staat& s) const {
	for (int slot = 0; slot < static_cast<int>(klant.vaartuigen.size()) && s.mee.size() < net::MEE_MEEST; slot++) {
		if (!van_mij(slot) || slot == mijn_motor) continue;
		if (slot < net::MOTORBOTEN) {
			if (slot < static_cast<int>(b.motorboten.size()) && !b.motorboten[slot].volgt && !b.motorboten[slot].weg) s.mee.push_back({slot, motor_staat(*b.motorboten[slot].boot)});
		} else if (b.ligplaatsen->te_zien(slot - net::MOTORBOTEN)) s.mee.push_back({slot, b.slepen->ligger_staat(slot - net::MOTORBOTEN)});
	}
	b.slepen->zeg_trek(s.trek);
}

Vector3 VletSpel::Binnen::Samen::trekt_aan(int slot, int sleper_) const {
	const net::Vaartuig* v = vaartuig(sleper_);
	const int wie = sleper_ > Slepen::ZEIL ? sleper_ - Slepen::ZEIL : v && sleper_ < Slepen::ZEIL ? v->rekent : 0;
	for (const Ander& a : anderen) {
		if (a.id != wie || !a.er) continue;
		for (const net::Staat::Trek& t : a.nu.trek) if (t.nr == slot) return Vector3(t.x, 0.0, t.z);
	}
	return Vector3();
}

// ------------------------------------------------------------------ in Slepen

/// Maakt de sleep achter deze motorboot gelijk aan die op de server. Je eigen zeilboot blijft hangen waar hij hing.
void VletSpel::Binnen::Slepen::neem_over(int motor, const std::vector<net::Vaartuig>& server) {
	boten::Sleep& sleep = lijnen(motor);
	std::vector<std::pair<int, int>> wil;      // plaats en nummer
	for (int slot = 0; slot < static_cast<int>(server.size()); slot++) {
		if (b.samen->van_net(server[static_cast<size_t>(slot)].achter) != motor) continue;
		wil.push_back({server[static_cast<size_t>(slot)].plaats, id_van(slot)});
		if (slot < net::MOTORBOTEN) andersom = (andersom & ~(1u << id_van(slot))) | (server[static_cast<size_t>(slot)].andersom ? 1u << id_van(slot) : 0u);
	}
	std::sort(wil.begin(), wil.end());
	const auto erin = [&](int id) { return id == EIGEN || std::any_of(wil.begin(), wil.end(), [&](const auto& w) { return w.second == id; }); };
	for (size_t i = 0; i < sleep.links.size(); i++) if (!erin(sleep.links[i].id)) sleep.links.resize(i);
	for (const auto& [plaats, id] : wil) {
		boten::Sleepling s;
		Vector3 v;
		if (achter_wie(id) >= 0 || (id >= LIGGER && !b.ligplaatsen->te_zien(id - LIGGER))) continue;
		const Vector3 p = haakpunt(motor, sleep.links.size(), 1.0);
		const size_t was = sleep.links.size();
		sleep.haak(id, 0.0);
		if (sleep.links.size() == was) continue;
		if (!haal(id, s, v)) {
			sleep.links.resize(was);
			continue;
		}
		boten::Sleep::Link& l = sleep.links.back();
		l.d = p.distance_to(s.stand * s.boeg + s.plek);
		l.lang = maxf(l.lang, l.d);
		if (id == MOTOR + b.aan_stuur) {
			maak_los(id);
			b.samen->meld("Je hangt aan de lijn van de " + kale_naam(motor) + ". Slepen in het keuzewiel gooit je los");
		}
	}
}

/// Een boot die een ander uitrekent achter jouw motorboot. Zijn echte plek komt te laat binnen om een strakke lijn aan te hangen; daarom trekt de lijn
/// aan een schaduw met hetzelfde gewicht, die steeds naar de echte boot toe schuift. Wat de lijn dan trekt sturen we aan wie hem vaart.
void VletSpel::Binnen::Slepen::zet_schaduw(int id, boten::Sleepling& s, const Vector3& v) {
	constexpr double BIJ = 0.5, SPRONG = 4.0;      // s; m
	const Vector3 oog = s.stand * s.boeg + s.plek;
	const Vector2 e(oog.x, oog.z), snel(v.x, v.z);
	auto [i, nieuw] = schaduw.try_emplace(id, Schaduw{e, snel, Vector2()});
	Schaduw& q = i->second;
	if (nieuw || q.p.distance_to(e) > SPRONG) q = {e, snel, Vector2()};
	q.v += (snel - q.v) * (STAP / BIJ);
	q.p += q.v * STAP + (e - q.p) * (STAP / BIJ);
	s.plek += Vector3(q.p.x - e.x, 0.0, q.p.y - e.y);
}

void VletSpel::Binnen::Slepen::duw_schaduw(int id, const Vector3& f) {
	const auto i = schaduw.find(id);
	if (i == schaduw.end()) return;
	i->second.v += Vector2(f.x, f.z) * (STAP / b.motorboten[static_cast<size_t>(id - MOTOR)].kg);
	i->second.f += (Vector2(f.x, f.z) - i->second.f) * 0.15;      // gemiddeld over een tiende seconde, want zo vaak gaat het de deur uit
}

void VletSpel::Binnen::Slepen::zeg_trek(std::vector<net::Staat::Trek>& uit) const {
	for (const auto& [id, q] : schaduw) uit.push_back({slot_van(id), q.f.x, q.f.y});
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
		if (net::MotorStaat s; b.samen->stand_van(slot, s)) {
			const BootStand daar = boot_stand(s);
			if (b.samen->van_ander(slot)) {
				drijf(i, daar);
				vaart[k] = Vector2(s.vx, s.vz);
				toon(i, daar);
			} else if (const Ligt l = van_server(i, daar, s.vast); los[k] || !elders[k] || ligt[k].vast != l.vast || ligt[k].p.distance_to(l.p) > 0.02) {      // daar bleef hij liggen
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
