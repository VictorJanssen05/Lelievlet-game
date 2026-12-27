// De pas in- en uitpakken.
#include "pas.h"

#include "../eigen/ontvangst.h"
#include "../eigen/zeiler.h"

namespace net {

namespace {
constexpr double VER = 4.0;            // m: verder zit er niets aan een vlet
constexpr double HOEK = 1.6;           // rad
constexpr int MAX_PLEKKEN = 40, MAX_DEUKEN = 14;      // zoals eigen::keur

/// Wat een plek en een deuk allebei hebben.
template <class T> void kop(Schrijver& s, const T& q) {
	s.u16(q.id & 0xFFFF).ruw(static_cast<uint32_t>(q.zaad));
	for (const double v : {q.p.x, q.p.y, q.p.z}) s.klein(v, VER);
	for (const double v : {q.n.x, q.n.y, q.n.z}) s.klein(v, 1.0);
	s.u8(static_cast<int>(std::lround(std::clamp(q.r, 0.0, 0.5) * 500.0)));
}
template <class T> void kop(Lezer& l, T& q) {
	q.id = l.u16();
	q.zaad = static_cast<int>(l.ruw<uint32_t>() % 100000u);
	for (double* v : {&q.p.x, &q.p.y, &q.p.z}) *v = l.klein(VER);
	for (double* v : {&q.n.x, &q.n.y, &q.n.z}) *v = l.klein(1.0);
	q.r = l.u8() / 500.0;
}
}

Bytes pak_pas(Bericht soort, int id, const Pas& p) {
	Schrijver s;
	s.u8(soort).u8(id);
	const eigen::Zeiler& z = p.zeiler;
	s.u8(z.gekozen).u8(z.huid).u8(z.haar).u8(z.jas).u8(z.broek).u8(z.wie).u8(p.stoot);
	const eigen::EigenVlet& v = p.vlet;
	s.u8(v.er);
	if (!v.er) return s.b;
	s.tekst(v.naam).tekst(v.nummer).u8(v.beslag).u8(static_cast<int>(std::lround(std::clamp(v.vuil, 0.0, 1.0) * 20.0)));      // vuil per twintigste, dan verandert de pas niet steeds
	const int plekken = std::min<int>(MAX_PLEKKEN, static_cast<int>(v.plekken.size())), deuken = std::min<int>(MAX_DEUKEN, static_cast<int>(v.deuken.size()));
	s.u8(plekken);
	for (int i = 0; i < plekken; i++) {
		const eigen::SchadePlek& q = v.plekken[i];
		kop(s, q);
		s.u8(q.zone).u8(q.soort | q.gaaf << 4).u8(q.stap).u8(static_cast<int>(std::lround(std::clamp(q.ernst, 0.0, 1.0) * 100.0))).klein(q.hoek, HOEK);
	}
	s.u8(deuken);
	for (int i = 0; i < deuken; i++) {
		kop(s, v.deuken[i]);
		s.u16(static_cast<int>(std::lround(std::clamp(v.deuken[i].diep, 0.0, 0.5) * 1e5)));
	}
	return s.b;
}

bool lees_pas(const Bytes& b, int& id, Pas& p) {
	Lezer l(b);
	l.u8();
	id = l.u8();
	p = {};
	eigen::Zeiler& z = p.zeiler;
	z.gekozen = l.u8() != 0;
	for (int* k : {&z.huid, &z.haar, &z.jas, &z.broek, &z.wie}) *k = l.u8();
	eigen::keur(z);
	p.stoot = std::min(l.u8(), 2);
	eigen::EigenVlet& v = p.vlet;
	v.er = l.u8() != 0;
	if (!v.er) return l.goed && l.op();
	v.naam = eigen::nette_bootnaam(nette_tekst(l.tekst(200), eigen::NAAM_LANG + 1));      // een te lange naam blijft te lang en wordt dus afgekeurd
	v.nummer = l.tekst(4);
	v.beslag = l.u8();
	v.vuil = std::min(l.u8() / 20.0, 1.0);
	if (!l.goed || !eigen::nummer_mag(v.nummer) || v.beslag >= eigen::KLEUR_AANTAL) return false;
	const int plekken = l.u8();
	if (plekken > MAX_PLEKKEN) return false;
	for (int i = 0; i < plekken && l.goed; i++) {
		eigen::SchadePlek q;
		kop(l, q);
		const int zone = l.u8(), soort = l.u8(), stap = l.u8();
		if (zone >= eigen::LAK || (soort & 15) > eigen::SCHUUR || stap > eigen::GRONDEN) return false;
		q.zone = static_cast<eigen::Zone>(zone);
		q.soort = static_cast<eigen::Soort>(soort & 15);
		q.gaaf = soort >> 4 == 1;
		q.stap = static_cast<eigen::Stap>(stap);
		q.ernst = l.u8() / 100.0;
		q.hoek = l.klein(HOEK);
		v.plekken.push_back(q);
	}
	const int deuken = l.u8();
	if (deuken > MAX_DEUKEN) return false;
	for (int i = 0; i < deuken && l.goed; i++) {
		eigen::Deuk q;
		kop(l, q);
		q.diep = l.u16() / 1e5;
		v.deuken.push_back(q);
	}
	eigen::keur(v);
	return l.goed && l.op();
}

std::string platte_naam(const std::string& naam) {
	std::string uit;
	for (const char c : naam) if (c != ' ') uit += c >= 'A' && c <= 'Z' ? static_cast<char>(c + 32) : c;
	return uit;
}

}  // namespace net
