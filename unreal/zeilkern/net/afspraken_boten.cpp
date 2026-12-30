// Berichten over de boten die van iedereen zijn: wie ze vaart, wie ze uitrekent en wat er achter wat hangt.
#include "afspraken.h"

namespace net {

namespace { constexpr double LANG = 8.0; }      // stapjes in een meter lijn

Bytes pak_vaartuigen(const std::vector<Vaartuig>& lijst) {
	Schrijver s;
	s.u8(VAARTUIGEN).u8(static_cast<int>(lijst.size()));
	for (const Vaartuig& v : lijst) {
		s.u8(v.schipper).u8(v.rekent).u8(v.na + 1).u8(int(v.bekend) | v.na_om << 1).u8(v.langs + 1);
		if (v.na >= 0) s.u8(static_cast<int>(std::lround(std::clamp(v.na_lang * LANG, 0.0, 255.0))));
		if (v.bekend) pak(s, v.staat);
	}
	return s.b;
}

bool lees_vaartuigen(const Bytes& b, std::vector<Vaartuig>& lijst) {
	Lezer l(b);
	l.u8();
	lijst.resize(static_cast<size_t>(l.u8()));
	for (Vaartuig& v : lijst) {
		v.schipper = l.u8();
		v.rekent = l.u8();
		v.na = l.u8() - 1;
		if (v.na >= BOTEN) l.goed = false;
		const int vlag = l.u8();
		v.bekend = vlag & 1;
		v.na_om = vlag & 2;
		v.langs = l.u8() - 1;
		if (v.langs >= BOTEN) l.goed = false;
		v.na_lang = v.na >= 0 ? l.u8() / LANG : 0.0;
		if (v.bekend) lees(l, v.staat);
	}
	return l.goed && l.op() && lijst.size() <= BOTEN;
}

namespace {
constexpr double VER = 20000.0;      // m: verder weg is er geen kaart
void plek(Schrijver& s, const double (&p)[3]) { s.f32(p[0]).f32(p[1]).f32(p[2]); }
void plek(Lezer& l, double (&p)[3]) {
	for (double& w : p) w = l.f32();
	if (std::fabs(p[0]) > VER || std::fabs(p[1]) > 100.0 || std::fabs(p[2]) > VER) l.goed = false;
}
int rond(double v, double hooguit) { return static_cast<int>(std::lround(std::clamp(v, 0.0, hooguit))); }
}

/// Alleen wat vastzit: elke lijn 19 bytes, in een sluis 31.
void pak_lijnen(Schrijver& s, const MotorStaat& v) {
	int er = 0;
	for (int i = 0; i < TROSSEN; i++) er |= v.lijnen[i].vast << i;
	s.u8(er);
	for (const LijnStaat& q : v.lijnen) {
		if (!q.vast) continue;
		s.u8(int(q.bakboord) | q.recht << 1 | q.hand << 2 | q.sluis << 3 | q.om_paal << 4 | q.elders << 5 | q.zelf << 6);
		plek(s, q.wal);
		if (q.sluis) plek(s, q.om);
		s.u8(rond(q.straal * 100.0, 255.0)).u16(rond(q.lengte * 200.0, 65535.0)).u16(rond(q.spanning * 0.5, 65535.0)).u8(rond(q.worp * 255.0, 255.0));
	}
}

void lees_lijnen(Lezer& l, MotorStaat& v) {
	const int er = l.u8();
	if (er >> TROSSEN) l.goed = false;
	for (int i = 0; i < TROSSEN; i++) {
		LijnStaat& q = v.lijnen[i] = {};
		q.vast = er >> i & 1;
		if (!q.vast) continue;
		const int vlag = l.u8();
		q.bakboord = vlag & 1;
		q.recht = vlag & 2;
		q.hand = vlag & 4;
		q.sluis = vlag & 8;
		q.om_paal = vlag & 16;
		q.elders = vlag & 32;
		q.zelf = vlag & 64;
		plek(l, q.wal);
		if (q.sluis) plek(l, q.om);
		q.straal = l.u8() / 100.0;
		q.lengte = l.u16() / 200.0;
		q.spanning = l.u16() * 2.0;
		q.worp = l.u8() / 255.0;
	}
}

Bytes pak_tros(Bericht soort, const Tros& t) {
	Schrijver s;
	s.u8(soort).u8(t.soort).u8(t.wie).u8(t.motor).u8(t.lijn);
	plek(s, t.wal);
	plek(s, t.om);
	return s.u8(rond(t.straal * 100.0, 255.0)).b;
}

bool lees_tros(const Bytes& b, Tros& t) {
	Lezer l(b);
	l.u8();
	const int soort = l.u8();
	t.wie = l.u8();
	t.motor = l.u8();
	t.lijn = l.u8();
	plek(l, t.wal);
	plek(l, t.om);
	t.straal = l.u8() / 100.0;
	if (soort > Tros::LOSSER || t.motor >= MOTORBOTEN || t.lijn >= TROSSEN) return false;
	t.soort = static_cast<Tros::Soort>(soort);
	return l.goed && l.op();
}

Bytes pak_worp(Bericht soort, const Worp& w) {
	Schrijver s;
	s.u8(soort).u8(w.wie);
	for (const double g : w.p) s.f32(g);
	for (const double g : w.v) s.f32(g);
	return s.f32(w.wind[0]).f32(w.wind[1]).f32(w.oud).b;
}

bool lees_worp(const Bytes& b, Worp& w) {
	Lezer l(b);
	l.u8();
	w.wie = l.u8();
	for (double& g : w.p) g = l.f32();
	for (double& g : w.v) g = l.f32();
	for (double& g : w.wind) g = l.f32();
	w.oud = l.f32();
	return l.goed && l.op() && std::hypot(w.v[0], w.v[1], w.v[2]) <= WORP_HARD && std::hypot(w.wind[0], w.wind[1]) <= WORP_HARD && std::fabs(w.p[1]) < 50.0 && w.oud >= 0.0 && w.oud <= WORP_BLIJFT;
}

void pak(Schrijver& s, const AnkerStaat& v) {
	if (s.u8(v.fase | v.grond << 4); v.fase == 0) return;
	s.f32(v.ketting).f32(v.doel).f32(v.x).f32(v.z).f32(v.bodem).f32(v.lier).f32(v.krabt);
}

void lees(Lezer& l, AnkerStaat& v) {
	const int vlag = l.u8();
	v = {};
	if (vlag == 0) return;
	v.fase = vlag & 15;
	v.grond = vlag & 16;
	for (double* w : {&v.ketting, &v.doel, &v.x, &v.z, &v.bodem, &v.lier, &v.krabt}) *w = l.f32();
	if (v.fase < 1 || v.fase >= ANKER_FASEN || v.ketting < 0.0 || v.ketting > KETTING_MEEST || v.doel < 0.0 || v.doel > KETTING_MEEST || v.bodem < 0.0 || v.bodem > 100.0) l.goed = false;
}

Bytes pak_anker(int id, int motorboot) {
	Schrijver s;
	return s.u8(ANKER_VAN).u8(id).u8(motorboot).b;
}

bool lees_anker(const Bytes& b, int& id, int& motorboot) {
	Lezer l(b);
	l.u8();
	id = l.u8();
	motorboot = l.u8();
	return l.goed && l.op() && motorboot < MOTORBOTEN;
}

/// Hoe hard de boten van een speler duwen tegen die van een ander: langszij eraan vast, of er gewoon tegenaan.
constexpr double DUW_HARDST = 5.0e4, DRAAI_HARDST = 2.0e5;      // N en Nm
constexpr size_t DUWEN = 4;
void pak_duw(Schrijver& s, const Staat& v) {
	const size_t n = std::min(v.duw.size(), DUWEN);
	s.u8(static_cast<int>(n));
	for (size_t i = 0; i < n; i++) s.u8(v.duw[i].nr).klein(v.duw[i].x, DUW_HARDST).klein(v.duw[i].z, DUW_HARDST).klein(v.duw[i].draai, DRAAI_HARDST);
}

void lees_duw(Lezer& l, Staat& v) {
	v.duw.resize(std::min(static_cast<size_t>(l.u8()), DUWEN));
	for (Staat::Duw& d : v.duw) {
		d.nr = l.u8();
		d.x = l.klein(DUW_HARDST);
		d.z = l.klein(DUW_HARDST);
		d.draai = l.klein(DRAAI_HARDST);
	}
}

Bytes pak_landvast(int id) {
	Schrijver s;
	return s.u8(LANDVAST_VAN).u8(id).b;
}

bool lees_landvast(const Bytes& b, int& id) {
	Lezer l(b);
	l.u8();
	id = l.u8();
	return l.goed && l.op();
}

}  // namespace net
