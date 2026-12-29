// Berichten van samen zeilen in- en uitpakken. De eerste byte is altijd de soort.
#include "afspraken.h"

#include "../eigen/klus_spullen.h"
#include "../wal/lijf.h"

namespace net {

namespace {
constexpr double VER = 20000.0;      // m: verder weg is er geen kaart
constexpr double RIF_MEEST = 2.54;    // m doek om de giek
constexpr double ERF = 80.0;          // m: verder van de helling komt de botenkar niet
constexpr double HARDST = 60000.0;   // N in een sleeplijn
constexpr double SNEL = 60.0;        // m/s: harder gaat geen boot

constexpr int SOORTEN = vletspel::LijfStand::LAATSTE, SPULLEN = eigen::SPULLEN;

Schrijver begin(Bericht soort) {
	Schrijver s;
	s.u8(soort);
	return s;
}
Lezer open(const Bytes& b) {
	Lezer l(b);
	l.u8();
	return l;
}
bool klaar(const Lezer& l) { return l.goed && l.op(); }
void plek(Schrijver& s, double x, double y, double z) { s.f32(x).f32(y).f32(z); }
void plek(Lezer& l, double& x, double& y, double& z) {
	x = l.f32();
	y = l.f32();
	z = l.f32();
	if (std::fabs(x) > VER || std::fabs(z) > VER || std::fabs(y) > 100.0) l.goed = false;
}

}  // namespace

void pak(Schrijver& s, const MotorStaat& v) {
	plek(s, v.x, v.y, v.z);
	for (const double* as : {v.ax, v.ay}) for (int i = 0; i < 3; i++) s.klein(as[i], 1.0);
	for (const double w : {v.vx, v.vy, v.vz}) s.klein(w, SNEL);
	for (const double w : v.w) s.f32(w);
	pak_lijnen(s.u8(v.vast), v), pak(s, v.anker);
}

void lees(Lezer& l, MotorStaat& v) {
	plek(l, v.x, v.y, v.z);
	for (double* as : {v.ax, v.ay}) for (int i = 0; i < 3; i++) as[i] = l.klein(1.0);
	for (double* w : {&v.vx, &v.vy, &v.vz}) *w = l.klein(SNEL);
	for (double& w : v.w) w = l.f32();
	v.vast = l.u8() != 0, lees_lijnen(l, v), lees(l, v.anker);
	const auto lang = [](const double* a) { return a[0] * a[0] + a[1] * a[1] + a[2] * a[2]; };
	if (std::fabs(lang(v.ax) - 1.0) > 0.1 || std::fabs(lang(v.ay) - 1.0) > 0.1) l.goed = false;      // geen echte assen
}

void pak(Schrijver& s, const Staat& v) {
	const BootStaat& b = v.boot;
	s.f64(v.t);
	plek(s, b.x, b.y, b.z);
	for (const double h : {b.yaw, b.duik, b.helling, b.giek, b.fok, b.wind}) s.hoek(h);
	s.klein(b.vx, SNEL).klein(b.vz, SNEL).klein(b.draai, 10.0).klein(b.roer, 1.0).klein(b.mast, 1.0);
	s.u8(int(b.groot_op) | b.fok_op << 1 | b.onbemand << 2 | b.vast << 3 | v.te_voet << 4 | (v.motor >= 0) << 5 | (std::clamp(b.scouts, 2, 4) - 2) << 6);
	s.u8(static_cast<int>(std::lround(std::clamp(b.rif, 0.0, RIF_MEEST) * 50.0)) | b.stormfok << 7);      // per 2 cm
	s.u8((v.sleper < MOTORBOTEN ? v.sleper + 1 : 63) | b.wrikt << 6 | b.roeit << 7);
	(v.sleper >= MOTORBOTEN ? s.u16(v.sleper) : s).u8(b.nr);      // achter een zeilboot
	if (v.te_voet) {
		const LoperStaat& p = v.loper;
		plek(s, p.x, p.y, p.z);
		s.hoek(p.koers).klein(p.vaart, SNEL).klein(p.buk, 1.0).u8(p.soort).u8(p.spul + 1).u8((p.dek + 1) | (p.tros + 1) << 4);
	}
	s.u8(int(v.droog) | v.kaal << 1 | v.heeft_kar << 2 | v.kar.vrij << 3 | v.kar.vol << 4 | (v.loods + 1) << 5);
	if (v.heeft_kar) s.f32(v.kar.a).f32(v.kar.d).hoek(v.kar.hoek).u8(std::clamp(v.kar.helpers, 0, HELPERS_MEEST));
	if (v.motor >= 0) {
		s.u8(v.motor);
		pak(s, v.vaartuig);
	}
	const size_t n = std::min(v.mee.size(), static_cast<size_t>(MEE_MEEST));
	s.u8(static_cast<int>(n));
	for (size_t i = 0; i < n; i++) pak(s.u8(v.mee[i].first), v.mee[i].second);
	const size_t lijnen = std::min(v.trek.size(), static_cast<size_t>(MEE_MEEST));
	s.u8(static_cast<int>(lijnen));
	for (size_t i = 0; i < lijnen; i++) s.u8(v.trek[i].nr).klein(v.trek[i].x, HARDST).klein(v.trek[i].z, HARDST);
}

bool lees(Lezer& l, Staat& v) {
	BootStaat& b = v.boot;
	v.t = l.f64();
	plek(l, b.x, b.y, b.z);
	for (double* h : {&b.yaw, &b.duik, &b.helling, &b.giek, &b.fok, &b.wind}) *h = l.hoek();
	b.vx = l.klein(SNEL);
	b.vz = l.klein(SNEL);
	b.draai = l.klein(10.0);
	b.roer = l.klein(1.0);
	b.mast = l.klein(1.0);
	const int vlag = l.u8();
	b.groot_op = vlag & 1;
	b.fok_op = vlag & 2;
	b.onbemand = vlag & 4;
	b.scouts = std::min(2 + (vlag >> 6), 4);
	b.vast = vlag & 8;
	v.te_voet = vlag & 16;
	const int zeil = l.u8();
	b.rif = (zeil & 127) / 50.0;
	b.stormfok = zeil & 128;
	const int riemen = l.u8();
	v.sleper = (riemen & 63) == 63 ? l.u16() : (riemen & 63) - 1;
	b.wrikt = riemen & 64, b.nr = l.u8();
	b.roeit = riemen & 128;
	if (v.te_voet) {
		LoperStaat& p = v.loper;
		plek(l, p.x, p.y, p.z);
		p.koers = l.hoek();
		p.vaart = l.klein(SNEL);
		p.buk = l.klein(1.0);
		p.soort = l.u8();
		p.spul = l.u8() - 1;
		p.dek = l.u8(), p.tros = (p.dek >> 4) - 1, p.dek = (p.dek & 15) - 1;
		if (p.tros >= TROSSEN || p.soort > SOORTEN || p.spul >= SPULLEN || p.dek >= MOTORBOTEN) l.goed = false;
	}
	const int wal = l.u8();
	v.droog = wal & 1;
	v.kaal = wal & 2;
	v.heeft_kar = wal & 4;
	v.kar = {};
	v.kar.vrij = wal & 8;
	v.kar.vol = wal & 16;
	v.loods = (wal >> 5) - 1;
	if (v.loods >= LOODSPLEKKEN) l.goed = false;
	if (v.heeft_kar) {
		v.kar.a = l.f32();
		v.kar.d = l.f32();
		v.kar.hoek = l.hoek();
		v.kar.helpers = l.u8();
		if (std::fabs(v.kar.a) > ERF || std::fabs(v.kar.d) > ERF || v.kar.helpers > HELPERS_MEEST) l.goed = false;
	}
	v.motor = -1;
	if (vlag & 32) {
		v.motor = l.u8();
		lees(l, v.vaartuig);
	}
	if (v.motor >= MOTORBOTEN) l.goed = false;
	v.mee.resize(std::min(static_cast<size_t>(l.u8()), static_cast<size_t>(MEE_MEEST)));
	for (auto& [nr, m] : v.mee) {
		nr = l.u8();
		lees(l, m);
		if (nr >= BOTEN) l.goed = false;
	}
	v.trek.resize(std::min(static_cast<size_t>(l.u8()), static_cast<size_t>(MEE_MEEST)));
	for (Staat::Trek& t : v.trek) {
		t.nr = l.u8();
		t.x = l.klein(HARDST);
		t.z = l.klein(HARDST);
	}
	return l.goed;
}

Bytes pak_hallo(const Hallo& h) { return begin(HALLO).u16(h.versie).tekst(h.spelversie).tekst(h.naam).tekst(h.sleutel).tekst(h.zelfde).u8(h.boot).b; }
std::string versie_zin(const std::string& jij, const std::string& ander) {
	const int j = std::atoi(jij.c_str()), a = std::atoi(ander.c_str());
	if (j == a) return "Jullie hebben niet dezelfde versie van het spel. Werk het allebei bij.";
	return j < a ? "Jij hebt een oudere versie van het spel. Werk jouw spel bij." : "Dit spel draait op een oudere versie. De ander moet het spel bijwerken.";
}

bool lees_hallo(const Bytes& b, Hallo& h) {
	Lezer l = open(b);
	h.versie = l.u16();
	if (h.versie != VERSIE) return l.goed;      // de rest kan er anders uitzien
	h.spelversie = l.tekst(40);
	h.naam = l.tekst(200);
	h.sleutel = l.tekst(64);
	h.zelfde = l.tekst(64);
	h.boot = l.u8();
	return klaar(l);
}

Bytes pak_welkom(const Welkom& w) { return begin(WELKOM).u8(w.id).u8(w.gebied).u8(int(w.race) | w.beheerder << 1).tekst(w.spelnaam).f32(w.wind.bft).f32(w.wind.van).b; }
bool lees_welkom(const Bytes& b, Welkom& w) {
	Lezer l = open(b);
	w.id = l.u8();
	w.gebied = l.u8();
	const int vlag = l.u8();
	w.race = vlag & 1;
	w.beheerder = vlag & 2;
	w.spelnaam = l.tekst(200);
	w.wind.bft = l.f32();
	w.wind.van = l.f32();
	return klaar(l);
}

Bytes pak_spelers(const std::vector<Speler>& lijst) {
	Schrijver s = begin(SPELERS);
	s.u8(static_cast<int>(lijst.size()));
	for (const Speler& p : lijst) s.u8(p.id).tekst(p.naam).u8(p.boot).u8(p.plek).u8(p.beheerder).u8(p.ponton + 1).u8(p.oefening).u16(p.beurt);
	return s.b;
}
bool lees_spelers(const Bytes& b, std::vector<Speler>& lijst) {
	Lezer l = open(b);
	lijst.resize(static_cast<size_t>(l.u8()));
	for (Speler& p : lijst) {
		p.id = l.u8();
		p.naam = l.tekst(200);
		p.boot = l.u8();
		p.plek = l.u8();
		p.beheerder = l.u8() != 0;
		p.ponton = l.u8() - 1;
		p.oefening = l.u8();
		p.beurt = l.u16();
	}
	return klaar(l);
}

Bytes pak_wind(const Wind& w) { return begin(WIND).f32(w.bft).f32(w.van).b; }
bool lees_wind(const Bytes& b, Wind& w) {
	Lezer l = open(b);
	w.bft = l.f32();
	w.van = l.f32();
	return klaar(l);
}

Bytes pak_wedloop(const Wedloop& w) {
	Schrijver s = begin(WEDLOOP);
	s.u8(w.fase).u8(w.soort).u16(w.ronde).u16(w.aftellen).u8(w.zelf_start).f64(w.start_t).u8(static_cast<int>(w.vaarders.size()));
	for (const Wedloop::Vaarder& v : w.vaarders) s.u8(v.id).u8(v.poort).f32(v.tijd).u8(v.gestopt).tekst(v.naam);
	return s.b;
}
bool lees_wedloop(const Bytes& b, Wedloop& w) {
	Lezer l = open(b);
	const int fase = l.u8();
	if (fase > Wedloop::UITSLAG) return false;
	w.fase = static_cast<Wedloop::Fase>(fase);
	w.soort = l.u8();
	w.ronde = l.u16();
	w.aftellen = l.u16();
	w.zelf_start = l.u8() != 0;
	w.start_t = l.f64();
	w.vaarders.resize(static_cast<size_t>(l.u8()));
	for (Wedloop::Vaarder& v : w.vaarders) {
		v.id = l.u8();
		v.poort = l.u8();
		v.tijd = l.f32();
		v.gestopt = l.u8() != 0;
		v.naam = l.tekst(200);
	}
	return klaar(l);
}

Bytes pak_sluizen(const std::vector<Sluisstand>& lijst) {
	Schrijver s = begin(SLUIZEN);
	s.u8(static_cast<int>(lijst.size()));
	for (const Sluisstand& v : lijst) s.u8(v.kant).f64(v.toen);
	return s.b;
}
bool lees_sluizen(const Bytes& b, std::vector<Sluisstand>& lijst) {
	Lezer l = open(b);
	lijst.resize(static_cast<size_t>(l.u8()));
	for (Sluisstand& v : lijst) {
		v.kant = l.u8() & 1;
		v.toen = l.f64();
	}
	return klaar(l) && lijst.size() <= SLUIZEN_MEEST;
}

Bytes pak_kar(const Kar& k) { return begin(KAR).u8(k.wie).f32(k.d).b; }
bool lees_kar(const Bytes& b, Kar& k) {
	Lezer l = open(b);
	k.wie = l.u8();
	k.d = l.f32();
	return klaar(l);
}

Bytes pak_wens(const Wens& w) { return begin(WENS).u8(w.soort).u8(w.nr).f64(w.a).f32(w.b).u16(w.ronde).b; }
bool lees_wens(const Bytes& b, Wens& w) {
	Lezer l = open(b);
	const int soort = l.u8();
	if (soort > Wens::LANDVAST) return false;
	w.soort = static_cast<Wens::Soort>(soort);
	w.nr = l.u8();
	w.a = l.f64();
	w.b = l.f32();
	w.ronde = l.u16();
	return klaar(l);
}

Bytes pak_roep(int id, int nr) { return begin(ROEP_VAN).u8(id).u8(nr).b; }
bool lees_roep(const Bytes& b, int& id, int& nr) {
	Lezer l = open(b);
	id = l.u8();
	nr = l.u8();
	return klaar(l) && nr < ROEPEN_MEEST;
}

Bytes pak_zin(Bericht soort, const std::string& zin) { return begin(soort).tekst(zin).b; }
std::string lees_zin(const Bytes& b) {
	Lezer l = open(b);
	const std::string t = l.tekst(1000);
	return klaar(l) ? t : "";
}

}  // namespace net
