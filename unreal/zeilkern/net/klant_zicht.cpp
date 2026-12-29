// Waar de anderen zijn, uit wat er van ze binnenkomt. Voor het beeld kijken we een klein beetje terug in de tijd, dan is de volgende stand er
// meestal al en vaart hij vloeiend. Hoeveel terug hangt van de wifi af; komt er toch iets te laat, dan schuift hij zacht naar de goede plek.
#include "klant.h"

namespace net {

namespace {
constexpr size_t ONTHOUD = 24, METEN = 80;    // standen; en over zoveel standen kijken we hoe laat ze zijn (4 s)
constexpr double OP_TIJD = 0.93;              // zoveel van de standen moet er op tijd zijn; de rest vangt het schuiven op
constexpr double MARGE = 0.015, VERST = 0.5;  // s
constexpr double SCHUIF = 0.1, ZACHT = 0.2;   // s per s: zo snel gaan we verder terugkijken; en s: zo snel is een misser weg
constexpr double DOORVAREN = 0.6;             // s: langer raden we niet waar iemand heen vaart
constexpr double SPRONG = 12.0;               // m tussen twee standen: hij is ergens anders neergelegd
constexpr double PI_ = Schrijver::PI_;

double tussen(double a, double b, double f) { return a + (b - a) * f; }
double draai(double a, double b, double f) { return a + std::remainder(b - a, 2.0 * PI_) * f; }
}

void vaar_door(BootStaat& b, double s) {
	b.x += b.vx * s;
	b.z += b.vz * s;
	b.yaw += b.draai * s;
}

void vaar_door(MotorStaat& m, double s) {
	m.x += m.vx * s;
	m.z += m.vz * s;
}

void meng(const MotorStaat& m, const MotorStaat& n, double f, MotorStaat& w) {
	if (std::hypot(n.x - m.x, n.z - m.z) >= SPRONG) return;
	w.x = tussen(m.x, n.x, f);
	w.y = tussen(m.y, n.y, f);
	w.z = tussen(m.z, n.z, f);
	const auto as = [f](const double* van, const double* naar, double* uit) {
		double l = 0.0;
		for (int i = 0; i < 3; i++) {
			uit[i] = tussen(van[i], naar[i], f);
			l += uit[i] * uit[i];
		}
		for (int i = 0; i < 3; i++) uit[i] /= std::sqrt(std::max(l, 1e-9));
	};
	as(m.ax, n.ax, w.ax);
	as(m.ay, n.ay, w.ay);
	if (const AnkerStaat &p = m.anker, &q = n.anker; p.fase != 0 && q.fase != 0) {
		w.anker.ketting = tussen(p.ketting, q.ketting, f);
		w.anker.lier = tussen(p.lier, q.lier, f);
		if (p.grond && q.grond) w.anker.x = tussen(p.x, q.x, f), w.anker.z = tussen(p.z, q.z, f);
	}
	for (int i = 0; i < 8; i++) w.w[i] = std::fabs(n.w[i] - m.w[i]) < PI_ ? tussen(m.w[i], n.w[i], f) : n.w[i];
}

Staat meng(const Staat& a, const Staat& b, double f) {
	Staat u = b;
	u.t = tussen(a.t, b.t, f);
	const BootStaat &p = a.boot, &q = b.boot;
	if (p.nr == q.nr && std::hypot(q.x - p.x, q.z - p.z) < SPRONG) {
		u.boot.x = tussen(p.x, q.x, f);
		u.boot.y = tussen(p.y, q.y, f);
		u.boot.z = tussen(p.z, q.z, f);
		u.boot.yaw = draai(p.yaw, q.yaw, f);
		u.boot.duik = draai(p.duik, q.duik, f);
		u.boot.helling = draai(p.helling, q.helling, f);
		u.boot.giek = tussen(p.giek, q.giek, f);
		u.boot.fok = tussen(p.fok, q.fok, f);
		u.boot.roer = tussen(p.roer, q.roer, f);
		u.boot.mast = tussen(p.mast, q.mast, f);
	}
	if (a.te_voet && b.te_voet && a.loper.dek == b.loper.dek && std::hypot(b.loper.x - a.loper.x, b.loper.z - a.loper.z) < SPRONG) {
		u.loper.x = tussen(a.loper.x, b.loper.x, f);
		u.loper.y = tussen(a.loper.y, b.loper.y, f);
		u.loper.z = tussen(a.loper.z, b.loper.z, f);
		u.loper.koers = draai(a.loper.koers, b.loper.koers, f);
		u.loper.vaart = tussen(a.loper.vaart, b.loper.vaart, f);
		u.loper.buk = tussen(a.loper.buk, b.loper.buk, f);
	}
	if (a.heeft_kar && b.heeft_kar && std::hypot(b.kar.a - a.kar.a, b.kar.d - a.kar.d) < SPRONG) {
		u.kar.a = tussen(a.kar.a, b.kar.a, f);
		u.kar.d = tussen(a.kar.d, b.kar.d, f);
		u.kar.hoek = draai(a.kar.hoek, b.kar.hoek, f);
	}
	if (a.motor >= 0 && a.motor == b.motor) meng(a.vaartuig, b.vaartuig, f, u.vaartuig);
	for (auto& [nr, w] : u.mee) for (const auto& [eerst, m] : a.mee) if (eerst == nr) meng(m, MotorStaat(w), f, w);
	return u;
}

/// Wat er bij moet om van b naar a te komen; niets als dat te ver is.
void mis(const double (&a)[4], const double (&b)[4], double (&uit)[4]) {
	const bool ver = std::hypot(a[0] - b[0], a[2] - b[2]) > SPRONG;
	for (int i = 0; i < 4; i++) uit[i] = ver ? 0.0 : i == 3 ? std::remainder(a[3] - b[3], 2.0 * PI_) : a[i] - b[i];
}
double koers(const MotorStaat& m) { return std::atan2(m.ax[2], m.ax[0]); }

void schuif(MotorStaat& m, const double (&d)[4]) {
	m.x += d[0];
	m.y += d[1];
	m.z += d[2];
	const double c = std::cos(d[3]), s = std::sin(d[3]);
	for (double* as : {m.ax, m.ay}) {
		const double x = as[0];
		as[0] = x * c - as[2] * s;
		as[2] = x * s + as[2] * c;
	}
}

const MotorStaat* Klant::van(const Staat& s, int nr) {
	if (s.motor == nr) return &s.vaartuig;
	for (const auto& m : s.mee) if (m.first == nr) return &m.second;
	return nullptr;
}

bool Klant::toen(int id, double t, Staat& uit) const {
	const auto i = standen.find(id);
	if (i == standen.end() || i->second.rij.empty()) return false;
	const std::deque<Staat>& rij = i->second.rij;
	if (t >= rij.back().t) return nu(id, t, uit);
	uit = rij.front();
	for (size_t k = rij.size() - 1; k > 0; k--) {
		if (rij[k - 1].t > t) continue;
		uit = meng(rij[k - 1], rij[k], (t - rij[k - 1].t) / (rij[k].t - rij[k - 1].t));
		break;
	}
	return true;
}

bool Klant::nu(int id, double t, Staat& uit) const {
	const auto i = standen.find(id);
	if (i == standen.end() || i->second.rij.empty()) return false;
	uit = i->second.rij.back();
	const double s = std::clamp(t - uit.t, 0.0, DOORVAREN);
	vaar_door(uit.boot, s);
	if (uit.motor >= 0) vaar_door(uit.vaartuig, s);
	for (auto& m : uit.mee) vaar_door(m.second, s);
	return true;
}

/// Zoals hij in beeld hoort op tijd t van de server.
bool Klant::zien(int id, double t, Staat& uit) const {
	const auto i = standen.find(id);
	if (i == standen.end() || !toen(id, t - i->second.achter, uit)) return false;
	const Zicht& z = i->second;
	uit.boot.x += z.boot[0];
	uit.boot.y += z.boot[1];
	uit.boot.z += z.boot[2];
	uit.boot.yaw += z.boot[3];
	uit.loper.x += z.loper[0];
	uit.loper.y += z.loper[1];
	uit.loper.z += z.loper[2];
	uit.loper.koers += z.loper[3];
	schuif(uit.vaartuig, z.motor);
	for (size_t i = 0; i < uit.mee.size() && i < MEE_MEEST; i++) schuif(uit.mee[i].second, z.mee[i]);
	return true;
}

double Klant::achter(int id) const {
	const auto i = standen.find(id);
	return i == standen.end() ? KIJK_ACHTER : i->second.achter;
}

/// Een nieuwe stand: in beeld blijft hij waar hij was, en wat dat scheelt gaat er in stel_zicht af.
void Klant::neem_stand(int id, const Staat& s, double nu) {
	Zicht& z = standen[id];
	const double t = klok(nu);
	if (z.rij.empty()) {
		z.rij.push_back(s);
		return;
	}
	if (s.t <= z.rij.back().t) return;
	z.oud.push_back(t - z.rij.back().t);
	if (z.oud.size() > METEN) z.oud.pop_front();
	Staat p, q;
	zien(id, t, p);
	z.rij.push_back(s);
	if (z.rij.size() > ONTHOUD) z.rij.pop_front();
	toen(id, t - z.achter, q);
	std::fill(z.boot, z.boot + 4, 0.0);
	if (p.boot.nr == q.boot.nr) mis({p.boot.x, p.boot.y, p.boot.z, p.boot.yaw}, {q.boot.x, q.boot.y, q.boot.z, q.boot.yaw}, z.boot);
	for (double* d : {z.loper, z.motor}) std::fill(d, d + 4, 0.0);
	for (auto& d : z.mee) std::fill(d, d + 4, 0.0);
	if (p.te_voet && q.te_voet && p.loper.dek == q.loper.dek) mis({p.loper.x, p.loper.y, p.loper.z, p.loper.koers}, {q.loper.x, q.loper.y, q.loper.z, q.loper.koers}, z.loper);
	const auto scheel = [](const MotorStaat& m, const MotorStaat& n, double (&uit)[4]) { mis({m.x, m.y, m.z, koers(m)}, {n.x, n.y, n.z, koers(n)}, uit); };
	if (p.motor >= 0 && p.motor == q.motor) scheel(p.vaartuig, q.vaartuig, z.motor);
	for (size_t i = 0; i < q.mee.size() && i < MEE_MEEST; i++) if (const MotorStaat* m = van(p, q.mee[i].first)) scheel(*m, q.mee[i].second, z.mee[i]);
}

/// Elk beeld: hoe ver we terugkijken past zich aan de wifi van die speler en van ons aan, en missers verdwijnen.
void Klant::stel_zicht(double dt) {
	const double over = std::exp(-dt / ZACHT);
	for (auto& [id, z] : standen) {
		for (double* d : {z.boot, z.loper, z.motor}) for (int i = 0; i < 4; i++) d[i] *= over;
		for (auto& d : z.mee) for (double& w : d) w *= over;
		if (z.oud.size() < 10) continue;
		std::vector<double> rij(z.oud.begin(), z.oud.end());
		const auto k = rij.begin() + static_cast<std::ptrdiff_t>(OP_TIJD * static_cast<double>(rij.size() - 1));
		std::nth_element(rij.begin(), k, rij.end());
		z.achter += std::clamp(std::clamp(*k + MARGE, KIJK_ACHTER, VERST) - z.achter, -SCHUIF * dt, SCHUIF * dt);
	}
}

}  // namespace net
