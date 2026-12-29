// Berichten over de boten die van iedereen zijn: wie ze vaart, wie ze uitrekent en wat er achter wat hangt.
#include "afspraken.h"

namespace net {

Bytes pak_vaartuigen(const std::vector<Vaartuig>& lijst) {
	Schrijver s;
	s.u8(VAARTUIGEN).u8(static_cast<int>(lijst.size()));
	for (const Vaartuig& v : lijst) {
		s.u8(v.schipper).u8(v.rekent).u8(v.achter + 1).u8(int(v.bekend) | v.andersom << 1);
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
		v.achter = l.u8() - 1;
		if (v.achter >= BOTEN) l.goed = false;
		const int vlag = l.u8();
		v.bekend = vlag & 1;
		v.andersom = vlag & 2;
		if (v.bekend) lees(l, v.staat);
	}
	return l.goed && l.op() && lijst.size() <= BOTEN;
}

}  // namespace net
