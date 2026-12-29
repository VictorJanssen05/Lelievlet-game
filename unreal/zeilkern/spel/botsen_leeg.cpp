// Botsen met een boot waar niemand in zit. Ligt hij aan de kant, dan houden zijn landvasten hem tegen. Ligt hij midden op het water, dan gaat hij
// opzij naar gewicht en drijft hij uit. Bij samen zeilen rekent niemand zo'n boot uit; wie er het eerst tegenaan vaart doet dat, tot hij stilligt.
#include "botser.h"
#include "helling.h"
#include "samen.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double KANT_ZEIL = 1.0;      // m van het boord, voor een zeilboot
constexpr double MERKBAAR = 5e-4;      // m per rekenstap: minder rekken de landvasten van een afgemeerde boot
}

/// Is er wal of een steiger waar zijn landvasten aan vast kunnen zitten?
bool VletSpel::Binnen::Botser::aan_kant(const boten::Lichaam& l, double achter, double voor, double reik, const std::vector<Vorm>& rond) const {
	const Vector2 langs(std::cos(l.koers), std::sin(l.koers));
	for (int i = 0; i <= 10; i++) {
		const Vector2 q = l.naar + langs * lerpf(achter, voor, i / 10.0);
		if (b.plas.land_sdf(q.x, q.y) > -reik) return true;
		for (const Vorm& v : rond) if (wedstrijd::afstand_lijnstuk(q, v.a, v.b) < reik + v.r) return true;
	}
	return false;
}

bool VletSpel::Binnen::Botser::losse(int nr, const Vector2& p, double yaw, bool schouw) {
	Klaar niets = [](const boten::Lichaam&) {};
	afgemeerd(p, yaw, schouw, niets);
	Wie& w = alle.back();
	const double half = w.l.rand->ver();
	w.zwerft = !aan_kant(w.l, -half, half, 1.0 + KANT_ZEIL, b.vormen);
	if (!w.zwerft && !b.samen->doet_mee()) {
		alle.pop_back();
		return false;
	}
	if (w.zwerft) w.l.lijnen = 0.0;
	if (!b.samen->reken_ik(Slepen::LIGGER + nr)) w.slot = net::MOTORBOTEN + nr;
	w.klaar = [this, nr](const boten::Lichaam& q) {
		if (q.d_vaart != Vector2() || q.d_draait != 0.0 || q.d_plek.length() > MERKBAAR) b.slepen->stoot_ligger(nr, q);
	};
	return true;
}

/// Vaart hier nu iemand in?
bool VletSpel::Binnen::Botser::duwt_zelf(size_t i) const {
	const int m = alle[i].motor;
	if (m >= 0) return m == b.aan_stuur || b.samen->schipper(m);
	return i == 0 && !b.helling->droog() && b.vast == 0;
}

/// Mag deze boot opschuiven? Zo ja, dan is hij vanaf nu los als hij nergens aan vastzat, en van mij als hij van niemand was.
bool VletSpel::Binnen::Botser::gaat_mee(const Wie& w, const boten::Lichaam& q, bool door_mij) {
	const bool geduwd = q.d_vaart != Vector2() || q.d_draait != 0.0;
	if (w.slot >= 0) {
		if (!door_mij || !(geduwd || q.d_plek.length() > MERKBAAR)) return false;
		b.samen->duw_weg(w.slot);
	}
	if (w.zwerft && geduwd && w.motor >= 0) b.slepen->maak_los(Slepen::MOTOR + w.motor);
	return true;
}

}  // namespace vletspel
