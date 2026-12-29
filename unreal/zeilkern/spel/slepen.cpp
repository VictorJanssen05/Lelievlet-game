// Welke boot achter welke hangt: aanhaken, losgooien, en wat elke lijn trekt. Uitleg staat in slepen.h.
#include "slepen.h"

#include "helling.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "vrij.h"

namespace vletspel {

namespace {
const char* const NIETS = "Geen boot dichtbij. Vaar er vlak voor of vlak achter";
constexpr double ROEP_S = 40.0;                       // zo lang wacht een vlet met gestreken zeilen op je
constexpr double UITGEDREVEN = 0.15;                         // m/s: dan is een losgegooide boot uitgedreven
/// Weerstand van een vlet met de zeilen neer: huid en golven. Alleen voor wie een ander sleept bij samen zeilen; anders rekent de boot zelf.
double weerstand(double v) { return 0.5 * 1000.0 * 0.0089 * 8.0 * v * v + 260.0 * std::pow(v / 2.71, 4.5); }
}

int VletSpel::Binnen::Slepen::achter_wie(int id) const {
	for (size_t i = 0; i < b.motorboten.size(); i++) if (b.motorboten[i].sleep.plek(id) >= 0) return static_cast<int>(i);
	for (const auto& [sleper, s] : zeilers) if (s.plek(id) >= 0) return sleper;
	return -1;
}

int VletSpel::Binnen::Slepen::voor(int id) const {
	if (id < SPELER) return achter_wie(id);
	for (const Samen::Ander& a : b.samen->anderen) if (a.er && a.id == id - SPELER) return b.samen->van_net(a.nu.sleper);
	return -1;
}

/// Een zeilboot sleept aan het oog op zijn achterdek. Zo rekbaar en met zoveel slip als bij de Baldur; een aanname.
boten::Sleep& VletSpel::Binnen::Slepen::lijnen(int sleper) const {
	if (sleper < ZEIL) return b.motorboten[static_cast<size_t>(sleper)].sleep;
	boten::Sleep& s = zeilers[sleper];
	boten::Sleepling q;
	Vector3 v;
	haal(nummer(sleper), q, v);
	s.beting = q.hek;
	s.hek_x = q.hek.x - 0.1;
	s.ea = 2.0e4;
	s.slip = 900.0;
	return s;
}

std::vector<int> VletSpel::Binnen::Slepen::slepers() const {
	std::vector<int> uit;
	for (size_t i = 0; i < b.motorboten.size(); i++) uit.push_back(static_cast<int>(i));
	uit.push_back(ZEIL);
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen) if (a.er) uit.push_back(ZEIL + a.id);
	for (const auto& [sleper, s] : zeilers) if (std::find(uit.begin(), uit.end(), sleper) == uit.end()) uit.push_back(sleper);
	return uit;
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
		if (b.motorboten[static_cast<size_t>(id - MOTOR)].volgt) return;      // dat doet wie hem uitrekent
		boten::Motorboot& m = *b.motorboten[static_cast<size_t>(id - MOTOR)].boot;
		if (boten::Wachtschip* w = m.wachtschip()) w->trossen.zet_alle(false);
		m.vast = false;
		m.drijft = true;
	}
}

std::string VletSpel::Binnen::Slepen::haak(int motor, int id) {
	boten::Sleep& sleep = lijnen(motor);
	boten::Sleepling s, trekker;
	Vector3 v, was;
	const bool om = id >= ACHTER, er = haal(id, s, v);
	id %= ACHTER;
	if (!mag(motor, id) || !er) return "Die boot kan niet aan de lijn";
	const size_t nr = sleep.links.size();
	haal(nummer(motor), trekker, was);
	if (nr > 0) {
		boten::Sleepling voor;
		haal(sleep.links[nr - 1].id, voor, was);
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
	if (id >= SPELER) {
		b.samen->gooi_naar(id - SPELER, motor);
		return wie + " krijgt je lijn. Vaar rustig weg";
	}
	maak_los(id);
	sleep.haak(id, p.distance_to(oog));
	if (id >= MOTOR && id < VRIJ) andersom = (andersom & ~(1u << id)) | (om ? 1u << id : 0u);
	if (id == EIGEN) b.sleper = motor;
	else b.samen->vraag_lijn(id, motor, om);
	if (id == MOTOR + b.aan_stuur) return "Je hangt achter de " + kale_naam(motor);
	return wie + (om ? " hangt met de achterkant aan de lijn" : " hangt aan de lijn") + (motor == ZEIL ? ". Vaar rustig weg" : ". Geef rustig gas");
}

std::string VletSpel::Binnen::Slepen::los(int motor) {
	const auto& links = lijnen(motor).links;
	if (!links.empty()) laat_los(links[0].id);
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen) if (a.er && b.samen->van_net(a.nu.sleper) == motor) b.samen->gooi_naar(a.id, -1);
	return "Sleep losgegooid";
}

bool VletSpel::Binnen::Slepen::leeg(int motor) const { return sleept(motor).empty(); }

std::string VletSpel::Binnen::Slepen::wissel(int motor, bool ook_liggers) {
	const Motorplek& m = b.motorboten[static_cast<size_t>(motor)];
	if (!leeg(motor)) return los(motor);
	if (achter_wie(MOTOR + motor) >= 0) return los_van(motor);
	if (const Keus k = kies(motor, ook_liggers); k.id >= 0) return m.boot->vast && motor == b.aan_stuur ? "Vaar eerst weg" : haak(k.motor, k.id);
	if (const Keus k = kies(motor, true); k.id >= 0) return m.boot->vast ? "Vaar eerst weg" : haak(k.motor, k.id);
	return NIETS;
}

/// Deze motorboot hangt zelf aan een lijn: gooi die los.
std::string VletSpel::Binnen::Slepen::los_van(int motor) {
	const std::string wie = kale_naam(achter_wie(MOTOR + motor));
	laat_los(MOTOR + motor);
	return "Los van de " + wie;
}

void VletSpel::Binnen::Slepen::laat_los(int id) {
	const int motor = achter_wie(id);
	if (motor < 0) return;
	kort_in(motor, static_cast<size_t>(lijnen(motor).plek(id)));
	if (b.sleper < 0 || achter_wie(EIGEN) >= 0) return;
	b.sleper = -1;
	b.vlet.trek = Variant::lijst({});
	b.invoer["free_helm"] = false;
}

void VletSpel::Binnen::Slepen::kort_in(int motor, size_t aantal) {
	auto& links = lijnen(motor).links;
	for (size_t i = aantal; i < links.size(); i++) {
		if (links[i].id == EIGEN) continue;
		if (b.samen->reken_ik(nummer(motor)) || b.samen->reken_ik(links[i].id)) b.samen->vraag_lijn(links[i].id, -1, false);
		break;      // de server gooit ook los wat daarachter hangt
	}
	if (aantal < links.size()) links.resize(aantal);
}

void VletSpel::Binnen::Slepen::alleen_eigen() {
	for (Motorplek& m : b.motorboten) std::erase_if(m.sleep.links, [](const auto& l) { return l.id != EIGEN; });
	zeilers.clear();
	if (b.sleper >= ZEIL) b.sleper = -1, b.invoer["free_helm"] = false;
	schaduw.clear();
}

void VletSpel::Binnen::Slepen::alles_los() {
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		los(static_cast<int>(i));
		b.motorboten[i].boot->sleeplijn = Variant::lijst({});
		b.motorboten[i].boot->sleept = false;
	}
	los(ZEIL);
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
		else if (links.empty() && !leeg(motor)) zeg = los(motor);
		else if (links.empty()) zeg = NIETS;
		else {
			zeg = "Je gooide " + naam(links.back().id) + " los";
			laat_los(links.back().id);
		}
	} else if (b.te_voet) zeg = "Slepen begint in een boot";
	else if (b.sleper >= 0 && hulp.doet != Hulp::SLEEPT) {
		laat_los(EIGEN);
		zeg = "Sleep losgegooid";
	} else if (const Keus k = hulp.doet == Hulp::WEG || hulp.doet == Hulp::GAAT || !leeg(ZEIL) ? kies(ZEIL, false) : Keus(); k.id >= 0) zeg = haak(k.motor, k.id);
	else if (!leeg(ZEIL)) wiel(2);
	else zeg = roep_hulp();
}

/// Uit het keuzewiel van je zeilboot: 1 wat er het dichtst bij ligt aan een lijn, ook als het vastligt; 2 de sleep los, de laatste eerst.
void VletSpel::Binnen::Slepen::wiel(int wat) {
	std::string& zeg = b.meters.bericht;
	if (b.te_voet || b.aan_stuur >= 0) return;
	const auto& links = lijnen(ZEIL).links;
	if (wat == 1) {
		const Keus k = kies(ZEIL, true);
		zeg = k.id >= 0 ? haak(k.motor, k.id) : NIETS;
	} else if (links.empty()) zeg = los(ZEIL);
	else {
		zeg = "Je gooide " + naam(links.back().id) + " los";
		laat_los(links.back().id);
	}
}

/// Een rekenstap van alle lijnen achter deze sleper. Bij samen zeilen rekenen we alleen aan wat van ons is.
void VletSpel::Binnen::Slepen::trek_lijn(int motor) {
	boten::Sleep& sleep = lijnen(motor);
	auto& links = sleep.links;
	const bool sleper = b.samen->reken_ik(nummer(motor));
	boten::Sleepling trekker;
	Vector3 hard;
	size_t tot = 0;      // zover gaat het ons aan
	for (size_t i = 0; i < links.size(); i++) if (sleper || b.samen->reken_ik(links[i].id)) tot = i + 1;
	for (size_t i = tot; i < links.size(); i++) links[i].f = 0.0;
	if (!haal(nummer(motor), trekker, hard)) kort_in(motor, tot = 0);
	std::vector<boten::Sleepling> rij;
	for (size_t i = 0; i < tot; i++) {
		const int id = links[i].id;
		const bool ik = b.samen->reken_ik(id);
		if (ik && id >= LIGGER && zwervers.count(id - LIGGER) == 0 && b.ligplaatsen->te_zien(id - LIGGER)) maak_los(id);      // overgenomen van een ander
		boten::Sleepling s;
		Vector3 v;
		if (!haal(id, s, v)) {
			kort_in(motor, tot = i);
			break;
		}
		if (!ik && sleper && id < VRIJ) zet_schaduw(id, s, v);
		if (!sleper && id != EIGEN) {      // aan die lijn rekent wie de sleper vaart: hier breekt hij nooit
			const Vector3 p = i == 0 ? trekker.stand * sleep.beting + trekker.plek : rij[i - 1].stand * rij[i - 1].hek + rij[i - 1].plek;
			links[i].lang = maxf(links[i].lang, p.distance_to(s.stand * s.boeg + s.plek));
		}
		rij.push_back(s);
	}
	if (tot > 0) {
		const auto trekt = [&](int id, const Vector3& oog, const Vector3& f) {
			if (!b.samen->reken_ik(id)) {
				if (id < VRIJ && sleper) duw_schaduw(id, f);
			} else if (!sleper && id != EIGEN) return;
			else if (id == EIGEN) b.vlet.trek.append(Variant::lijst({oog, f}));
			else if (id < VRIJ) b.motorboten[static_cast<size_t>(id - MOTOR)].boot->sleeplijn.append(Variant::lijst({oog, f}));
			else (id < LIGGER ? b.vrij->boten[static_cast<size_t>(id - VRIJ)].schipper.boot : zwervers.at(id - LIGGER).boot).duw(Vector2(f.x, f.z), oog.x);
		};
		const std::vector<boten::Sleep::Link> alles = links;
		links.resize(tot);
		std::vector<boten::Sleep::Kracht> k;
		const Vector3 f = sleep.stap(trekker.stand, trekker.plek, rij, k, STAP);
		if (sleper) trekt(nummer(motor), sleep.beting, f);
		for (size_t i = 0; i < k.size(); i++) {
			trekt(links[i].id, rij[i].boeg, k[i].boeg);
			if (i + 1 < k.size()) trekt(links[i].id, rij[i].hek, k[i].hek);
		}
		for (size_t i = 0; !sleper && i < links.size(); i++) {      // vaar je zelf aan de lijn van een ander
			const int id = links[i].id;
			if (id < MOTOR || id >= VRIJ || !b.samen->reken_ik(id)) continue;
			const Vector3 kracht = b.samen->trekt_aan(id - MOTOR, motor);
			links[i].f = kracht.length();
			b.motorboten[static_cast<size_t>(id - MOTOR)].boot->sleeplijn.append(Variant::lijst({rij[i].boeg, kracht}));
		}
		if (const size_t heel = links.size(); heel < tot) {
			links = alles;
			kort_in(motor, heel);
		} else links.insert(links.end(), alles.begin() + static_cast<std::ptrdiff_t>(tot), alles.end());
	}
	if (!sleper || motor >= ZEIL) return;
	boten::Motorboot& m = *b.motorboten[static_cast<size_t>(motor)].boot;
	m.sleept = !links.empty() && !m.vast;
}

void VletSpel::Binnen::Slepen::trek() {
	if (b.sleper >= 0 && b.vast != 0) laat_los(EIGEN);      // hij is aan de kant vastgemaakt
	const int was = b.sleper;
	if (was >= 0) b.vlet.trek = Variant::lijst({});
	std::erase_if(schaduw, [&](const auto& q) { return b.samen->reken_ik(q.first) || achter_wie(q.first) < 0; });
	for (Motorplek& m : b.motorboten) m.boot->sleeplijn = Variant::lijst({});
	for (const int s : slepers()) trek_lijn(s);
	b.sleper = achter_wie(EIGEN);
	if (b.sleper >= 0) b.invoer["free_helm"] = b.aan_stuur >= 0 || b.te_voet;      // niemand aan het roer: hij kan gaan slingeren
	else if (was >= 0) b.invoer["free_helm"] = false;
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		boten::Motorboot& m = *b.motorboten[i].boot;
		if (b.motorboten[i].volgt || !b.samen->reken_ik(MOTOR + static_cast<int>(i))) {
			m.drijft = false;
			continue;
		}
		if (achter_wie(MOTOR + static_cast<int>(i)) >= 0) {
			if (m.vast) maak_los(MOTOR + static_cast<int>(i));
			m.drijft = true;
		} else if (m.drijft && m.vaart() < UITGEDREVEN) m.drijft = false;
	}
	// samen zeilen: de vlet van een ander achter jouw motorboot rekent hij zelf uit; hier voel je alleen wat hij tegenhoudt
	if (!b.samen->doet_mee()) return;
	for (const Samen::Ander& a : b.samen->anderen) {
		const int achter = a.er ? b.samen->van_net(a.nu.sleper) : -1;
		if (achter < 0 || (achter != b.aan_stuur && achter != ZEIL)) continue;
		const Vector3 v = achter == ZEIL ? b.vlet.get_world_velocity() : b.motorboten[static_cast<size_t>(achter)].boot->snelheid();
		const double hard = std::hypot(v.x, v.z);
		if (hard < 0.05) continue;
		if (achter == ZEIL) {
			b.vlet.trek.append(Variant::lijst({b.hek_oog, Vector3(v.x, 0.0, v.z) * (-weerstand(minf(hard, 4.0)) / hard)}));
			continue;
		}
		Motorplek& m = b.motorboten[static_cast<size_t>(achter)];
		if (m.boot->vast) continue;
		m.boot->sleept = true;
		m.boot->sleeplijn.append(Variant::lijst({m.sleep.beting, Vector3(v.x, 0.0, v.z) * (-weerstand(minf(hard, 4.0)) / hard)}));
	}
}

}  // namespace vletspel
