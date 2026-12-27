// Welke boten dichtbij genoeg zijn, en wat hun golven met de vlet doen.
#include "golfburen.h"

#include <algorithm>

namespace vletspel {

static constexpr double ZIE = 70.0, VOEL = 45.0;      // m: verder weg vallen hun golven buiten beeld, of zijn ze onmeetbaar klein
static constexpr double VAART_MIN = 0.3;                   // m/s
static constexpr int ELKE = 6;                        // rekenstappen tussen twee keer meten; ertussen loopt het vloeiend

Hekgolf& VletSpel::Binnen::Golfburen::volg() {
	const double t = b.beeld.tijd;
	const Houding& vlet = b.beeld.boot;
	const Vector3 vv = b.vlet.get_world_velocity();
	const Punt hier = b.aan_stuur >= 0 ? b.motor_beeld[b.aan_stuur].boot.plek : vlet.plek;
	struct Dichtbij { double ver; const Hekgolf* hek; };
	std::vector<Dichtbij> lijst;
	onder_vlet.clear();
	const auto erbij = [&](const Hekgolf& h, double x, double z) {
		lijst.push_back({std::hypot(x - hier.x, z - hier.z), &h});
		if (&h != &b.hek && std::hypot(x - vlet.plek.x, z - vlet.plek.z) < VOEL) onder_vlet.push_back(&h);
	};
	boten.resize(b.anderen.size());
	for (size_t i = 0; i < boten.size(); i++) {
		Boot& a = boten[i];
		const Punt& p = b.anderen[i].boot.plek;
		if (std::hypot(p.x - hier.x, p.z - hier.z) > ZIE) {
			a.t = -1.0;
			a.hek.vergeet();
			continue;
		}
		a.hek.neem_patroon(b.hek);
		if (a.t < 0.0 || std::hypot(p.x - a.x, p.z - a.z) > 5.0) a.vx = a.vz = 0.0;
		else if (t > a.t + 1e-4) {      // op het net komt alleen de plek binnen, dus daar volgt de vaart uit
			const double f = 1.0 - std::exp(-(t - a.t) / 0.3);
			a.vx += ((p.x - a.x) / (t - a.t) - a.vx) * f;
			a.vz += ((p.z - a.z) / (t - a.t) - a.vz) * f;
		}
		a.x = p.x; a.z = p.z; a.t = t;
		a.hek.volg(p.x, p.z, a.vx, a.vz, t);
		if (std::hypot(a.vx, a.vz) > VAART_MIN) erbij(a.hek, p.x, p.z);
	}
	for (int k = 0; k < static_cast<int>(b.motorboten.size()); k++) {
		Motorplek& m = b.motorboten[k];
		const Punt& p = b.motor_beeld[k].boot.plek;
		const Vector3 v = m.boot->snelheid();
		const bool vaart = std::hypot(v.x, v.z) > VAART_MIN && !m.weg && std::hypot(p.x - hier.x, p.z - hier.z) < ZIE;
		if (k != b.aan_stuur && !vaart) continue;
		m.hek.volg(p.x, p.z, v.x, v.z, t);
		if (k != b.aan_stuur || b.sleper == k) erbij(m.hek, p.x, p.z);
	}
	b.hek.volg(vlet.plek.x, vlet.plek.z, vv.x, vv.z, t);
	if (b.aan_stuur >= 0 && std::hypot(vv.x, vv.z) > VAART_MIN) erbij(b.hek, vlet.plek.x, vlet.plek.z);      // hij hangt achter je aan de lijn, of drijft
	Hekgolf& mijn = b.aan_stuur >= 0 ? b.motorboten[b.aan_stuur].hek : b.hek;
	std::sort(lijst.begin(), lijst.end(), [](const Dichtbij& p, const Dichtbij& q) { return p.ver < q.ver; });
	std::vector<const Hekgolf*> buren;
	for (const Dichtbij& d : lijst) if (d.hek != &mijn && d.ver < ZIE) buren.push_back(d.hek);
	mijn.zet_buren(buren);
	return mijn;
}

void VletSpel::Binnen::Golfburen::til() {
	PackedFloat32Array& hoogte = b.vlet.hydro.extra_wh;
	if (onder_vlet.empty() && vlak) return;
	if (stap % ELKE == 0) {
		vlak = onder_vlet.empty();
		const Basis stand = b.vlet.get_boat_basis();
		for (int i = 0; i < PUNTEN; i++) {
			was[i] = naar[i];
			naar[i] = 0.0;
			const Vector3 p = HullHydrostatics::patch_point(i, b.vlet.pos, stand, b.vlet.hydro.golf_x0, b.vlet.hydro.golf_dx);
			for (const Hekgolf* h : onder_vlet) naar[i] += h->hoogte(p.x, p.z);
		}
	}
	stap++;
	const double f = static_cast<double>((stap - 1) % ELKE + 1) / ELKE;
	hoogte.resize(PUNTEN);
	for (int i = 0; i < PUNTEN; i++) hoogte[i] = was[i] + (naar[i] - was[i]) * f;
	if (vlak && (stap % ELKE) == 0) {
		std::fill(was, was + PUNTEN, 0.0);
		hoogte.clear();
	}
}

Hekgolf& VletSpel::hekgolf() { return b->golfburen->volg(); }

}  // namespace vletspel
