// Berichten over de boten die van iedereen zijn: wie ze vaart, wie ze uitrekent en wat er achter wat hangt.
#include "afspraken.h"

namespace net {

Bytes pak_vaartuigen(const std::vector<Vaartuig>& lijst) {
	Schrijver s;
	s.u8(VAARTUIGEN).u8(static_cast<int>(lijst.size()));
	for (const Vaartuig& v : lijst) {
		s.u8(v.schipper).u8(v.rekent).u16(v.achter + 1).u8(v.plaats).u8(int(v.bekend) | v.andersom << 1).u8(v.langs + 1);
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
		v.achter = l.u16() - 1;
		v.plaats = l.u8();
		const int vlag = l.u8();
		v.bekend = vlag & 1;
		v.andersom = vlag & 2;
		v.langs = l.u8() - 1;
		if (v.langs >= MOTORBOTEN) l.goed = false;
		if (v.bekend) lees(l, v.staat);
	}
	return l.goed && l.op() && lijst.size() <= BOTEN;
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

Bytes pak_lijn(int id, int motorboot) {
	Schrijver s;
	return s.u8(LIJN_VAN).u8(id).u16(motorboot + 1).b;
}

bool lees_lijn(const Bytes& b, int& id, int& motorboot) {
	Lezer l(b);
	l.u8();
	id = l.u8();
	motorboot = l.u16() - 1;
	return l.goed && l.op();
}

Bytes pak_langs(int id, int motorboot) {
	Schrijver s;
	return s.u8(LANGS_VAN).u8(id).u8(motorboot + 1).b;
}

bool lees_langs(const Bytes& b, int& id, int& motorboot) {
	Lezer l(b);
	l.u8();
	id = l.u8();
	motorboot = l.u8() - 1;
	return l.goed && l.op() && motorboot < MOTORBOTEN;
}

/// Wat er langszij ligt in de stand van een speler: aan zijn zeilboot, en hoe hard zijn motorboot tegen een ander duwt.
constexpr double DUW_HARDST = 5.0e4, DRAAI_HARDST = 2.0e5;      // N en Nm
constexpr size_t DUWEN = 2;
void pak_duw(Schrijver& s, const Staat& v) {
	const size_t n = std::min(v.duw.size(), DUWEN);
	s.u8(v.langs + 1).u8(static_cast<int>(n));
	for (size_t i = 0; i < n; i++) s.u16(v.duw[i].nr).klein(v.duw[i].x, DUW_HARDST).klein(v.duw[i].z, DUW_HARDST).klein(v.duw[i].draai, DRAAI_HARDST);
}

void lees_duw(Lezer& l, Staat& v) {
	v.langs = l.u8() - 1;
	if (v.langs >= MOTORBOTEN) l.goed = false;
	v.duw.resize(std::min(static_cast<size_t>(l.u8()), DUWEN));
	for (Staat::Duw& d : v.duw) {
		d.nr = l.u16();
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
