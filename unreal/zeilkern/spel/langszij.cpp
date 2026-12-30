// Vastmaken, losgooien en wat de lijnen trekken als een boot langszij een ander schip ligt. Uitleg staat in langszij.h.
#include "langszij.h"

#include <set>

#include "helling.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "vrij.h"

namespace vletspel {

namespace {
constexpr double TE_HARD = 1.0;                  // m/s verschil
constexpr double GAS = 0.16;                     // zoveel gas gooit de landvasten van het schip los, net als die van een motorboot zelf
constexpr double LAAG = 0.2;                     // m boven het water: lijn en stootrand trekken en duwen op dezelfde hoogte, dus helt hij er niet van
constexpr double CD_ROMP = 0.8;                  // recht opzij, bodem met een kim: zoals in boten/zijvlak.h
constexpr int STUKJES = 10;
constexpr double TOUW = 0.010, BOLDER_R = 0.09, IN_BOORD = 0.12;      // m: dik van het midden af, een slag om een bolder, en zo ver hangt het eind binnen het gangboord
}

const VletSpel::Binnen::Langszij::Paar* VletSpel::Binnen::Langszij::bij(int ik) const {
	const auto i = paren.find(ik);
	return i == paren.end() ? nullptr : &i->second;
}

int VletSpel::Binnen::Langszij::naast(int id) const {
	for (const auto& [wie, p] : paren) if (p.id == id) return wie;
	return -1;
}

std::vector<int> VletSpel::Binnen::Langszij::buren(int id) const {
	std::vector<int> uit;
	for (const auto& [wie, p] : paren) if (wie == id || p.id == id) uit.push_back(wie == id ? p.id : wie);
	return uit;
}

bool VletSpel::Binnen::Langszij::in_sleep(int id, int kop) const {
	for (const int wie : buren(id)) if (b.slepen->kop(wie) == kop) return true;
	return false;
}

bool VletSpel::Binnen::Langszij::hangt_aan(int ik, int id) const {
	const Paar* p = bij(ik);
	for (size_t n = 0; p && n <= paren.size(); n++, p = bij(p->id)) if (p->id == id) return true;
	return false;
}

std::string VletSpel::Binnen::Langszij::maak_vast(int ik, int id) {
	double af = 0.0;
	if (id < 0 || bij(ik) || !past(ik, id, af)) return "Leg je boot eerst langs een ander schip";
	boten::Ligt2 a, t;
	Vector3 va, vt;
	ligt(ik, a, &va);
	ligt(id, t, &vt);
	if (std::hypot(va.x - vt.x, va.z - vt.z) > TE_HARD) return Vector2(vt.x, vt.z).length() < 0.5 * TE_HARD ? "Je gaat te snel om vast te maken" : "Ga eerst even hard varen als " + b.slepen->naam(id);
	if (b.slepen->zeilt(id)) return "Die boot is aan het zeilen";
	if (ik != Slepen::EIGEN) b.motorboten[static_cast<size_t>(ik - Slepen::MOTOR)].boot->vast = false;
	const Paar& p = paren[ik] = maak(ik, id);
	if (ik == Slepen::EIGEN || id == Slepen::EIGEN) b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	b.samen->vraag_langs(ik, id);
	return "Vast langszij " + b.slepen->naam(id) + (p.lijnen.aantal > 2 ? ", met drie lijnen" : ", met een voorlijn en een achterlijn");
}

std::string VletSpel::Binnen::Langszij::los(int id) {
	const int wie = bij(id) ? id : naast(id);
	if (wie < 0) return "";
	const int schip = paren[wie].id;
	const std::string zin = "Los van " + b.slepen->naam(wie == id ? schip : wie);
	if (b.samen->reken_ik(schip) || b.samen->reken_ik(wie)) b.samen->vraag_langs(wie, -1);
	paren.erase(wie);
	return zin;
}

void VletSpel::Binnen::Langszij::maak_vrij(int id) { while (vast(id)) los(id); }

std::string VletSpel::Binnen::Langszij::wissel(int motor) {
	const int ik = Slepen::MOTOR + motor;
	if (bij(ik) || (vast(ik) && !is_avontuur(ik))) return los(ik);      // wie op de Avontuur aanlegde gooit zelf los, of uit het keuzewiel
	const int id = zoek(ik);
	return id < 0 ? "" : maak_vast(ik, id);
}

std::string VletSpel::Binnen::Langszij::wiel(int ik) { return vast(ik) ? los(ik) : maak_vast(ik, zoek(ik)); }

boten::Massa VletSpel::Binnen::Langszij::massa_van(int id) const {
	if (id >= Slepen::MOTOR && id < Slepen::VRIJ) {
		const Motorplek& m = b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)];
		return (m.volgt ? m.echt : m.boot)->massa();
	}
	return {1050.0, 1800.0, 2600.0};      // vlet of schouw met drie scouts, zoals in samen_anderen.cpp
}

boten::LichteBoot* VletSpel::Binnen::Langszij::licht(int id) const {
	if (id < Slepen::LIGGER) return &b.vrij->boten[static_cast<size_t>(id - Slepen::VRIJ)].schipper.boot;
	const auto z = b.slepen->zwervers.find(id - Slepen::LIGGER);
	return z == b.slepen->zwervers.end() ? nullptr : &z->second.boot;
}

void VletSpel::Binnen::Langszij::vergeet() {
	const auto alle = paren;
	for (const auto& [wie, p] : alle) if (b.samen->reken_ik(wie) || b.samen->reken_ik(p.id)) los(wie);
	paren.clear();
	schimmen.clear();
}

/// f: N op de kaart, waar de lijn vastzit (naar voren en naar stuurboord in de boot).
void VletSpel::Binnen::Langszij::trek_aan(int id, const Vector2& oog, const Vector2& f) {
	const Variant duw = Variant::lijst({Vector3(oog.x, LAAG, oog.y), Vector3(f.x, 0.0, f.y)});
	if (id == Slepen::EIGEN) b.vlet.trek.append(duw);
	else if (id < Slepen::VRIJ) b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].boot->sleeplijn.append(duw);
	else if (id < Slepen::SPELER) {
		boten::LichteBoot* boot = licht(id);
		if (!boot) return;
		boot->duw(f, oog.x);
		const double k = -boot->yaw(), langs = f.x * std::cos(k) + f.y * std::sin(k);
		draai_aan(id, -oog.y * langs);      // LichteBoot kent alleen de arm naar voren
	}
}

/// Alleen draaien (Nm, + = naar stuurboord): twee krachten die elkaar opheffen, 1 m uit elkaar.
void VletSpel::Binnen::Langszij::draai_aan(int id, double n) {
	if (id >= Slepen::VRIJ) {
		boten::LichteBoot* boot = licht(id);
		if (!boot) return;
		const double k = -boot->yaw();
		const Vector2 opzij(-std::sin(k) * n, std::cos(k) * n);
		boot->duw(opzij, 1.0);
		boot->duw(-opzij, 0.0);
		return;
	}
	boten::Ligt2 t;
	if (!ligt(id, t)) return;
	const Vector2 opzij = (t.op(Vector2(0.0, 1.0)) - t.plek) * n;
	trek_aan(id, Vector2(1.0, 0.0), opzij);
	trek_aan(id, Vector2(), -opzij);
}

/// Je zeilboot draait met de Baldur ernaast veel harder dan onder zeil. BoatPhysics rekent de romp opzij in een punt bij het midden, en dat remt
/// het draaien niet. Hier dus per stukje van de lengte: hoe verder van het midden, hoe harder het water erdwars tegenaan staat.
void VletSpel::Binnen::Langszij::rem_draaien() {
	const BoatPhysics& v = b.vlet;
	const double lang = 2.0 * b.tuigen[b.schouw ? 1 : 0].half_lang, stuk = lang / STUKJES;
	double n = 0.0;
	for (int i = 0; i < STUKJES; i++) {
		const double x = (i + 0.5) * stuk - 0.5 * lang, dwars = v.v + v.r * x;      // naar bakboord
		n += 0.5 * 1000.0 * CD_ROMP * v.hydro.lateral_area_live / STUKJES * dwars * absf(dwars) * x;
	}
	draai_aan(Slepen::EIGEN, n);
}

bool VletSpel::Binnen::Langszij::ligt_vast(int id) const {
	if (id == Slepen::EIGEN) return b.vast != 0;
	if (id >= Slepen::LIGGER) return b.slepen->zwervers.count(id - Slepen::LIGGER) == 0;
	if (id >= Slepen::VRIJ) return false;
	boten::Motorboot& m = *b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].boot;
	return m.vast || (m.wachtschip() && m.wachtschip()->trossen.aantal_vast() > 0);
}

/// Duwt de Baldur een schip dat nog aan de kant ligt, dan gaan de landvasten daarvan los. Vaart er iemand in, dan doet die dat zelf.
void VletSpel::Binnen::Langszij::vaar_weg(const Paar& p) {
	if (p.lijnen.aantal < 3 || p.wie != Slepen::MOTOR + b.aan_stuur || absf(b.motorboten[static_cast<size_t>(b.aan_stuur)].boot->gas()) < GAS || !ligt_vast(p.id)) return;
	b.slepen->maak_los(p.id);
	b.meters.bericht = "De landvasten zijn los";
}

void VletSpel::Binnen::Langszij::stap_schim(Schim& s) {
	const Vector2 vooruit = s.nu.op(Vector2(1.0, 0.0)) - s.nu.plek, opzij = s.nu.op(Vector2(0.0, 1.0)) - s.nu.plek;
	s.vaart += (vooruit * (s.f.dot(vooruit) / s.massa.langs) + opzij * (s.f.dot(opzij) / s.massa.dwars)) * STAP;
	s.draait += s.n / s.massa.draai * STAP;
	s.kracht += (s.f + s.stoot / STAP - s.kracht) * 0.15;
	s.moment += (s.n + s.stoot_draai / STAP - s.moment) * 0.15;
	s.stoot = s.f = Vector2();
	s.stoot_draai = s.n = 0.0;
}

void VletSpel::Binnen::Langszij::trek() {
	std::set<int> daar, duwt;      // schepen die een ander uitrekent met een boot van mij eraan, en de mijne met een boot van een ander
	for (const auto& [wie, p] : paren) {
		const bool hem = b.samen->reken_ik(wie), schip = b.samen->reken_ik(p.id);
		if (hem && !schip) daar.insert(p.id);
		if (schip && !hem) duwt.insert(p.id);
	}
	std::erase_if(schimmen, [&](const auto& q) { return daar.count(q.first) == 0; });
	for (const int id : daar) volg_schim(id);
	for (auto i = paren.begin(); i != paren.end();) {
		Paar& p = i->second;
		const int ik = p.wie;
		boten::Ligt2 a, t;
		if (!ligt(ik, a) || !ligt(p.id, t)) {
			i = paren.erase(i);
			continue;
		}
		const bool hem = b.samen->reken_ik(ik), schip = b.samen->reken_ik(p.id);
		const auto schim = hem && !schip ? schimmen.find(p.id) : schimmen.end();
		if (hem && schip) vaar_weg(p);
		if (schim != schimmen.end()) t = schim->second.nu;
		if (!p.lijnen.stap(a, t, STAP) && (hem || schip)) {      // een van de twee is ergens anders neergezet
			++i;
			los(ik);
			continue;
		}
		for (int k = 0; hem && k < p.lijnen.aantal; k++) {
			const boten::Zijlijnen::Lijn& l = p.lijnen.lijn[k];
			trek_aan(ik, Vector2(l.a.x, l.a.z), l.trekt);
			if (schip) trek_aan(p.id, Vector2(l.b.x, l.b.z), -l.trekt);
			if (schim == schimmen.end()) continue;
			const Vector2 arm = t.op(Vector2(l.b.x, l.b.z)) - t.plek;
			schim->second.f = schim->second.f - l.trekt;
			schim->second.n -= arm.x * l.trekt.y - arm.y * l.trekt.x;
		}
		for (const int id : {ik, p.id}) {      // samen drijven ze, ook als er niemand aan het stuur zit
			if (id < Slepen::MOTOR || id >= Slepen::VRIJ || !b.samen->reken_ik(id)) continue;
			boten::Motorboot& m = *b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].boot;
			if (!m.vast) m.drijft = true;
			if (id == ik) m.sleept = true;
		}
		++i;
	}
	for (auto& [id, s] : schimmen) stap_schim(s);
	for (const int id : duwt) neem_duw(id);
	if (vast(Slepen::EIGEN)) rem_draaien();
}

/// Bij een motorboot: de lijnen waarmee hij zelf aanlegde, en die van een zeilboot die langszij hem ligt.
void VletSpel::Binnen::Langszij::teken(int motor, const Stand3& st, double t, std::vector<Houding>& uit) const {
	const int ik = Slepen::MOTOR + motor;
	for (const auto& [wie, p] : paren) {
		const bool zelf = wie == ik, zeiler = p.id == ik && (wie < Slepen::MOTOR || wie >= Slepen::VRIJ);
		if (!zelf && !zeiler) continue;
		const Stand3 ander = b.slepen->stand_op(zelf ? p.id : wie, t);
		for (int k = 0; k < p.lijnen.aantal; k++) {
			const boten::Zijlijnen::Lijn& l = p.lijnen.lijn[k];
			b.span_lijn(uit, st, zelf ? l.a : l.b, ander * (zelf ? l.b : l.a), l.lang, l.f);
			if (l.over == boten::Zijlijnen::NIET) continue;
			const auto hier = [&](const Vector3& q) { return zelf ? st.basis.inverse() * (ander * q - st.plek) : q; };      // over de reling naar binnen
			maak_lijn(uit, hier(l.b), hier(l.dek), TOUW);
			if (l.over == boten::Zijlijnen::BOLDER) lus(uit, hier(l.dek), BOLDER_R, TOUW);
			else maak_lijn(uit, hier(l.dek), hier(l.dek - Vector3(0.0, IN_BOORD, 0.0)), TOUW);
		}
	}
}

void VletSpel::Binnen::Langszij::vul(Meters& m) const {
	m.langszij = m.kan_langs = "";
	if (b.te_voet) return;
	const int ik = b.aan_stuur >= 0 ? Slepen::MOTOR + b.aan_stuur : Slepen::EIGEN;
	if (const Paar* p = bij(ik)) m.langszij = b.slepen->naam(p->id);
	else if (const int wie = naast(ik); wie >= 0) m.langszij = b.slepen->naam(wie);
	else if (const int id = zoek(ik); id >= 0) m.kan_langs = b.slepen->naam(id);
}

}  // namespace vletspel
