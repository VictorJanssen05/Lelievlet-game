// Berichten over de boten die van iedereen zijn: wie ze vaart, wie ze uitrekent en wat er achter wat hangt.
#include "afspraken.h"

namespace net {

Bytes pak_vaartuigen(const std::vector<Vaartuig>& lijst) {
	Schrijver s;
	s.u8(VAARTUIGEN).u8(static_cast<int>(lijst.size()));
	for (const Vaartuig& v : lijst) {
		s.u8(v.schipper).u8(v.rekent).u16(v.achter + 1).u8(v.plaats).u8(int(v.bekend) | v.andersom << 1);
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
		if (v.bekend) lees(l, v.staat);
	}
	return l.goed && l.op() && lijst.size() <= BOTEN;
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
