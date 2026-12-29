// Welke boten er zijn om te slepen, hoe ze liggen, en welke er dichtbij genoeg is (slepen.h).
#include "helling.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"
#include "vrij.h"

namespace vletspel {

namespace {
constexpr double ROEP_VER = 25.0;      // m waarop een vlet onder zeil je ziet
constexpr double THUIS = 1.0;          // m
}

std::string VletSpel::Binnen::Slepen::naam(int id) const {
	id %= ACHTER;
	if (id == EIGEN) return "je eigen boot";
	if (id >= SPELER) {
		const net::Speler* s = b.samen->klant.zoek(id - SPELER);
		return "de boot van " + (s ? s->naam : std::string("een ander"));
	}
	if (id >= LIGGER) return "de " + b.ligplaatsen->naam(id - LIGGER);
	if (id >= VRIJ) return "de " + std::string((*b.vloot)[b.vrij->boten[static_cast<size_t>(id - VRIJ)].vloot].naam);
	return "de " + b.motorboten[static_cast<size_t>(id - MOTOR)].naam;
}

std::string VletSpel::Binnen::Slepen::kale_naam(int sleper) const { return sleper == ZEIL ? "zeilboot" : naam(nummer(sleper)).substr(3); }

std::string VletSpel::Binnen::Slepen::kant(int id) const {
	const int nr = id % ACHTER;
	if (nr < MOTOR || nr >= VRIJ || !b.motorboten[static_cast<size_t>(nr - MOTOR)].hut) return naam(id);
	return naam(id) + (aan_achter(id) ? ", aan de achterkant" : ", aan de voorkant");
}

std::string VletSpel::Binnen::Slepen::sleept(int motor) const {
	std::string uit;
	std::vector<int> wie;
	for (const auto& l : lijnen(motor).links) wie.push_back(l.id);
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen) if (a.er && b.samen->van_net(a.nu.sleper) == motor) wie.push_back(SPELER + a.id);
	for (size_t i = 0; i < wie.size(); i++) uit += (i == 0 ? "" : i + 1 == wie.size() ? " en " : ", ") + kant(wie[i]);
	return uit;
}

/// Hoe hij ligt en vaart; nee als die boot er niet is.
bool VletSpel::Binnen::Slepen::haal(int id, boten::Sleepling& s, Vector3& vaart) const {
	const auto licht = [&](const boten::LichteBoot& l, const Tuig& t) {
		s = {draai_y(l.yaw()) * draai_z(l.duik) * Basis(Vector3(1.0, 0.0, 0.0), l.phi), Vector3(l.plek().x, l.hoogte, l.plek().y), t.boeg, t.hek_oog};
		vaart = Vector3(l.snelheid().x, 0.0, l.snelheid().y);
	};
	if (id == EIGEN) {
		s = {b.vlet.get_boat_basis(), b.vlet.pos, b.boeg, b.hek_oog};
		vaart = b.vlet.get_world_velocity();
		return !b.helling->droog();
	}
	if (id >= SPELER && id < ACHTER) {
		for (const Samen::Ander& a : b.samen->anderen) {
			if (a.id != id - SPELER) continue;
			const net::BootStaat& q = a.nu.boot;
			const net::Speler* wie = b.samen->klant.zoek(a.id);
			const Tuig& t = b.tuigen[wie && wie->boot < b.vloot->aantal && (*b.vloot)[b.samen->vloot_nr(*wie)].schouw ? 1 : 0];
			s = {draai_y(q.yaw), Vector3(q.x, q.y, q.z), t.boeg, t.hek_oog};
			vaart = Vector3(q.vx, 0.0, q.vz);
			return a.er && !a.nu.droog;
		}
		return false;
	}
	if (id >= LIGGER && id < ACHTER) {
		const int nr = id - LIGGER;
		if (nr >= Ligplaatsen::AANTAL || !b.ligplaatsen->te_zien(nr)) return false;
		const Tuig& t = b.ligplaatsen->tuig_van(nr);
		if (const auto z = zwervers.find(nr); z != zwervers.end()) return licht(z->second.boot, t), true;
		const Stand3 st = stand(b.ligplaatsen->boot(nr).boot);
		s = {st.basis, st.plek, t.boeg, t.hek_oog};
		vaart = Vector3();
		return true;
	}
	if (id >= VRIJ && id < LIGGER) {
		if (static_cast<size_t>(id - VRIJ) >= b.vrij->boten.size()) return false;
		return licht(b.vrij->boten[static_cast<size_t>(id - VRIJ)].schipper.boot, b.tuigen[0]), true;
	}
	const bool om = aan_achter(id);
	const Motorplek& m = b.motorboten[static_cast<size_t>(id % ACHTER - MOTOR)];
	s = {m.boot->houding(), m.boot->plek(), om ? m.sleep.beting : m.oog_voor, om ? m.oog_voor : m.sleep.beting};
	vaart = m.boot->snelheid();
	return !m.weg;
}

Stand3 VletSpel::Binnen::Slepen::stand_op(int id, double t) const {
	if (id == EIGEN) return t >= 1.0 ? Stand3{b.vlet.get_boat_basis(), b.vlet.pos} : stand(b.beeld.boot);
	if (id >= SPELER) {
		for (const Samen::Ander& a : b.samen->anderen) {
			const net::BootStaat& q = t >= 1.0 ? a.nu.boot : a.toen.boot;
			if (a.id == id - SPELER) return {draai_y(q.yaw) * draai_z(q.duik) * Basis(Vector3(1.0, 0.0, 0.0), q.helling), Vector3(q.x, q.y, q.z)};
		}
		return {};
	}
	if (id < VRIJ) {
		const boten::Motorboot::Stand s = b.motorboten[static_cast<size_t>(id - MOTOR)].boot->stand(t);
		return {s.basis, s.plek};
	}
	BootStand s;
	if (id < LIGGER) {
		const Vrij::Boot& a = b.vrij->boten[static_cast<size_t>(id - VRIJ)];
		s = meng(a.vorig, a.nieuw, t);
	} else {
		const auto z = zwervers.find(id - LIGGER);
		if (z == zwervers.end()) return stand(b.ligplaatsen->boot(id - LIGGER).boot);
		s = meng(z->second.vorig, z->second.nieuw, t);
	}
	return {draai_y(s.yaw) * draai_z(s.duik) * Basis(Vector3(1.0, 0.0, 0.0), s.helling), Vector3(s.plek.x, s.hoogte, s.plek.y)};
}

bool VletSpel::Binnen::Slepen::ligt_thuis(int id) const {
	if (id >= SPELER) {
		for (const Samen::Ander& a : b.samen->anderen) if (a.id == id - SPELER) return a.nu.boot.vast;
		return true;
	}
	if (id >= LIGGER) return zwervers.count(id - LIGGER) == 0;
	if (id == EIGEN) return b.vast == 1;
	if (id >= VRIJ) return false;
	const Motorplek& m = b.motorboten[static_cast<size_t>(id - MOTOR)];
	return m.boot->vast && m.thuis(THUIS);
}

/// Mag deze boot achter deze motorboot? Nooit in een kring, en een boot hangt maar aan een lijn.
bool VletSpel::Binnen::Slepen::mag(int motor, int id) const {
	if (voor(id) >= 0 || (motor < ZEIL && b.langszij->van(id) == motor) || (id >= MOTOR && id < VRIJ && b.langszij->bij(id - MOTOR))) return false;      // wie langszij ligt gaat er niet ook achter
	for (int m = motor, n = 0; m >= 0 && n < VRIJ; m = voor(nummer(m)), n++) if (id == nummer(m)) return false;
	if (id >= SPELER) return true;
	if (id == EIGEN) return !b.helling->droog();
	if (id >= VRIJ) return true;
	return !stuurt(id - MOTOR);
}

Vector3 VletSpel::Binnen::Slepen::haakpunt(int motor, size_t nr, double t) const {
	const boten::Sleep& sleep = lijnen(motor);
	// hangt jouw zeilboot achter de motorboot van een ander, dan weet die daar niets van: wat er na jou kwam zit aan de motorboot zelf
	if (nr == 1 && sleep.links[0].id == EIGEN && !b.samen->reken_ik(nummer(motor))) nr = 0;
	if (nr == 0) return stand_op(nummer(motor), t) * sleep.beting;
	boten::Sleepling s;
	Vector3 v;
	const int id = sleep.links[nr - 1].id;
	haal(id, s, v);
	return t >= 1.0 ? s.stand * s.hek + s.plek : stand_op(id, t) * s.hek;      // het beeld van je eigen boot loopt iets achter
}

int VletSpel::Binnen::Slepen::zoek(int motor, bool ook_liggers) const {
	const boten::Sleep& sleep = lijnen(motor);
	const Motorplek* m = motor < ZEIL ? &b.motorboten[static_cast<size_t>(motor)] : nullptr;
	if ((m ? m->weg || m->volgt : b.helling->droog()) || static_cast<int>(sleep.links.size()) >= sleep.hoogstens || b.bezig()) return -1;
	const bool stil = !m && !ook_liggers;      // onder zeil bieden we vanzelf alleen een lege boot aan: andere zeilers kom je de hele tijd tegen
	const Vector3 p = haakpunt(motor, sleep.links.size(), 1.0);
	int beste = -1;
	double ver = 1e9;
	const auto kijk = [&](int id, double voorkeur, int kant = 0) {
		boten::Sleepling s;
		Vector3 v;
		if (!mag(motor, id) || !haal(id + kant, s, v) || (!ook_liggers && ligt_thuis(id))) return;
		const Vector3 oog = s.stand * s.boeg + s.plek;
		const double d = std::hypot(oog.x - p.x, oog.z - p.z);
		const bool zeilt = id >= VRIJ && id < LIGGER;
		if (!(zeilt ? d < ROEP_VER : boten::Sleep::kan(p, oog, Vector3())) || d - voorkeur >= ver) return;
		ver = d - voorkeur;
		beste = id + kant;
	};
	kijk(EIGEN, b.vast == 0 ? 100.0 : 0.0);      // je eigen boot gaat voor, behalve als hij vastligt
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		if (stil && b.motorboten[i].volgt) continue;
		kijk(MOTOR + static_cast<int>(i), 0.0);
		if (b.motorboten[i].hut) kijk(MOTOR + static_cast<int>(i), 0.0, ACHTER);      // de dichtstbijzijnde kant
	}
	for (size_t i = 0; !stil && i < b.vrij->boten.size(); i++) kijk(VRIJ + static_cast<int>(i), 0.0);
	for (int i = 0; b.ligplaatsen->kan() && i < b.ligplaatsen->aantal(); i++) kijk(LIGGER + i, 0.0);
	if (b.samen->aan() && !stil) for (const Samen::Ander& a : b.samen->anderen) if (a.er) kijk(SPELER + a.id, 0.0);
	return beste;
}

int VletSpel::Binnen::Slepen::zoek_sleper(int id, bool ook_liggers) const {
	if (b.bezig() || achter_wie(id) >= 0 || (id == EIGEN && (b.te_voet || b.aan_stuur >= 0))) return -1;
	boten::Sleepling s;
	Vector3 v;
	if (!haal(id, s, v)) return -1;
	const Vector3 oog = s.stand * s.boeg + s.plek;
	int beste = -1;
	double ver = 1e9;
	for (const int i : slepers()) {
		const boten::Sleep& sleep = lijnen(i);
		if (!haal(nummer(i), s, v) || (!ook_liggers && (i >= ZEIL || (b.motorboten[static_cast<size_t>(i)].boot->vast && b.motorboten[static_cast<size_t>(i)].thuis(THUIS))))) continue;
		if (static_cast<int>(sleep.links.size()) >= sleep.hoogstens || !mag(i, id)) continue;
		const Vector3 p = haakpunt(i, sleep.links.size(), 1.0);
		if (!boten::Sleep::kan(p, oog, Vector3()) || p.distance_to(oog) >= ver) continue;
		ver = p.distance_to(oog);
		beste = i;
	}
	return beste;
}

double VletSpel::Binnen::Slepen::af(int motor, int id) const {
	boten::Sleepling s;
	Vector3 v;
	if (!haal(id, s, v)) return 1e9;
	const Vector3 p = haakpunt(motor, lijnen(motor).links.size(), 1.0), oog = s.stand * s.boeg + s.plek;
	return std::hypot(oog.x - p.x, oog.z - p.z);
}

VletSpel::Binnen::Slepen::Keus VletSpel::Binnen::Slepen::kies(int motor, bool ook_liggers) const {
	const int id = zoek(motor, ook_liggers), voor = zoek_sleper(nummer(motor), ook_liggers);
	const bool eigen = id == EIGEN && b.vast == 0;      // die gaat voor
	if (voor >= 0 && !eigen && (id < 0 || af(voor, nummer(motor)) < af(motor, id))) return {voor, nummer(motor)};
	return {id >= 0 ? motor : -1, id};
}

}  // namespace vletspel
