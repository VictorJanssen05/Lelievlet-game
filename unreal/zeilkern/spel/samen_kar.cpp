// Wat je bij samen zeilen van jezelf stuurt, en de botenkar en de loods delen: er is een kar, en de server houdt bij wie hem heeft
// (scripts/net/net_voet.gd en gameplay/helling_mode.gd). Wie hem heeft rekent hem uit, net als alleen varen; de anderen kijken mee.
#include "helling.h"
#include "klus.h"
#include "samen.h"

namespace vletspel {

using helling::Stand;

namespace {
constexpr double DEUR_ZICHT = 6.0;         // m: zo dicht bij de loods schuift iemand de deuren open, zoals in helling/erf.cpp
}
static_assert(helling::D_ONDER == -2.0 && net::LOODSPLEKKEN == helling::PLEKKEN, "zoals in net/afspraken.h");

net::MotorStaat motor_staat(const boten::Motorboot& m) {
	net::MotorStaat u;
	const boten::Motorboot::Stand s = m.los();
	u.x = s.plek.x;
	u.y = s.plek.y;
	u.z = s.plek.z;
	const Vector3 x = s.basis.kolom(0), y = s.basis.kolom(1), v = m.snelheid();
	const double ax[3] = {x.x, x.y, x.z}, ay[3] = {y.x, y.y, y.z};
	std::copy(ax, ax + 3, u.ax);
	std::copy(ay, ay + 3, u.ay);
	u.vx = v.x;
	u.vy = v.y;
	u.vz = v.z;
	std::copy(s.w, s.w + boten::WAARDEN, u.w);
	u.vast = m.vast;
	if (const auto* w = dynamic_cast<const boten::Wachtschip*>(&m)) lijnen_naar(w->trossen, u);
	if (const auto* w = dynamic_cast<const boten::Wachtschip*>(&m)) {
		const boten::Anker& a = w->anker;
		u.anker = {a.fase, a.grond, a.ketting, a.doel, a.plek.x, a.plek.y, a.bodem, a.lier, a.krabt};
	}
	return u;
}
static_assert(boten::WAARDEN == 8, "net::MotorStaat::w heeft er evenveel");

net::Staat VletSpel::Binnen::Samen::mijn() const {
	net::Staat s;
	BoatPhysics& v = b.vlet;
	const Vector3 snel = v.get_world_velocity();
	const SailCloth& f = v.jib_cloth;
	const Vector3 onderlijk = f.pos[f.nu] - f.pos[0];
	s.t = b.env.sim_time;
	s.boot = {b.boot_nr, v.pos.x, v.pos.y, v.pos.z, v.yaw, v.pitch, v.phi, snel.x, snel.z, v.r, v.main_cloth.boom_angle * clampf(v.main_hoist, 0.0, 1.0) - b.roeier.giek_opzij(b.wrikker.giek_opzij()), std::atan2(getal(onderlijk.z), -getal(onderlijk.x)), v.rudder, -b.loef,
			b.plat, v.main_hoist > 0.5, v.jib_hoist > 0.5, b.vast != 0, b.te_voet || b.aan_stuur >= 0, b.bezig() ? 3 : b.scouts, v.main_cloth.rif_m, v.stormfok, ja(b.invoer["wrikstand"]) && !b.te_voet, ja(b.invoer["roeistand"])};
	s.te_voet = b.te_voet;
	if (b.te_voet) s.loper = mijn_loper();
	const int m = mijn_motor;
	if (m >= 0 && !b.motorboten[m].volgt) {
		s.motor = m;
		s.vaartuig = motor_staat(*b.motorboten[m].boot);
		s.vaartuig.w[boten::W_DEUR] = b.motorboten[m].maten;
	}
	s.sleper = naar_net(b.sleper);
	mijn_sleep(s);
	const Helling& h = *b.helling;
	s.droog = h.droog();
	s.kaal = h.kaal();
	s.loods = h.erf.plek;
	s.heeft_kar = mijn_kar;
	if (mijn_kar) {
		const helling::Stand k = h.erf.vrij ? h.erf.kar : helling::Stand{helling::SLIP_A, h.kar.d, 0.0};
		s.kar = {h.erf.vrij, h.kar.vast, k.a, k.d, k.hoek, h.hulp.bezig()};
	}
	return s;
}

/// Voor elk beeld: waar de kar is als een ander hem heeft, of waar hij bleef staan, en wie er in de loods staan.
void VletSpel::Binnen::Samen::volg_kar() {
	Helling& h = *b.helling;
	if (!h.er || race()) return;
	const bool bezet = klant.kar.wie != 0 && klant.kar.wie != klant.welkom.id;
	const net::Speler* wie = bezet ? klant.zoek(klant.kar.wie) : nullptr;
	if (bezet && mijn_kar && klant.kar_versie > kar_vraag) {      // net te laat
		mijn_kar = false;
		h.te_laat();
		melding = (wie ? wie->naam : std::string("Iemand")) + " was net iets eerder bij de kar";
	}
	h.buren.clear();
	for (const Ander& a : anderen) {
		if (!a.er || a.toen.loods < 0) continue;
		const net::Speler* s = klant.zoek(a.id);
		const helling::Plek f = helling::voorkant(helling::LOODS_PLEK[a.toen.loods].hoek);
		const bool boeg_achter = std::cos(a.toen.boot.yaw - GD_PI * 0.5 + h.t.koers(f.a, f.d)) > 0.0;
		h.buren.push_back({a.toen.loods, boeg_achter, a.toen.boot.nr < b.vloot->aantal && (*b.vloot)[a.toen.boot.nr].schouw, s ? s->naam : "een ander"});
	}
	if (!bezet || mijn_kar) {
		h.ander = {};
		if (!mijn_kar && klant.kar.wie == 0 && klant.kar_versie != kar_gezien) h.zet_kar(klant.kar.d);
		kar_gezien = klant.kar_versie;
		return;
	}
	Helling::Ander& k = h.ander;
	k.er = true;
	k.naam = wie ? wie->naam : "Iemand anders";
	const auto a = std::find_if(anderen.begin(), anderen.end(), [&](const Ander& q) { return q.id == klant.kar.wie; });
	if (a == anderen.end() || !a->er || !a->toen.heeft_kar) return;
	const net::KarStaat& s = a->toen.kar;
	const helling::Plek f = helling::voorkant(s.hoek);
	if (k.vrij && s.vrij) k.gereden += (s.a - k.kar.a) * f.a + (s.d - k.kar.d) * f.d;
	k.kar = {s.a, s.d, s.hoek};
	k.vrij = s.vrij;
	k.vol = s.vol;
	k.trekt = !s.vrij && a->toen.te_voet && a->toen.loper.soort == LijfStand::TREK;
	k.duwt = s.vrij && a->toen.te_voet && a->toen.loper.soort == LijfStand::DUW;
	k.helpers = k.trekt || k.duwt ? s.helpers : 0;
	k.vaart = a->toen.loper.vaart;
	h.zet_kar(s.vrij ? helling::D_BOVEN : clampf(s.d, helling::D_BOVEN, helling::D_ONDER));
	if (s.vrij && s.a < 19.0 && helling::afstand({s.a, s.d}, {helling::LOODS_A1, -15.7}) < DEUR_ZICHT) h.t.deur_open = true;
}

/// Na elk beeld: heb je de kar net gepakt of teruggegeven, zeg het de server.
void VletSpel::Binnen::Samen::meld_kar() {
	const Helling& h = *b.helling;
	const bool nu_mijn = h.heeft_kar();
	if (nu_mijn == mijn_kar) return;
	mijn_kar = nu_mijn;
	kar_vraag = klant.kar_versie;
	klant.wens({net::Wens::KAR, nu_mijn ? 1 : 0, h.kar.d, 0.0, 0});
}

}  // namespace vletspel
