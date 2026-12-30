// Welke boot achter welke hangt: aanhaken, losgooien, en wat elke lijn trekt. Uitleg staat in slepen.h.
#include "helling.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "vrij.h"

namespace vletspel {

namespace {
const char* const NIETS = "Geen boot dichtbij. Vaar er vlak voor of vlak achter";
const char* const HOUD = "Houd de knop even vast om los te gooien";
constexpr double ROEP_S = 40.0;                       // zo lang wacht een vlet met gestreken zeilen op je
}

// ------------------------------------------------------------------ de ketting

boten::Sleep& VletSpel::Binnen::Slepen::lijn(int id) const {
	if (id >= MOTOR && id < VRIJ) return b.motorboten[static_cast<size_t>(id - MOTOR)].sleep;
	boten::Sleep& s = zeilers[id];
	s.palen = &b.palen;
	return s;
}

std::vector<int> VletSpel::Binnen::Slepen::slepers(int id) const {
	id %= ACHTER;
	std::vector<int> uit;
	for (size_t i = 0; i < b.motorboten.size(); i++) if (b.motorboten[i].sleep.plek(id) >= 0) uit.push_back(MOTOR + static_cast<int>(i));
	for (const auto& [voor, s] : zeilers) if (s.plek(id) >= 0) uit.push_back(voor);
	return uit;
}

int VletSpel::Binnen::Slepen::achter_wie(int id) const {
	const std::vector<int> voor = slepers(id);
	return voor.empty() ? -1 : voor[0];
}

bool VletSpel::Binnen::Slepen::aan_achter(int id) const {
	if (id >= ACHTER) return true;
	if (id < MOTOR || id >= VRIJ) return false;
	const std::vector<int> voor = slepers(id);
	return !voor.empty() && std::all_of(voor.begin(), voor.end(), [&](int q) { return omgekeerd.count(q) > 0; });
}

bool VletSpel::Binnen::Slepen::in_sleep(int id, int wie) const {
	for (int n = 0; id >= 0 && n < 100; n++, id = erachter(id)) if (id == wie) return true;
	return false;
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
	if (andersom_) omgekeerd.insert(voor);
	else omgekeerd.erase(voor);
	if (id == EIGEN) b.sleper = voor;
}

void VletSpel::Binnen::Slepen::ontkoppel(int voor) {
	const int id = erachter(voor);
	if (id < 0) return;
	lijn(voor).links.clear();
	schaduw.erase(voor);
	klem.erase(voor);
	weg_t.erase(voor);
	omgekeerd.erase(voor);
	if (id != EIGEN) return;
	b.sleper = -1;
	b.vlet.trek = Variant::lijst({});
	b.invoer["free_helm"] = false;
}

void VletSpel::Binnen::Slepen::los_lijn(int voor) {
	if (leeg(voor)) return;
	ontkoppel(voor);
	b.samen->vraag_lijn(voor, -1, false, 0.0);
}

void VletSpel::Binnen::Slepen::laat_los(int id) {
	for (const int voor : slepers(id)) los_lijn(voor);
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
		boten::Lichaam vaart;      // hij voer al: jij stapte er net uit, of een ander rekende hem uit
		vaart.d_vaart = b.ligplaatsen->vaart_van(nr);
		z.boot.stoot(vaart);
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

std::string VletSpel::Binnen::Slepen::haak(int voor, int id, double hoogstens) {
	const int achterste = staart(voor);
	boten::Sleepling s, trekker;
	Vector3 v, was;
	const bool om = id >= ACHTER, er = haal(id, s, v, true) && haal(achterste, trekker, was);
	id %= ACHTER;
	std::string wie = naam(id);
	wie[0] = static_cast<char>(std::toupper(static_cast<unsigned char>(wie[0])));
	if (zeilt(id) || zeilt(achterste)) return naam(zeilt(id) ? id : achterste).substr(3) + " is aan het zeilen";
	if (!er || !mag(achterste, id)) return "Die boot kan niet aan de lijn";
	const Vector3 oog = s.stand * s.boeg + s.plek;
	Vector3 dv = was - v;
	dv.y = 0.0;
	const bool dichtbij = af(achterste, oog) < 1e8;
	if (!dichtbij || !boten::Sleep::kan(oog, oog, dv, hoogstens)) {
		if (id < VRIJ || id >= LIGGER) return dichtbij ? "Vaar eerst langzamer" : wie + " ligt te ver weg. Vaar er vlak voor";
		b.vrij->boten[static_cast<size_t>(id - VRIJ)].strijkt = ROEP_S;
		return wie + " strijkt de zeilen. Vaar er langzaam vlak voor";
	}
	maak_los(id);
	if (id >= MOTOR && id < VRIJ && id != ik()) b.motorboten[static_cast<size_t>(id - MOTOR)].door = false;      // een leeg schip dat we meenemen: motor uit
	koppel(achterste, id, om, haakpunt(achterste, 1.0).distance_to(oog));
	b.samen->vraag_lijn(achterste, id, om, lijn(achterste).links[0].lang);
	const std::string achter_ = achterste == voor ? "" : " achter " + naam(achterste);
	if (id == MOTOR + b.aan_stuur || (id == EIGEN && !b.te_voet && b.aan_stuur < 0)) return "Je hangt achter " + naam(achterste);
	return wie + (om ? " hangt met de achterkant aan de lijn" : achter_.empty() ? " hangt aan de lijn" : " hangt" + achter_) + (voor == EIGEN ? ". Vaar rustig weg" : ". Geef rustig gas");
}

std::string VletSpel::Binnen::Slepen::los(int id) {
	const int na = erachter(id);
	if (na < 0) return NIETS;
	const std::string wie = naam(na);
	const bool meer = !leeg(na);
	los_lijn(id);
	return meer ? "Sleep los. De boten blijven aan elkaar vast" : "Je gooide " + wie + " los";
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
	if (const int daar = zoek_overnemer(ik); daar >= 0) return geef_over(ik, daar);
	if (const Keus k = kies(ik, ook_liggers); k.id >= 0) return m.boot->vast && motor == b.aan_stuur ? "Vaar eerst weg" : haak(k.voor, k.id);
	if (const Keus k = kies(ik, true); k.id >= 0) return m.boot->vast ? "Vaar eerst weg" : haak(k.voor, k.id);
	return leeg(ik) && achter_wie(ik) < 0 ? NIETS : HOUD;
}

void VletSpel::Binnen::Slepen::alles_los() {
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		if (b.samen->reken_ik(MOTOR + static_cast<int>(i))) los_lijn(MOTOR + static_cast<int>(i));
		b.motorboten[i].boot->sleeplijn = Variant::lijst({});
		b.motorboten[i].boot->sleept = false;
	}
	std::vector<int> wie;
	for (const auto& [voor, s] : zeilers) if (b.samen->reken_ik(voor)) wie.push_back(voor);
	for (const int id : wie) los_lijn(id);
	laat_los(EIGEN);
	b.langszij->vergeet(), stop_hulp();
}

void VletSpel::Binnen::Slepen::vergeet() {
	alles_los();
	for (const auto& [nr, z] : zwervers) b.ligplaatsen->lig_stil(nr);
	zwervers.clear();
}

}  // namespace vletspel
