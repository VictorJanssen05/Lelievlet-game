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
constexpr size_t TREKKERS = 4;         // zoveel sleepboten hooguit aan een schip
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

std::string VletSpel::Binnen::Slepen::kale_naam(int id) const { return id == EIGEN ? "zeilboot" : naam(id).substr(3); }

std::string VletSpel::Binnen::Slepen::kant(int id) const {
	const int nr = id % ACHTER;
	if (nr < MOTOR || nr >= VRIJ || !b.motorboten[static_cast<size_t>(nr - MOTOR)].hut) return naam(id);
	return naam(id) + (aan_achter(id) ? ", aan de achterkant" : ", aan de voorkant");
}

std::string VletSpel::Binnen::Slepen::sleept(int id) const {
	std::string uit;
	for (int n = 0, na = erachter(id); na >= 0 && n < KETEN; n++) {
		const int verder = erachter(na);
		uit += (n == 0 ? "" : verder < 0 ? " en " : ", ") + kant(na);
		na = verder;
	}
	return uit;
}

/// Hoe hij ligt en vaart; nee als die boot er niet is.
bool VletSpel::Binnen::Slepen::haal(int id, boten::Sleepling& s, Vector3& vaart, bool kant) const {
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
	const bool om = kant ? id >= ACHTER : aan_achter(id);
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

/// Zeilen op en niet aan de kant: dan is hij aan het zeilen. Een motorboot met iemand erin mag wel altijd aan de lijn.
bool VletSpel::Binnen::Slepen::zeilt(int id) const {
	if (id < SPELER || id >= ACHTER) return false;
	for (const Samen::Ander& a : b.samen->anderen) if (a.er && a.id == id - SPELER) return (a.nu.boot.groot_op || a.nu.boot.fok_op) && !a.nu.boot.vast && achter_wie(id) < 0;
	return false;
}

/// Mag deze boot achter het eind van deze sleep? Nooit in een kring. Aan een motorboot mogen meer sleepboten tegelijk trekken.
bool VletSpel::Binnen::Slepen::mag(int voor, int id) const {
	if (voor < 0 || !leeg(voor) || in_sleep(id, voor) || telt(kop(voor)) + telt(id) > KETEN) return false;
	const auto motor = [](int nr) { return nr >= MOTOR && nr < VRIJ; };
	if (achter_wie(id) >= 0 && !(motor(id) && motor(voor) && achter_wie(voor) < 0 && slepers(id).size() < TREKKERS)) return false;
	if (b.langszij->in_sleep(id, kop(voor))) return false;      // wie langszij ligt gaat er niet ook achter
	if (id == EIGEN) return !b.helling->droog();
	return id >= VRIJ || !stuurt(id - MOTOR);
}

Vector3 VletSpel::Binnen::Slepen::haakpunt(int id, double t) const {
	boten::Sleepling s;
	Vector3 v;
	haal(id, s, v);
	return t >= 1.0 ? s.stand * s.hek + s.plek : stand_op(id, t) * s.hek;
}

double VletSpel::Binnen::Slepen::af(int achterste, const Vector3& oog) const {
	constexpr double GOOI = 9.0, LANGS = 24.0;      // m: zo ver gooi je een lijn, en zo ver mag het eind van de sleep dan weg zijn
	const auto ver = [&](int id) { const Vector3 p = haakpunt(id, 1.0); return std::hypot(p.x - oog.x, p.z - oog.z); };
	double beste = ver(achterste);
	if (beste > LANGS) return 1e9;
	for (int n = 0, id = achter_wie(achterste); id >= 0 && n < KETEN; n++, id = achter_wie(id)) beste = minf(beste, ver(id));
	return beste < GOOI ? beste : 1e9;
}

int VletSpel::Binnen::Slepen::zoek(int id, bool ook_liggers, bool tik) const {
	const Motorplek* m = id >= MOTOR && id < VRIJ ? &b.motorboten[static_cast<size_t>(id - MOTOR)] : nullptr;
	if ((m ? m->weg || m->volgt : b.helling->droog()) || b.bezig()) return -1;
	const int eind = staart(id);
	const bool stil = !m && !ook_liggers;      // onder zeil bieden we vanzelf alleen een lege boot aan: andere zeilers kom je de hele tijd tegen
	const Vector3 p = haakpunt(eind, 1.0);
	int beste = -1;
	double ver = 1e9;
	const auto kijk = [&](int wie, double voorkeur, int kant = 0) {
		boten::Sleepling s;
		Vector3 v;
		if (tik && ((eind != id && wie >= MOTOR && wie < VRIJ) || (id == gaf_wie && gaf_aan >= 0 && kop(wie) == gaf_aan))) return;      // met een sleep neem je niet per ongeluk een motorboot mee
		if (!mag(eind, wie) || zeilt(wie) || !haal(wie + kant, s, v, true) || (!ook_liggers && ligt_thuis(wie)) || (!leeg(wie) && (kant != 0) != aan_achter(wie))) return;      // aan het eind waar zijn eigen sleep niet hangt
		const Vector3 oog = s.stand * s.boeg + s.plek;
		const double d = std::hypot(oog.x - p.x, oog.z - p.z);      // wat het dichtst bij het eind ligt komt eerst, dan blijft het een nette rij
		if (!(wie >= VRIJ && wie < LIGGER && d < ROEP_VER) && af(eind, oog) > 1e8) return;
		if (d - voorkeur >= ver) return;
		ver = d - voorkeur;
		beste = wie + kant;
	};
	kijk(EIGEN, b.vast == 0 && eind == id ? 4.0 : 0.0);      // je eigen boot gaat voor als hij ongeveer even dichtbij is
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
	const auto kijk = [&](int wie) {
		boten::Sleepling q;
		const int voorste = kop(wie);
		if (!leeg(wie) || !haal(wie, q, v) || !mag(wie, id) || zeilt(wie)) return;
		if (!ook_liggers && (voorste < MOTOR || voorste >= VRIJ || (b.motorboten[static_cast<size_t>(voorste - MOTOR)].boot->vast && ligt_thuis(voorste)))) return;
		if (wie >= VRIJ && wie < SPELER && voorste == wie && !(wie >= LIGGER && drijft(wie - LIGGER))) return;      // een rondvaarder, of een boot die gewoon in zijn box ligt
		const double d = af(wie, oog);
		if (d >= ver || d > 1e8) return;
		ver = d;
		beste = wie;
	};
	if (id != EIGEN) kijk(EIGEN);
	for (size_t i = 0; i < b.motorboten.size(); i++) kijk(MOTOR + static_cast<int>(i));
	for (size_t i = 0; i < b.vrij->boten.size(); i++) kijk(VRIJ + static_cast<int>(i));
	for (int i = 0; b.ligplaatsen->kan() && i < b.ligplaatsen->aantal(); i++) kijk(LIGGER + i);
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen) if (a.er) kijk(SPELER + a.id);
	return beste;
}

VletSpel::Binnen::Slepen::Keus VletSpel::Binnen::Slepen::kies(int id, bool ook_liggers, bool tik) const {
	const int na = zoek(id, ook_liggers, tik);
	int voor = tik && !leeg(id) ? -1 : zoek_sleper(id, ook_liggers);      // met een sleep achter je ga je zelf alleen uit het keuzewiel ergens achter hangen
	if (tik && voor >= 0 && id == gaf_wie && gaf_aan >= 0 && kop(voor) == gaf_aan) voor = -1;
	boten::Sleepling s, q;
	Vector3 v;
	const auto ver = [&](int achterste, int wie) { return haal(wie, s, v, true) ? af(achterste, s.stand * s.boeg + s.plek) : 1e9; };
	const bool eigen = na == EIGEN && b.vast == 0;      // die gaat voor
	if (voor >= 0 && !eigen && (na < 0 || ver(voor, id) < ver(staart(id), na))) return {voor, id};
	return {na >= 0 ? id : -1, na};
}

VletSpel::Binnen::Slepen::Tik VletSpel::Binnen::Slepen::tik(int id) const {
	if (rust(id)) return {};
	if (const int daar = zoek_overnemer(id); daar >= 0) return {Tik::GEEF, {daar, id}};
	if (leeg(id) && achter_wie(id) < 0) {
		if (const int langs = b.langszij->zoek(id); langs >= 0) {
			const int schip = erachter(langs);      // trekt die al aan een schip, dan wil je meetrekken en niet aan de sleepboot vast
			boten::Sleepling s;
			Vector3 v;
			if (schip >= MOTOR && schip < VRIJ && mag(id, schip) && haal(kind(langs), s, v, true) && af(id, s.stand * s.boeg + s.plek) < 1e8) return {Tik::HAAK, {id, kind(langs)}, true};
			return {Tik::LANGS, {id, langs}};
		}
	}
	if (const Keus k = kies(id, false, true); k.id >= 0) return {Tik::HAAK, k};
	if (const Keus k = kies(id, true, true); k.id >= 0) return {Tik::HAAK, k, false, true};
	return {};
}

}  // namespace vletspel
