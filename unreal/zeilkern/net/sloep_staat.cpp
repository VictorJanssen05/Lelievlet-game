// Uitleg staat in sloep_staat.h.
#include "sloep_staat.h"

namespace net {

namespace {
constexpr double VER = 20000.0, SNEL = 10.0, SLAG = 3.0;      // m, m/s en rad/s
constexpr int MENSEN = 8;
}

Bytes pak_sloepen(int soort, const SloepenStaat& v) {
	Schrijver s;
	const size_t n = std::min<size_t>(v.lijst.size(), SLOEPEN_MEEST);
	s.u8(soort).f64(v.t).u8(static_cast<int>(n));
	for (size_t i = 0; i < n; i++) {
		const SloepStaat& q = v.lijst[i];
		s.u8(q.nr).u8(q.rondje).u8(q.fase).u8(q.sluis).f32(q.m).f32(q.lig).f32(q.x).f32(q.z).hoek(q.yaw).klein(q.vaart, SNEL).klein(q.draait, SLAG).u8(q.zin).u8(q.wie);
	}
	return s.b;
}

bool lees_sloepen(const Bytes& b, SloepenStaat& v) {
	Lezer l(b);
	l.u8();
	v.t = l.f64();
	const int n = l.u8();
	if (n > SLOEPEN_MEEST) return false;
	v.lijst.assign(static_cast<size_t>(n), {});
	for (SloepStaat& q : v.lijst) {
		q.nr = l.u8(), q.rondje = l.u8(), q.fase = l.u8(), q.sluis = l.u8();
		q.m = l.f32(), q.lig = l.f32(), q.x = l.f32(), q.z = l.f32();
		q.yaw = l.hoek(), q.vaart = l.klein(SNEL), q.draait = l.klein(SLAG);
		q.zin = l.u8(), q.wie = l.u8();
		if (q.nr < 1 || q.rondje >= SLOEP_RONDES || q.fase >= SLOEP_FASEN || q.sluis > 2 || q.wie >= MENSEN) return false;
		if (q.m < 0.0 || q.m > VER || std::fabs(q.lig) > VER || std::fabs(q.x) > VER || std::fabs(q.z) > VER) return false;
	}
	return l.goed && l.op();
}

}  // namespace net
