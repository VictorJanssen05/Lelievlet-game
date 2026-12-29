// Uitleg staat in botser.h.
#include "botser.h"
#include "helling.h"
#include "langszij.h"
#include "ligplaatsen.h"
#include "samen.h"
#include "slepen.h"
#include "sluisgast.h"
#include "vrij.h"

namespace vletspel {

using boten::Lichaam;
using boten::Massa;
using boten::Raak;

namespace {
constexpr double ZACHT = 0.04;                   // m die de zeilboot in een steiger drukt: zo ver duwt BoatPhysics zelf terug
constexpr double LEEG = 750.0, SCHOUW_KG = 800.0;      // kg, een afgemeerde boot zonder bemanning
constexpr double LIJNEN = 5000.0;                // N die zijn landvasten houden
constexpr double BIJ = 2.0;                      // m om een romp: wat verder weg is raakt hij deze stap niet
constexpr double UIT_DE_KANT = 0.5, SMAL = 0.05;         // m uit de kant waar een punt van de romp stuit; langszij en in een smalle sloot minder, daar duwt zijn eigen berekening zacht terug
constexpr double KANT_SCHIP = 4.0, KANT_BOOT = 2.5;      // m van zijn boord: zo ver reiken de landvasten (meerlijnen.cpp)
constexpr double RUST = 0.3, HARD = 0.6, TIK = 0.05;   // s los, of zo hard (m/s): dan is het een nieuwe klap; zachter dan TIK telt niet
}

const boten::Romprand& VletSpel::Binnen::Botser::zeilromp(bool schouw) {
	boten::Romprand& r = romp[schouw ? 1 : 0];
	if (!r.punten.empty()) return r;
	const Tuig& t = b.tuigen[schouw ? 1 : 0];
	std::vector<Vector2> p;
	const Variant vorm = t.maten["romp"].get("contour", Variant::lijst({}));
	for (const Variant& v : vorm) p.push_back(Vector2(getal(v[0]), getal(v[1])));
	const double half = t.half_lang - t.half_breed;
	r = p.size() >= 3 ? boten::bolle_rand(p) : boten::Romprand{{Vector2(-half, 0.0), Vector2(half, 0.0)}, t.half_breed};
	return r;
}

void VletSpel::Binnen::Botser::onthoud() {
	was = Vector2(b.vlet.pos.x, b.vlet.pos.z);
	was_koers = -b.vlet.yaw;
}

void VletSpel::Binnen::Botser::afgemeerd(const Vector2& p, double yaw, bool schouw, Klaar klaar) {
	Lichaam l;
	l.rand = &zeilromp(schouw);
	l.van = l.naar = p;
	l.koers_van = l.koers = -yaw;
	if (klaar) {
		const double kg = schouw ? SCHOUW_KG : LEEG;
		l.massa = {kg, 1.5 * kg, 2.5 * kg};
		l.lijnen = LIJNEN;
	}
	erbij(std::move(l), std::move(klaar));
}

void VletSpel::Binnen::Botser::gesleept(const Vector2& p, double yaw, bool schouw, const Vector2& vaart) {
	Lichaam l;
	l.rand = &zeilromp(schouw);
	l.naar = p;
	l.van = p - vaart * STAP;
	l.koers_van = l.koers = -yaw;
	l.vaart = vaart;
	const double kg = schouw ? SCHOUW_KG : LEEG;
	l.massa = {kg, 1.5 * kg, 2.5 * kg};
	erbij(std::move(l));
}

void VletSpel::Binnen::Botser::lichte_boot(boten::LichteBoot& boot, const BootStand& vorig, BootStand& nieuw, bool schouw, std::function<void(const BootStand&)> daarna) {
	Lichaam l;
	l.rand = &zeilromp(schouw);
	l.van = vorig.plek;
	l.naar = nieuw.plek;
	l.koers_van = -vorig.yaw;
	l.koers = -nieuw.yaw;
	l.vaart = boot.snelheid();
	l.draait = boot.r;
	l.massa = boot.massa();
	if (boot.gestreken) {      // wie zeilt kijkt zelf uit voor de kant
		muren_bij(l, b.vormen);
		deuren_bij(l);
		oever_bij(l);
	}
	erbij(std::move(l), [&boot, &nieuw, daarna](const Lichaam& q) {
		boot.stoot(q);
		nieuw.plek = boot.plek();
		nieuw.yaw = boot.yaw();
		if (daarna) daarna(nieuw);
	});
}

void VletSpel::Binnen::Botser::computerboot(boten::Schipper& s, const BootStand& vorig, BootStand& nieuw) { lichte_boot(s.boot, vorig, nieuw, false); }

void VletSpel::Binnen::Botser::deuren_bij(Lichaam& l) const {
	Variant deur = Variant::lijst({});
	b.plas.deuren(l.naar.x, l.naar.y, b.env.sim_time, deur);
	for (const Variant& d : deur) l.muren.push_back({d["a"], d["b"], getal(d["r"])});
}

void VletSpel::Binnen::Botser::muren_bij(Lichaam& l, const std::vector<Vorm>& rond) const {
	const double ruim = l.rand->ver() + BIJ;
	for (const Vorm& v : rond) if (wedstrijd::afstand_lijnstuk(l.naar, v.a, v.b) < ruim + v.r) l.muren.push_back({v.a, v.b, v.r});
}

/// De oever: elk punt van de romp dat de kant in wil, krijgt daar een stukje muur voor zich. Staat er een kade of steiger, dan telt die.
void VletSpel::Binnen::Botser::oever_bij(Lichaam& l) const {
	const double midden = b.plas.land_sdf(l.naar.x, l.naar.y), ver = l.rand->ver() + 1.0;
	if (midden < -ver || b.helling->t.geul(l.naar.x, l.naar.y)) return;
	double half = 0.0;
	for (const Vector2& p : l.rand->punten) half = maxf(half, absf(p.y));
	const double uit = clampf(-midden - half - l.rand->rond - SMAL, 0.0, UIT_DE_KANT), c = std::cos(l.koers), s = std::sin(l.koers);
	const size_t vast = l.muren.size();
	for (const Vector2& p : l.rand->punten) {
		const Vector2 q = l.naar + Vector2(p.x * c - p.y * s, p.x * s + p.y * c);
		const double land = b.plas.land_sdf(q.x, q.y) + l.rand->rond + uit;      // zo ver steekt hij erin
		if (land < -1.0) continue;
		const Vector2 g = b.plas.land_grad(q.x, q.y), kant = q + g * (l.rand->rond - land), langs(-g.y * 0.4, g.x * 0.4);
		bool muur = false;
		for (size_t i = 0; i < vast && !muur; i++) muur = wedstrijd::afstand_lijnstuk(kant, l.muren[i].a, l.muren[i].b) < l.muren[i].r + 1.5;
		if (!muur) l.muren.push_back({kant + g * 0.5 - langs, kant + g * 0.5 + langs, 0.5});
	}
}

/// Je eigen zeilboot is altijd nummer 0. Zijn muren zijn die van zijn eigen berekening, ook de deuren van een sluis.
void VletSpel::Binnen::Botser::zeilboot() {
	BoatPhysics& v = b.vlet;
	Lichaam l;
	l.rand = &zeilromp(b.schouw);
	l.naar = Vector2(v.pos.x, v.pos.z);
	l.koers = -v.yaw;
	l.van = was;
	l.koers_van = was_koers;
	const Vector3 w = v.get_world_velocity();
	l.vaart = Vector2(w.x, w.z);
	l.draait = -v.r;
	l.massa = {v.m_x, v.m_y, v.hydro.inertia_local.y};
	l.zacht = ZACHT;
	eigen_muren.clear();
	const double ruim = l.rand->ver() + BIJ;
	for (const Variant* lijst : {&v.static_obstacles, &v.obstacles}) for (const Variant& o : *lijst) {
		const Vector2 a = o["a"], c = o["b"];
		const double r = getal(o["r"]);
		if (wedstrijd::afstand_lijnstuk(l.naar, a, c) > ruim + r) continue;
		l.muren.push_back({a, c, r});
		eigen_muren.push_back(o);
	}
	oever_bij(l);
	erbij(std::move(l), [&v](const Lichaam& q) {
		const Vector3 snel = v.get_world_velocity() + Vector3(q.d_vaart.x, 0.0, q.d_vaart.y);
		v.pos += Vector3(q.d_plek.x, 0.0, q.d_plek.y);
		v.yaw -= q.d_koers;
		v.r -= q.d_draait;
		v.u = snel.dot(v.get_forward_xz());
		v.v = -snel.dot(v.get_right_xz());
	});
}

/// Is er wal of een steiger waar zijn landvasten aan vast kunnen zitten? Midden op het water ligt een boot zonder schipper alleen maar stil.
bool VletSpel::Binnen::Botser::aan_kant(const Motorplek& m, const Lichaam& l) const {
	if (m.thuis(1.0)) return true;
	const double reik = m.breed + (m.hut ? KANT_SCHIP : KANT_BOOT);
	const Vector2 langs(std::cos(l.koers), std::sin(l.koers));
	for (int i = 0; i <= 10; i++) {
		const Vector2 q = l.naar + langs * lerpf(m.achter, m.voor, i / 10.0);
		if (b.plas.land_sdf(q.x, q.y) > -reik) return true;
		for (const Vorm& v : m.vormen) if (wedstrijd::afstand_lijnstuk(q, v.a, v.b) < reik + v.r) return true;
	}
	return false;
}

void VletSpel::Binnen::Botser::motoren() {
	for (int i = 0; i < static_cast<int>(b.motorboten.size()); i++) {
		Motorplek& m = b.motorboten[static_cast<size_t>(i)];
		if (m.weg || b.langszij->sla_over(i)) continue;
		Klaar klaar;
		Lichaam l = m.boot->lichaam();
		if (m.volgt) {      // een ander rekent zijn kant uit; hier telt alleen hoe zwaar hij is
			l.rand = m.echt->lichaam().rand;
			l.massa = m.echt->massa();
			l.stroef = m.echt->stroef;
			l.lijnen = 0.0;
			b.langszij->zet_schim(Slepen::MOTOR + i, l, klaar);
		} else if (m.boot->vast && b.samen->doet_mee()) l.massa = Massa();      // de server weet waar hij ligt
		if (l.zwaar() && !m.volgt) {
			if (l.naar.distance_to(m.vormen_bij) > 3.0) {
				m.vormen_bij = l.naar;
				m.vormen.clear();
				const double ruim = l.rand->ver() + BIJ + 3.0;
				for (const Vorm& v : b.vormen) if (wedstrijd::afstand_lijnstuk(l.naar, v.a, v.b) < ruim + v.r) m.vormen.push_back(v);
			}
			muren_bij(l, m.vormen);
			deuren_bij(l);
			if (!m.boot->vast) oever_bij(l);
		}
		const bool zwerft = l.lijnen > 0.0 && !aan_kant(m, l);
		if (zwerft) l.lijnen = 0.0;
		erbij(std::move(l), std::move(klaar));
		alle.back().motor = i;
		alle.back().zwerft = zwerft;
	}
}

/// Hoe de schademeter hem kent: een plek en een soort.
Variant VletSpel::Binnen::Botser::raakt(const Wie& w) const {
	Variant uit = Variant::boek({{"a", w.l.van}, {"b", w.l.van}, {"r", 0.0}, {"v", w.l.vaart}});
	if (w.motor < 0) uit.bk->emplace("boot", true);
	else uit.bk->emplace("mat", b.motorboten[static_cast<size_t>(w.motor)].sleutel == "rib" ? "rubber" : "staal");
	return uit;
}

/// Je zeilboot raakte iets: vertel het de schademeter en wie er naar klappen luistert.
void VletSpel::Binnen::Botser::voel(const Raak& r, bool ik_eerst) {
	BoatPhysics& v = b.vlet;
	const bool boot = r.muur < 0;
	if (r.muur >= static_cast<int>(eigen_muren.size())) {      // de oever
		if (r.vn > TIK && !v.on_land && v.afduw_t <= 0.0) {
			v._register_impact(r.vn, "wal", r.punt);
			if (v.wal_cb) v.wal_cb(v.u >= 0.0, -r.vt, r.vn, v.mass);
		}
		v.afduw_t = BoatPhysics::AFDUW_NA;
		return;
	}
	if (r.vn > TIK && (boot ? los_t > RUST || r.vn > HARD : !v.in_contact)) v._register_impact(r.vn, "steiger", r.punt);
	const Variant ob = boot ? raakt(alle[static_cast<size_t>(ik_eerst ? r.ander : r.wie)]) : eigen_muren[static_cast<size_t>(r.muur)];
	if (boot) {
		los_t = 0.0;
		v.afduw_t = BoatPhysics::AFDUW_NA;      // ook van een andere boot kun je je afduwen
	} else v.in_contact = true;
	if (!v.raak_cb) return;
	const Vector3 f3 = v.get_forward_xz(), s3 = v.get_right_xz();
	const Vector2 f(f3.x, f3.z), s(s3.x, s3.z), n = ik_eerst ? -r.n : r.n, arm = r.punt - Vector2(v.pos.x, v.pos.z), langs(-n.y, n.x);
	const Vector2 lp(arm.dot(f), arm.dot(s)), ln(n.dot(f), n.dot(s));
	const double vt = -r.vt * (langs.dot(f) < 0.0 ? -1.0 : 1.0), kracht = 0.5 * r.stoot / STAP;
	v.raak_cb(ob, lp, ln, -r.vn, vt, kracht, 1.0, STAP);      // tijdens de stoot loopt de snelheid terug naar 0: gemiddeld telt de helft voor de energie
	v.raak_cb(ob, lp, ln, minf(-1e-6 * r.vn, 0.0), 0.0, kracht, 1.0, STAP);
	if (boot && r.vn > TIK) klaar_met = ob, klaar_wacht = true;
}

void VletSpel::Binnen::Botser::reken() {
	alle.clear();
	const bool vrij = !b.bezig(), vaart = !b.helling->droog();
	if (vaart) zeilboot();
	if (RaceSpel* race = b.baan.bezig() ? b.baan.tegenpartij() : nullptr) for (size_t i = 0; i < race->race.boten.size(); i++) computerboot(race->race.boten[i].schipper, race->vorig[i], race->nieuw[i]);
	b.samen->hinder(*this);
	if (vrij) {
		motoren();
		b.vrij->hinder(*this);
		b.gast->hinder(*this);
		b.loods->hinder(*this);
		b.ligplaatsen->hinder(*this);
		b.slepen->hinder(*this);
	}
	los_t += STAP;
	zet_af();
	std::vector<Lichaam> mee;
	std::vector<size_t> wie;
	for (size_t i = 0; i < alle.size(); i++) {      // wat alleen ligt hoeft niet mee
		const Lichaam& l = alle[i].l;
		bool nodig = l.los() && (!l.muren.empty() || l.d_vaart != Vector2() || l.d_draait != 0.0);
		for (size_t k = 0; k < alle.size() && !nodig; k++) nodig = k != i && (l.los() || alle[k].l.los()) && l.naar.distance_to(alle[k].l.naar) < l.rand->ver() + alle[k].l.rand->ver() + BIJ;
		if (!nodig) continue;
		mee.push_back(l);
		wie.push_back(i);
	}
	if (vaart && klaar_wacht) {      // in de stap na een klap is hij compleet
		if (b.vlet.raak_cb) b.vlet.raak_cb(klaar_met, Vector2(), Vector2(), 0.01, 0.0, 1.0, 1.0, STAP);
		klaar_wacht = false;
	}
	if (mee.empty()) return;
	std::vector<double> klap(alle.size(), -1.0);
	for (Raak r : boten::bots(mee, STAP)) {
		r.wie = static_cast<int>(wie[static_cast<size_t>(r.wie)]);
		if (r.ander >= 0) r.ander = static_cast<int>(wie[static_cast<size_t>(r.ander)]);
		klap[static_cast<size_t>(r.wie)] = maxf(klap[static_cast<size_t>(r.wie)], maxf(r.vn, 0.0));
		if (r.ander >= 0) klap[static_cast<size_t>(r.ander)] = maxf(klap[static_cast<size_t>(r.ander)], maxf(r.vn, 0.0));
		if (vaart && (r.wie == 0 || r.ander == 0)) voel(r, r.wie == 0);
	}
	for (size_t k = 0; k < mee.size(); k++) {
		const Wie& w = alle[wie[k]];
		if (w.klaar) w.klaar(mee[k]);
		if (w.motor < 0 || w.klaar) continue;
		boten::Motorboot& boot = *b.motorboten[static_cast<size_t>(w.motor)].boot;
		if (w.zwerft && (mee[k].d_vaart != Vector2() || mee[k].d_draait != 0.0)) boot.vast = false, boot.drijft = true;      // hij drijft weg tot hij weer stilligt (Slepen::trek)
		boot.stoot(mee[k], klap[wie[k]]);
	}
}

}  // namespace vletspel
