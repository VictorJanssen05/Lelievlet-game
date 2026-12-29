// Welke boot achter welke hangt: aanhaken, losgooien, en wat elke lijn trekt. Uitleg staat in slepen.h.
#include "helling.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "vrij.h"

namespace vletspel {

namespace {
const char* const NIETS = "Geen boot dichtbij. Vaar er vlak voor of vlak achter";
constexpr double ROEP_S = 40.0;                       // zo lang wacht een vlet met gestreken zeilen op je
constexpr double LAAT_GAAN = 2.0;                     // s na de laatste duw: wie een zware boot duwt krijgt hem anders nooit op gang
constexpr double KLEM_S = 4.0, KLEM_N = 500.0, KLEM_V = 0.3, OVERHEEN_S = 3.0;      // s, N en m/s: zo zit een boot klem achter een paal, en s dat zijn lijn eroverheen hangt
constexpr double NET_DEMP = 0.9;                      // van kritisch
constexpr double NET_VEER = 3.0;                      // (rad/s)2: een lichte boot die een ander uitrekent hangt aan een rekbaarder lijn, anders gaat hij door de vertraging slingeren
constexpr double UITGEDREVEN = 0.15;                  // m/s: dan is een losgegooide boot uitgedreven
constexpr double ZEIL_EA = 6.0e4, ZEIL_SLIP = 900.0;      // N: de lijn achter een zeilboot, en de voorste houdt niet meer dan de slag om de klamp; een aanname
}

// ------------------------------------------------------------------ de ketting

boten::Sleep& VletSpel::Binnen::Slepen::lijn(int id) const {
	if (id >= MOTOR && id < VRIJ) return b.motorboten[static_cast<size_t>(id - MOTOR)].sleep;
	boten::Sleep& s = zeilers[id];
	s.palen = &b.palen;
	return s;
}

int VletSpel::Binnen::Slepen::achter_wie(int id) const {
	id %= ACHTER;
	for (size_t i = 0; i < b.motorboten.size(); i++) if (b.motorboten[i].sleep.plek(id) >= 0) return MOTOR + static_cast<int>(i);
	for (const auto& [voor, s] : zeilers) if (s.plek(id) >= 0) return voor;
	return -1;
}

int VletSpel::Binnen::Slepen::erachter(int id) const {
	if (id >= MOTOR && id < VRIJ) {
		const auto& l = b.motorboten[static_cast<size_t>(id - MOTOR)].sleep.links;
		return l.empty() ? -1 : l[0].id;
	}
	const auto i = zeilers.find(id);
	return i == zeilers.end() || i->second.links.empty() ? -1 : i->second.links[0].id;
}

int VletSpel::Binnen::Slepen::kop(int id) const {
	for (int n = 0, voor = achter_wie(id); voor >= 0 && n < 100; n++, voor = achter_wie(id)) id = voor;
	return id;
}

int VletSpel::Binnen::Slepen::staart(int id) const {
	for (int n = 0, na = erachter(id); na >= 0 && n < 100; n++, na = erachter(id)) id = na;
	return id;
}

int VletSpel::Binnen::Slepen::telt(int id) const {
	int n = 1;
	for (int na = erachter(id); na >= 0 && n < 100; na = erachter(na)) n++;
	return n;
}

void VletSpel::Binnen::Slepen::koppel(int voor, int id, bool andersom_, double afstand) {
	lijn(voor).haak(id, afstand);
	if (id >= MOTOR && id < VRIJ) andersom = (andersom & ~(1u << id)) | (andersom_ ? 1u << id : 0u);
	if (id == EIGEN) b.sleper = voor;
}

void VletSpel::Binnen::Slepen::ontkoppel(int id) {
	const int voor = achter_wie(id);
	if (voor < 0) return;
	lijn(voor).los(id);
	schaduw.erase(id);
	klem.erase(id);
	if (id != EIGEN) return;
	b.sleper = -1;
	b.vlet.trek = Variant::lijst({});
	b.invoer["free_helm"] = false;
}

void VletSpel::Binnen::Slepen::laat_los(int id) {
	if (achter_wie(id) < 0) return;
	ontkoppel(id);
	b.samen->vraag_lijn(id, -1, false);
}

// ------------------------------------------------------------------ vast en los

void VletSpel::Binnen::Slepen::maak_los(int id) {
	if (id == EIGEN) {
		b.vast = 0;
		b.landvasten.clear();
		b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	} else if (id >= SPELER) return;      // dat doet hij zelf
	else if (id >= LIGGER) {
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

std::string VletSpel::Binnen::Slepen::haak(int voor, int id) {
	const int achterste = staart(voor);
	boten::Sleepling s, trekker;
	Vector3 v, was;
	const bool om = id >= ACHTER, er = haal(id, s, v) && haal(achterste, trekker, was);
	id %= ACHTER;
	std::string wie = naam(id);
	wie[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(wie[0])));
	if (zeilt(id) || zeilt(achterste)) return naam(zeilt(id) ? id : achterste).substr(3) + " is aan het zeilen";
	if (!er || !mag(achterste, id)) return "Die boot kan niet aan de lijn";
	const Vector3 oog = s.stand * s.boeg + s.plek;
	Vector3 dv = was - v;
	dv.y = 0.0;
	const bool dichtbij = af(achterste, oog) < 1e8;
	if (!dichtbij || !boten::Sleep::kan(oog, oog, dv)) {
		if (id < VRIJ || id >= LIGGER) return dichtbij ? "Vaar eerst langzamer" : wie + " ligt te ver weg. Vaar er vlak voor";
		b.vrij->boten[static_cast<size_t>(id - VRIJ)].strijkt = ROEP_S;
		return wie + " strijkt de zeilen. Vaar er langzaam vlak voor";
	}
	maak_los(id);
	koppel(achterste, id, om, haakpunt(achterste, 1.0).distance_to(oog));
	b.samen->vraag_lijn(id, achterste, om);
	const std::string achter_ = achterste == voor ? "" : " achter " + naam(achterste);
	if (id == MOTOR + b.aan_stuur || (id == EIGEN && !b.te_voet && b.aan_stuur < 0)) return "Je hangt achter " + naam(achterste);
	return wie + (om ? " hangt met de achterkant aan de lijn" : achter_.empty() ? " hangt aan de lijn" : " hangt" + achter_) + (voor == EIGEN ? ". Vaar rustig weg" : ". Geef rustig gas");
}

std::string VletSpel::Binnen::Slepen::los(int id) {
	for (int n = 0, na = erachter(id); na >= 0 && n < KETEN; n++) {
		const int verder = erachter(na);
		laat_los(na);
		if (b.samen->iemand_in(na)) break;      // wat daarachter hangt is zijn sleep
		na = verder;
	}
	return "Sleep losgegooid";
}

std::string VletSpel::Binnen::Slepen::los_achterste(int id) {
	const int laatste = staart(id);
	if (laatste == id) return NIETS;
	laat_los(laatste);
	return "Je gooide " + naam(laatste) + " los";
}

/// Deze boot hangt zelf aan een lijn: gooi die los.
std::string VletSpel::Binnen::Slepen::los_van(int id) {
	const std::string wie = naam(achter_wie(id));
	laat_los(id);
	return "Los van " + wie;
}

std::string VletSpel::Binnen::Slepen::wissel(int motor, bool ook_liggers) {
	const int ik = MOTOR + motor;
	const Motorplek& m = b.motorboten[static_cast<size_t>(motor)];
	if (b.langszij->vast(ik) || (leeg(ik) && achter_wie(ik) < 0)) if (const std::string zin = b.langszij->wissel(motor); !zin.empty()) return zin;
	if (!leeg(ik)) return los(ik);
	if (achter_wie(ik) >= 0) return los_van(ik);
	if (const Keus k = kies(ik, ook_liggers); k.id >= 0) return m.boot->vast && motor == b.aan_stuur ? "Vaar eerst weg" : haak(k.voor, k.id);
	if (const Keus k = kies(ik, true); k.id >= 0) return m.boot->vast ? "Vaar eerst weg" : haak(k.voor, k.id);
	return NIETS;
}

void VletSpel::Binnen::Slepen::alles_los() {
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		if (b.samen->reken_ik(MOTOR + static_cast<int>(i))) los(MOTOR + static_cast<int>(i));
		b.motorboten[i].boot->sleeplijn = Variant::lijst({});
		b.motorboten[i].boot->sleept = false;
	}
	std::vector<int> wie;
	for (const auto& [voor, s] : zeilers) if (b.samen->reken_ik(voor)) wie.push_back(voor);
	for (const int id : wie) los(id);
	laat_los(EIGEN);
	b.langszij->vergeet(), stop_hulp();
}

void VletSpel::Binnen::Slepen::vergeet() {
	alles_los();
	for (const auto& [nr, z] : zwervers) b.ligplaatsen->lig_stil(nr);
	zwervers.clear();
}

// ------------------------------------------------------------------ natuurkunde

double VletSpel::Binnen::Slepen::kg(int id) const {
	constexpr double ZEILBOOT = 900.0;      // een vlet met tuig en bemanning
	double som = 0.0;
	for (int n = 0; id >= 0 && n < KETEN; n++, id = erachter(id)) som += id >= MOTOR && id < VRIJ ? b.motorboten[static_cast<size_t>(id - MOTOR)].kg : ZEILBOOT;
	return som;
}

void VletSpel::Binnen::Slepen::duw(int id, const Vector3& oog, const Vector3& f) {
	if (id == EIGEN) b.vlet.trek.append(Variant::lijst({oog, f}));
	else if (id < VRIJ) b.motorboten[static_cast<size_t>(id - MOTOR)].boot->sleeplijn.append(Variant::lijst({oog, f}));
	else if (id < LIGGER) b.vrij->boten[static_cast<size_t>(id - VRIJ)].schipper.boot.duw(Vector2(f.x, f.z), oog.x);
	else if (const auto z = zwervers.find(id - LIGGER); id < SPELER && z != zwervers.end()) z->second.boot.duw(Vector2(f.x, f.z), oog.x);
}

/// Midden in een sleep kan niemand een lijn vrij sturen die achter een paal haakt. Zit de boot zo een paar tellen klem, dan tilt de bemanning de lijn
/// over de paal heen. De voorste lijn blijft haken: daar stuurt de sleper zelf omheen.
void VletSpel::Binnen::Slepen::til_over(int id, const Vector3& v, boten::Sleep& nu) {
	boten::Sleep::Link& l = nu.links[0];
	double& t = klem[id];
	if (t >= 0.0) t = l.om.haakt() > 0 && l.f > KLEM_N && std::hypot(v.x, v.z) < KLEM_V ? t + STAP : 0.0;
	else t = minf(t + STAP, 0.0);
	if (t > KLEM_S) t = -OVERHEEN_S;
	if (t >= 0.0) return;
	l.om.vergeet();
	nu.palen = nullptr;
}

/// Een rekenstap van de lijn achter deze boot. Wie de voorste boot uitrekent, rekent de lijn uit; vaart een ander de achterste, dan stuurt hij hem
/// hoe hard het trekt. Rekent niemand de voorste uit (die ligt stil), dan doet de achterste het.
void VletSpel::Binnen::Slepen::trek_lijn(int voor) {
	const int id = erachter(voor);
	if (id < 0) return;
	boten::Sleep& sleep = lijn(voor);
	const bool hij = b.samen->reken_ik(id), ik = b.samen->reken_ik(voor) || (hij && b.samen->van_niemand(voor));
	if (hij && id >= LIGGER && zwervers.count(id - LIGGER) == 0 && b.ligplaatsen->te_zien(id - LIGGER)) maak_los(id);      // overgenomen van een ander
	boten::Sleep::Link& l = sleep.links[0];
	boten::Sleepling a, s;
	Vector3 va, v;
	if (!ik && !hij) {
		l.f = 0.0;
		if (haal(voor, a, va) && haal(id, s, v)) l.om.volg(sleep.palen, a.stand * a.hek + a.plek, s.stand * s.boeg + s.plek);      // voor het beeld
		return;
	}
	if (!haal(voor, a, va)) return ik ? laat_los(id) : void();
	if (!haal(id, s, v)) return hij ? laat_los(id) : void();
	if (!ik) {
		const Vector3 f = b.samen->trekt_aan(id);
		l.f = f.length();
		l.d = l.om.volg(sleep.palen, a.stand * a.hek + a.plek, s.stand * s.boeg + s.plek).lang;
		l.lang = maxf(l.lang, l.d);
		return duw(id, s.boeg, f);
	}
	if (!hij) zet_schaduw(id, s, v);
	boten::Sleep nu = sleep;
	const bool motor = voor >= MOTOR && voor < VRIJ;
	if (!motor) nu.ea = ZEIL_EA, nu.slip = ZEIL_SLIP;
	if (!motor || aan_achter(voor)) nu.hek_x = a.hek.x;      // de lijn zit aan het uiteinde zelf
	if (achter_wie(voor) >= 0) nu.slip = 0.0;      // midden in een sleep ligt hij belegd
	if (!hij) {
		const double m = kg(id);
		nu.ea = minf(nu.ea, m * sleep.links[0].lang * NET_VEER);
		nu.demp = maxf(nu.demp, 2.0 * NET_DEMP * m * std::sqrt(NET_VEER));
		nu.ver = 3.0;      // de rekbare lijn mag ver uitrekken voor we denken dat de boot is teruggezet
	}
	nu.beting = a.hek;
	if (achter_wie(voor) >= 0) til_over(id, v, nu);
	std::vector<boten::Sleep::Kracht> k;
	const Vector3 f = nu.stap(a.stand, a.plek, {s}, k, STAP);
	if (nu.links.empty()) return laat_los(id);      // teruggezet
	sleep.links = nu.links;
	duw(voor, a.hek, f);
	if (hij) duw(id, s.boeg, k[0].boeg);
	else duw_schaduw(id, k[0].boeg);
}

void VletSpel::Binnen::Slepen::trek() {
	if (b.sleper >= 0 && b.vast != 0) laat_los(EIGEN);      // hij is aan de kant vastgemaakt
	std::erase_if(schaduw, [&](const auto& q) { return b.samen->reken_ik(q.first) || achter_wie(q.first) < 0; });
	for (Motorplek& m : b.motorboten) m.boot->sleeplijn = Variant::lijst({});
	for (size_t i = 0; i < b.motorboten.size(); i++) trek_lijn(MOTOR + static_cast<int>(i));
	std::vector<int> wie;
	for (const auto& [voor, s] : zeilers) wie.push_back(voor);
	for (const int voor : wie) trek_lijn(voor);
	if (b.sleper >= 0) b.invoer["free_helm"] = b.aan_stuur >= 0 || b.te_voet;      // niemand aan het roer: hij kan gaan slingeren
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		boten::Motorboot& m = *b.motorboten[i].boot;
		const int id = MOTOR + static_cast<int>(i);
		if (b.motorboten[i].volgt || !b.samen->reken_ik(id)) {
			m.drijft = false;
			continue;
		}
		m.sleept = !leeg(id) && !m.vast;
		if (achter_wie(id) >= 0) {
			if (m.vast) maak_los(id);
			m.drijft = true;
		} else if (m.drijft && m.vaart() < UITGEDREVEN && m.raak_s() > LAAT_GAAN) m.drijft = false;
	}
}

}  // namespace vletspel
