// Welke boten dichtbij genoeg zijn, en wat hun golven met de vlet en de motorboten doen.
#include "golfburen.h"

#include "slepen.h"

#include <algorithm>

namespace vletspel {

static constexpr double ZIE = 70.0, VOEL = 45.0;      // m: verder weg vallen hun golven buiten beeld, of zijn ze onmeetbaar klein
static constexpr double VAART_MIN = 0.3;                   // m/s
static constexpr int ELKE = 6;                        // rekenstappen tussen twee keer meten; ertussen loopt het vloeiend
static constexpr double SNEL = 2.0;                   // m/s: een motorboot die harder vaart, meet vaker
static constexpr double OPZIJ = 0.7;                  // deel van de halve breedte waar hij links en rechts meet
static constexpr double GOLF_MAX = 0.4, SCHUIN_MAX = 0.25;      // m, en m per m

Hekgolf& VletSpel::Binnen::Golfburen::volg() {
	const double t = b.beeld.tijd;
	const Houding& vlet = b.beeld.boot;
	const Vector3 vv = b.vlet.get_world_velocity();
	const Punt hier = b.aan_stuur >= 0 ? b.motor_beeld[b.aan_stuur].boot.plek : vlet.plek;
	struct Dichtbij { double ver; const Hekgolf* hek; };
	std::vector<Dichtbij> lijst;
	std::vector<Golf> alle;      // ook die van jezelf: voor de anderen
	onder_vlet.clear();
	const auto erbij = [&](const Hekgolf& h, double x, double z) {
		lijst.push_back({std::hypot(x - hier.x, z - hier.z), &h});
		alle.push_back({&h, x, z});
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
		if (k != b.aan_stuur || b.sleper == Slepen::MOTOR + k) erbij(m.hek, p.x, p.z);
		else alle.push_back({&m.hek, p.x, p.z});      // ook als hij stilligt: zijn golven lopen door
	}
	b.hek.volg(vlet.plek.x, vlet.plek.z, vv.x, vv.z, t);
	if (b.aan_stuur >= 0 && std::hypot(vv.x, vv.z) > VAART_MIN) erbij(b.hek, vlet.plek.x, vlet.plek.z);      // hij hangt achter je aan de lijn, of drijft
	else if (b.aan_stuur < 0) alle.push_back({&b.hek, vlet.plek.x, vlet.plek.z});
	for (const Golf& g : alle) if (g.hek != &b.hek && std::hypot(g.x - vlet.plek.x, g.z - vlet.plek.z) < VOEL) onder_vlet.push_back(g.hek);
	drijvers.resize(b.motorboten.size());
	for (size_t k = 0; k < drijvers.size(); k++) {
		const Motorplek& m = b.motorboten[k];
		const Punt& p = b.motor_beeld[k].boot.plek;
		drijvers[k].onder.clear();
		if (m.weg || m.volgt || m.wacht()) continue;      // wie een ander vaart, deint bij hem; de Avontuur is er te zwaar voor
		for (const Golf& g : alle) if (g.hek != &m.hek && std::hypot(g.x - p.x, g.z - p.z) < VOEL) drijvers[k].onder.push_back(g.hek);
	}
	Hekgolf& mijn = b.aan_stuur >= 0 ? b.motorboten[b.aan_stuur].hek : b.hek;
	std::sort(lijst.begin(), lijst.end(), [](const Dichtbij& p, const Dichtbij& q) { return p.ver < q.ver; });
	std::vector<const Hekgolf*> buren;
	for (const Dichtbij& d : lijst) if (d.hek != &mijn && d.ver < ZIE) buren.push_back(d.hek);
	mijn.zet_buren(buren);
	return mijn;
}

void VletSpel::Binnen::Golfburen::til() {
	til_vlet();
	for (size_t k = 0; k < drijvers.size(); k++) til_motorboot(k);
	stap++;
}

boten::Motorboot::Golfvlak golf_onder(const std::vector<const Hekgolf*>& golven, const Vector3& p, const Basis& stand, double achter, double voor, double breed) {
	const Vector3 v = stand.kolom(0), s = stand.kolom(2);
	const double midden = (voor + achter) * 0.5, opzij = breed * OPZIJ;
	const auto op = [&](double x, double z) {
		double som = 0.0;
		for (const Hekgolf* h : golven) som += h->hoogte(p.x + v.x * x + s.x * z, p.z + v.z * x + s.z * z);
		return som;
	};
	const double boeg = op(voor, 0.0), hek = op(achter, 0.0), rechts = op(midden, opzij), links = op(midden, -opzij);
	const double langs = clampf((boeg - hek) / (voor - achter), -SCHUIN_MAX, SCHUIN_MAX), dwars = clampf((rechts - links) / (2.0 * opzij), -SCHUIN_MAX, SCHUIN_MAX);
	const double hoog = (boeg + hek + rechts + links + op(midden, 0.0)) / 5.0 - langs * midden;
	return {clampf(hoog, -GOLF_MAX, GOLF_MAX), Vector2(v.x, v.z) * langs + Vector2(s.x, s.z) * dwars};
}

void VletSpel::Binnen::Golfburen::til_motorboot(size_t nr) {
	Drijver& d = drijvers[nr];
	const Motorplek& m = b.motorboten[nr];
	const bool stil = d.was.hoog == 0.0 && d.naar.hoog == 0.0;
	if (d.onder.empty() && stil) {
		m.boot->golf = {};
		return;
	}
	if (++d.stap >= d.elke) {
		d.stap = 0;
		d.elke = m.boot->vaart() > SNEL ? 2 : ELKE;
		d.was = d.naar;
		d.naar = golf_onder(d.onder, m.boot->plek(), m.boot->houding(), m.achter, m.voor, m.breed);
	}
	const double f = static_cast<double>(d.stap + 1) / d.elke;
	m.boot->golf = {lerpf(d.was.hoog, d.naar.hoog, f), d.was.helling + (d.naar.helling - d.was.helling) * f};
}

void VletSpel::Binnen::Golfburen::til_vlet() {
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
	const double f = static_cast<double>(stap % ELKE + 1) / ELKE;
	hoogte.resize(PUNTEN);
	for (int i = 0; i < PUNTEN; i++) hoogte[i] = was[i] + (naar[i] - was[i]) * f;
	if (vlak && stap % ELKE == ELKE - 1) {
		std::fill(was, was + PUNTEN, 0.0);
		hoogte.clear();
	}
}

Hekgolf& VletSpel::hekgolf() { return b->golfburen->volg(); }

}  // namespace vletspel
