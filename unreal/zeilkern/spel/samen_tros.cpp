// De landvasten van de Avontuur bij samen zeilen. Wie het schip uitrekent stuurt hoe elke lijn vastzit, en iedereen tekent dat na. Legt iemand anders op
// het dek een lijn, dan gaat dat via de server naar wie het schip uitrekent (net::Tros): die voelt de trekkracht.
#include "samen.h"
#include "slepen.h"

namespace vletspel {

namespace {
constexpr double HOUD = 2.0;       // s
constexpr double OP = 24.0;        // m: zo ver uitgelopen en dan los, dan was de tros op (TROS in boten/trossen.cpp)
constexpr double EVEN = 0.35;      // s: zo lang werkt een bericht om te trekken of te vieren door
constexpr double REIK = 16.0;      // m van de bolder aan boord tot de paal: verder weg kwam het bericht te laat
Vector3 punt(const double (&p)[3]) { return Vector3(p[0], p[1], p[2]); }
void punt(const Vector3& p, double (&uit)[3]) {
	uit[0] = p.x;
	uit[1] = p.y;
	uit[2] = p.z;
}
}  // namespace

void lijnen_naar(const boten::Trossen& t, net::MotorStaat& uit) {
	for (size_t i = 0; i < t.lijnen.size() && i < net::TROSSEN; i++) {
		const boten::Trossen::Lijn& l = t.lijnen[i];
		net::LijnStaat& q = uit.lijnen[i] = {};
		q.vast = l.vast;
		if (!l.vast) continue;
		q.recht = l.thuis_bolder.distance_to(l.thuis_uit) > 0.05 && l.bolder.distance_to(l.uit) < 0.05;
		q.bakboord = q.recht ? l.bolder.z < 0.0 : l.bolder.z * l.thuis_bolder.z < 0.0;
		q.hand = l.hand;
		q.sluis = l.in_sluis;
		q.om_paal = l.om_paal;
		q.elders = l.elders;
		q.zelf = l.zelf;
		punt(l.wal, q.wal);
		punt(l.om, q.om);
		q.straal = l.straal;
		q.lengte = l.lengte;
		q.spanning = l.spanning;
		q.worp = l.worp;
	}
}

void VletSpel::Binnen::Samen::lijnen_van(int nr, const net::MotorStaat& s) {
	const Motorplek& m = b.motorboten[static_cast<size_t>(nr)];
	boten::Wachtschip* w = m.wacht();
	if (!w) return;
	for (size_t i = 0; i < w->trossen.lijnen.size() && i < net::TROSSEN; i++) {
		boten::Trossen::Lijn& l = w->trossen.lijnen[i];
		const net::LijnStaat& q = s.lijnen[i];
		if (!q.vast) {
			if (l.vast && l.hand && l.lengte > OP) w->trossen.uitgelopen = static_cast<int>(i);
			if (l.vast) w->trossen.los(static_cast<int>(i));
			l.om_palen.vergeet();
			continue;
		}
		boten::Trossen::kant_op(l, q.bakboord ? -1.0 : 1.0, q.recht);
		l.vast = true;
		l.hand = q.hand;
		l.in_sluis = q.sluis;
		l.om_paal = q.om_paal;
		l.elders = q.elders;
		l.zelf = q.zelf;
		l.wal = punt(q.wal);
		l.om = punt(q.om);
		l.straal = q.straal;
		l.lengte = q.lengte;
		l.spanning = q.spanning;
		l.worp = q.worp;
		if (l.worp < 1.0) l.om_palen.vergeet();
		else l.om_palen.volg(w->trossen.palen, m.boot->houding() * l.uit + m.boot->plek(), l.wal);      // de bochten om andere palen vindt ieder zelf
	}
}

bool VletSpel::Binnen::Samen::neem_lijnen(int nr) {
	if (reken_ik(Slepen::MOTOR + nr)) return true;
	if (b.motorboten[static_cast<size_t>(nr)].volgt || !vraag_motor(nr)) return false;
	houd_tot = nu() + HOUD;
	return true;
}

/// Iemand op het dek van het schip dat ik uitreken gooide een lijn, of maakte er een los.
void VletSpel::Binnen::Samen::volg_trossen() {
	for (; !klant.trossen.empty(); klant.trossen.pop_front()) {
		const net::Tros t = klant.trossen.front();
		const net::Speler* s = klant.zoek(t.wie);
		if (!s || race() || t.motor >= static_cast<int>(b.motorboten.size()) || !reken_ik(Slepen::MOTOR + t.motor)) continue;
		Motorplek& m = b.motorboten[static_cast<size_t>(t.motor)];
		boten::Wachtschip* w = m.boot->wachtschip();
		if (!w || t.lijn >= static_cast<int>(w->trossen.lijnen.size())) continue;
		const boten::Trossen::Lijn& l = w->trossen.lijnen[static_cast<size_t>(t.lijn)];
		std::string zin;
		if (t.soort == net::Tros::STRAKKER || t.soort == net::Tros::LOSSER) {
			w->verstel(t.lijn, t.soort == net::Tros::STRAKKER ? 1.0 : -1.0, EVEN);
			continue;
		}
		if (t.soort == net::Tros::LOS || t.soort == net::Tros::THUIS) {
			if (l.vast == (t.soort == net::Tros::LOS)) zin = w->wissel_lijn(t.lijn, b.ligging(m));
		} else if (!l.vast) {
			const Vector3 bolder = w->plek() + w->houding() * l.thuis_bolder, wal = punt(t.wal);
			if (std::hypot(bolder.x - wal.x, bolder.z - wal.z) < REIK) zin = w->leg_om(t.lijn, wal, t.straal, t.soort == net::Tros::SLUIS, punt(t.om));
		}
		if (!zin.empty()) melding = s->naam + ": " + zin;
	}
}

}  // namespace vletspel
