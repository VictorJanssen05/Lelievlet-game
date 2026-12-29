// Welke boot achter welke hangt: aanhaken, losgooien, en wat elke lijn trekt. Uitleg staat in slepen.h.
#include "slepen.h"

#include "helling.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "vrij.h"

namespace vletspel {

namespace {
constexpr double ROEP_S = 40.0;                       // zo lang wacht een vlet met gestreken zeilen op je
constexpr double LAAT_GAAN = 2.0;                            // s na de laatste duw: wie een zware boot duwt krijgt hem anders nooit op gang
constexpr double UITGEDREVEN = 0.15;                         // m/s: dan is een losgegooide boot uitgedreven
/// Weerstand van een vlet met de zeilen neer: huid en golven. Alleen voor wie een ander sleept bij samen zeilen; anders rekent de boot zelf.
double weerstand(double v) { return 0.5 * 1000.0 * 0.0089 * 8.0 * v * v + 260.0 * std::pow(v / 2.71, 4.5); }
}

int VletSpel::Binnen::Slepen::achter_wie(int id) const {
	for (size_t i = 0; i < b.motorboten.size(); i++) if (b.motorboten[i].sleep.plek(id) >= 0) return static_cast<int>(i);
	return -1;
}

void VletSpel::Binnen::Slepen::maak_los(int id) {
	if (id == EIGEN) {
		b.vast = 0;
		b.landvasten.clear();
		b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	} else if (id >= LIGGER) {
		const int nr = id - LIGGER;
		if (zwervers.count(nr) > 0) return;
		const BootStand s = b.ligplaatsen->stand_nu(nr);
		Zwerver z;
		z.boot.rekenstap = STAP;
		z.boot.gestreken = true;
		z.boot.mensen = 0;
		if (const Variant& maten = b.ligplaatsen->tuig_van(nr).maten; maten.has("massa")) z.boot.romp_kg = getal(maten["massa"]["casco_kg"]) + getal(maten["massa"]["tuigage_kg"]);
		z.boot.leg(s.plek.x, s.plek.y, GD_PI * 0.5 - s.yaw);
		z.boot.hoogte = s.hoogte;
		z.vorig = z.nieuw = s;
		zwervers.emplace(nr, z);
		b.ligplaatsen->drijf(nr, s);
	} else if (id < VRIJ) {
		boten::Motorboot& m = *b.motorboten[static_cast<size_t>(id - MOTOR)].boot;
		if (boten::Wachtschip* w = m.wachtschip()) w->trossen.zet_alle(false);
		m.vast = false;
		m.drijft = true;
	}
}

std::string VletSpel::Binnen::Slepen::haak(int motor, int id) {
	Motorplek& m = b.motorboten[static_cast<size_t>(motor)];
	boten::Sleepling s;
	Vector3 v;
	const bool om = id >= ACHTER, er = haal(id, s, v);
	id %= ACHTER;
	if (!mag(motor, id) || !er) return "Die boot kan niet aan de lijn";
	const size_t nr = m.sleep.links.size();
	Vector3 was = m.boot->snelheid();
	if (nr > 0) {
		boten::Sleepling voor;
		haal(m.sleep.links[nr - 1].id, voor, was);
	}
	const Vector3 p = haakpunt(motor, nr, 1.0), oog = s.stand * s.boeg + s.plek;
	Vector3 dv = was - v;
	dv.y = 0.0;
	const bool zeilt = id >= VRIJ && id < LIGGER;
	std::string wie = naam(id);
	wie[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(wie[0])));
	if (!boten::Sleep::kan(p, oog, dv)) {
		if (!zeilt) return boten::Sleep::kan(p, oog, Vector3()) ? "Vaar eerst langzamer" : wie + " ligt te ver weg. Vaar er vlak voor";
		b.vrij->boten[static_cast<size_t>(id - VRIJ)].strijkt = ROEP_S;
		return wie + " strijkt de zeilen. Vaar er langzaam vlak voor";
	}
	maak_los(id);
	m.sleep.haak(id, p.distance_to(oog));
	if (id >= MOTOR && id < VRIJ) andersom = (andersom & ~(1u << id)) | (om ? 1u << id : 0u);
	if (id == EIGEN) b.sleper = motor;
	if (id == MOTOR + b.aan_stuur) return "Je hangt achter de " + m.naam;
	return wie + (om ? " hangt met de achterkant aan de lijn" : " hangt aan de lijn") + ". Geef rustig gas";
}

std::string VletSpel::Binnen::Slepen::los(int motor) {
	const auto& links = b.motorboten[static_cast<size_t>(motor)].sleep.links;
	if (!links.empty()) laat_los(links[0].id);
	return "Sleep losgegooid";
}

std::string VletSpel::Binnen::Slepen::wissel(int motor, bool ook_liggers) {
	const Motorplek& m = b.motorboten[static_cast<size_t>(motor)];
	if (!m.sleep.links.empty()) return los(motor);
	if (achter_wie(MOTOR + motor) >= 0) return los_van(motor);
	if (const Keus k = kies(motor, ook_liggers); k.id >= 0) return m.boot->vast && motor == b.aan_stuur ? "Vaar eerst weg" : haak(k.motor, k.id);
	if (const Keus k = kies(motor, true); k.id >= 0) return m.boot->vast ? "Vaar eerst weg" : haak(k.motor, k.id);
	return niets();
}

std::string VletSpel::Binnen::Slepen::niets() const {
	return b.samen->doet_mee() ? "Bij samen zeilen kun je alleen je eigen zeilboot slepen" : "Geen boot dichtbij. Vaar er vlak voor of vlak achter";
}

/// Deze motorboot hangt zelf aan een lijn: gooi die los.
std::string VletSpel::Binnen::Slepen::los_van(int motor) {
	const std::string wie = b.motorboten[static_cast<size_t>(achter_wie(MOTOR + motor))].naam;
	laat_los(MOTOR + motor);
	return "Los van de " + wie;
}

void VletSpel::Binnen::Slepen::laat_los(int id) {
	const int motor = achter_wie(id);
	if (motor < 0) return;
	b.motorboten[static_cast<size_t>(motor)].sleep.los(id);
	if (b.sleper < 0 || achter_wie(EIGEN) >= 0) return;
	b.sleper = -1;
	b.vlet.trek = Variant::lijst({});
	b.invoer["free_helm"] = false;
}

void VletSpel::Binnen::Slepen::alles_los() {
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		los(static_cast<int>(i));
		b.motorboten[i].boot->sleeplijn = Variant::lijst({});
		b.motorboten[i].boot->sleept = false;
	}
	stop_hulp();
}

void VletSpel::Binnen::Slepen::vergeet() {
	alles_los();
	for (const auto& [nr, z] : zwervers) b.ligplaatsen->lig_stil(nr);
	zwervers.clear();
}

void VletSpel::Binnen::Slepen::bedien() {
	std::string& zeg = b.meters.bericht;
	int motor = b.aan_stuur;
	if (motor < 0 && b.te_voet) {
		const Motorplek* m = b.schip();
		if (m && m->dek->aan_boord) motor = static_cast<int>(m - b.motorboten.data());
	}
	if (motor >= 0) {
		const auto& links = b.motorboten[static_cast<size_t>(motor)].sleep.links;
		if (achter_wie(MOTOR + motor) >= 0) zeg = los_van(motor);
		else if (const Keus k = kies(motor, true); k.id >= 0) zeg = haak(k.motor, k.id);
		else if (links.empty()) zeg = niets();
		else {
			zeg = "Je gooide " + naam(links.back().id) + " los";
			laat_los(links.back().id);
		}
	} else if (b.te_voet) zeg = "Slepen begint in een boot";
	else if (b.sleper >= 0 && hulp.doet != Hulp::SLEEPT) {
		laat_los(EIGEN);
		zeg = "Sleep losgegooid";
	} else if (const int m = hulp.doet == Hulp::WEG || hulp.doet == Hulp::GAAT ? zoek_sleper(EIGEN, false) : -1; m >= 0) zeg = haak(m, EIGEN);
	else zeg = roep_hulp();
}

void VletSpel::Binnen::Slepen::trek() {
	if (b.samen->doet_mee()) for (Motorplek& m : b.motorboten) {      // begonnen met samen zeilen: alleen je eigen boot mag blijven hangen
		for (const auto& l : m.sleep.links) if (l.id != EIGEN) {
			laat_los(l.id);
			break;
		}
	}
	if (b.sleper >= 0 && b.vast != 0) laat_los(EIGEN);      // hij is aan de kant vastgemaakt
	const int was = b.sleper;
	if (was >= 0) b.vlet.trek = Variant::lijst({});
	for (Motorplek& m : b.motorboten) m.boot->sleeplijn = Variant::lijst({});
	const auto trekt = [&](int id, const Vector3& oog, const Vector3& f) {
		if (id == EIGEN) b.vlet.trek.append(Variant::lijst({oog, f}));
		else if (id < VRIJ) b.motorboten[static_cast<size_t>(id - MOTOR)].boot->sleeplijn.append(Variant::lijst({oog, f}));
		else (id < LIGGER ? b.vrij->boten[static_cast<size_t>(id - VRIJ)].schipper.boot : zwervers.at(id - LIGGER).boot).duw(Vector2(f.x, f.z), oog.x);
	};
	for (Motorplek& m : b.motorboten) {
		std::vector<boten::Sleepling> rij;
		for (size_t i = 0; i < m.sleep.links.size(); i++) {
			boten::Sleepling s;
			Vector3 v;
			if (!haal(m.sleep.links[i].id, s, v)) m.sleep.links.resize(i);
			else rij.push_back(s);
		}
		if (m.weg) m.sleep.links.clear();
		if (!m.sleep.links.empty()) {
			std::vector<boten::Sleep::Kracht> k;
			const Vector3 f = m.sleep.stap(m.boot->houding(), m.boot->plek(), rij, k, STAP);
			trekt(MOTOR + static_cast<int>(&m - b.motorboten.data()), m.sleep.beting, f);
			for (size_t i = 0; i < k.size(); i++) {
				trekt(m.sleep.links[i].id, rij[i].boeg, k[i].boeg);
				if (i + 1 < k.size()) trekt(m.sleep.links[i].id, rij[i].hek, k[i].hek);
			}
		}
		m.boot->sleept = !m.sleep.links.empty() && !m.boot->vast;
	}
	b.sleper = achter_wie(EIGEN);
	if (b.sleper >= 0) b.invoer["free_helm"] = b.aan_stuur >= 0 || b.te_voet;      // niemand aan het roer: hij kan gaan slingeren
	else if (was >= 0) b.invoer["free_helm"] = false;
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		boten::Motorboot& m = *b.motorboten[i].boot;
		if (achter_wie(MOTOR + static_cast<int>(i)) >= 0) {
			if (m.vast) maak_los(MOTOR + static_cast<int>(i));
			m.drijft = true;
		} else if (m.drijft && m.vaart() < UITGEDREVEN && m.raak_s() > LAAT_GAAN) m.drijft = false;
	}
	// samen zeilen: de vlet van een ander achter jouw motorboot rekent hij zelf uit; hier voel je alleen wat hij tegenhoudt
	if (b.aan_stuur < 0 || !b.samen->doet_mee()) return;
	Motorplek& m = b.motorboten[static_cast<size_t>(b.aan_stuur)];
	for (const Samen::Ander& a : b.samen->anderen) {
		const Vector3 v = m.boot->snelheid();
		const double hard = std::hypot(v.x, v.z);
		if (!a.er || a.nu.sleper != b.aan_stuur || hard < 0.05 || m.boot->vast) continue;
		m.boot->sleept = true;
		m.boot->sleeplijn.append(Variant::lijst({m.sleep.beting, Vector3(v.x, 0.0, v.z) * (-weerstand(minf(hard, 4.0)) / hard)}));
	}
}

}  // namespace vletspel
