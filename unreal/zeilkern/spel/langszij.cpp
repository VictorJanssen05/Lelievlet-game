// Vastmaken, losgooien en wat de lijnen trekken als de Baldur langszij een ander schip ligt. Uitleg staat in langszij.h.
#include "langszij.h"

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
}

const VletSpel::Binnen::Langszij::Paar* VletSpel::Binnen::Langszij::bij(int motor) const {
	const auto i = paren.find(motor);
	return i == paren.end() ? nullptr : &i->second;
}

int VletSpel::Binnen::Langszij::van(int id) const {
	for (const auto& [motor, p] : paren) if (p.id == id) return motor;
	return -1;
}

std::string VletSpel::Binnen::Langszij::maak_vast(int motor, int id) {
	double af = 0.0;
	if (id < 0 || !past(motor, id, af)) return "Leg de Baldur eerst langs een ander schip";
	boten::Ligt2 a, t;
	Vector3 va, vt;
	ligt(Slepen::MOTOR + motor, a, &va);
	ligt(id, t, &vt);
	if (std::hypot(va.x - vt.x, va.z - vt.z) > TE_HARD) return "Ga eerst even hard varen als " + b.slepen->naam(id);
	if (b.slepen->zeilt(id)) return "Die boot is aan het zeilen";
	b.motorboten[static_cast<size_t>(motor)].boot->vast = false;
	const std::string zin = "Vast langszij " + b.slepen->naam(id) + ", met drie lijnen";
	paren[motor] = maak(motor, id);
	if (id == Slepen::EIGEN) b.invoer["main_hoist"] = b.invoer["jib_hoist"] = 0.0;
	b.samen->vraag_langs(id, motor);
	return zin;
}

std::string VletSpel::Binnen::Langszij::los(int id) {
	const bool ik_lig_aan = id >= Slepen::MOTOR && id < Slepen::VRIJ && bij(id - Slepen::MOTOR);
	const int motor = ik_lig_aan ? id - Slepen::MOTOR : van(id);
	if (motor < 0) return "";
	const int schip = paren[motor].id;
	const std::string zin = "Los van " + b.slepen->naam(ik_lig_aan ? schip : Slepen::MOTOR + motor);
	if (b.samen->reken_ik(schip) || b.samen->reken_ik(Slepen::MOTOR + motor)) b.samen->vraag_langs(schip, -1);
	paren.erase(motor);
	return zin;
}

std::string VletSpel::Binnen::Langszij::wissel(int motor) {
	const int ik = Slepen::MOTOR + motor;
	if (vast(ik)) return los(ik);
	const int id = zoek(motor);
	return id < 0 ? "" : maak_vast(motor, id);
}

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
	for (const auto& [motor, p] : alle) if (b.samen->reken_ik(Slepen::MOTOR + motor) || b.samen->reken_ik(p.id)) los(p.id);
	paren.clear();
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

/// Wie gas geeft terwijl het schip nog aan de kant ligt, gooit de landvasten daarvan los. Vaart er iemand in, dan doet die dat zelf.
void VletSpel::Binnen::Langszij::vaar_weg(Paar& p) {
	if (p.motor != b.aan_stuur || absf(b.motorboten[static_cast<size_t>(p.motor)].boot->gas()) < GAS || !ligt_vast(p.id)) return;
	b.slepen->maak_los(p.id);
	b.meters.bericht = "De landvasten zijn los";
}

void VletSpel::Binnen::Langszij::trek() {
	for (auto i = paren.begin(); i != paren.end();) {
		Paar& p = i->second;
		const int ik = Slepen::MOTOR + p.motor;
		boten::Ligt2 a, t;
		if (!ligt(ik, a) || !ligt(p.id, t)) {
			i = paren.erase(i);
			continue;
		}
		const bool hem = b.samen->reken_ik(ik), schip = b.samen->reken_ik(p.id);
		p.schim = p.schim && hem && !schip;
		if (hem && schip) vaar_weg(p);
		if (hem && !schip) volg_schim(p), t = p.nu;
		if (!p.lijnen.stap(a, t, STAP) && (hem || schip)) {      // een van de twee is ergens anders neergezet
			const int nr = p.id;
			++i;
			los(nr);
			continue;
		}
		if (schip && p.id == Slepen::EIGEN) rem_draaien();
		if (hem) {
			Vector2 f;
			double n = 0.0;
			for (const boten::Zijlijnen::Lijn& l : p.lijnen.lijn) {
				trek_aan(ik, Vector2(l.a.x, l.a.z), l.trekt);
				if (schip) trek_aan(p.id, Vector2(l.b.x, l.b.z), -l.trekt);
				const Vector2 arm = t.op(Vector2(l.b.x, l.b.z)) - t.plek;
				f = f - l.trekt;
				n -= arm.x * l.trekt.y - arm.y * l.trekt.x;
			}
			if (!schip) {
				const Vector2 vooruit = t.op(Vector2(1.0, 0.0)) - t.plek, opzij = t.op(Vector2(0.0, 1.0)) - t.plek;
				p.vaart += (vooruit * (f.dot(vooruit) / p.massa.langs) + opzij * (f.dot(opzij) / p.massa.dwars)) * STAP;
				p.draait += n / p.massa.draai * STAP;
				p.kracht += (f + p.stoot / STAP - p.kracht) * 0.15;
				p.moment += (n + p.stoot_draai / STAP - p.moment) * 0.15;
				p.stoot = Vector2();
				p.stoot_draai = 0.0;
			}
		} else if (schip) neem_duw(p);
		for (const int id : {ik, p.id}) {      // samen drijven ze, ook als er niemand aan het stuur zit
			if (id < Slepen::MOTOR || id >= Slepen::VRIJ || !b.samen->reken_ik(id)) continue;
			boten::Motorboot& m = *b.motorboten[static_cast<size_t>(id - Slepen::MOTOR)].boot;
			if (!m.vast) m.drijft = true;
			if (id == ik) m.sleept = true;
		}
		++i;
	}
}

void VletSpel::Binnen::Langszij::teken(int motor, const Stand3& st, double t, std::vector<Houding>& uit) const {
	const Paar* p = bij(motor);
	if (!p) return;
	const Stand3 schip = b.slepen->stand_op(p->id, t);
	for (const boten::Zijlijnen::Lijn& l : p->lijnen.lijn) b.span_lijn(uit, st, l.a, schip * l.b, l.lang, l.f);
}

void VletSpel::Binnen::Langszij::vul(Meters& m) const {
	m.langszij = m.kan_langs = "";
	const int ik = b.te_voet ? -1 : b.aan_stuur >= 0 ? Slepen::MOTOR + b.aan_stuur : Slepen::EIGEN;
	if (ik < 0) return;
	const Paar* p = b.aan_stuur >= 0 ? bij(b.aan_stuur) : nullptr;
	if (p) m.langszij = b.slepen->naam(p->id);
	else if (const int motor = van(ik); motor >= 0) m.langszij = b.slepen->naam(Slepen::MOTOR + motor);
	else if (b.aan_stuur >= 0) if (const int id = zoek(b.aan_stuur); id >= 0) m.kan_langs = b.slepen->naam(id);
}

}  // namespace vletspel
