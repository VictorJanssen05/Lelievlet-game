// De baan van een bamischijf en waar hij neerkomt. Een schijf van 9,5 cm en ongeveer 100 g, die tuimelt: de lucht remt hem flink.
#include "bamibaan.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace vletspel {

using namespace zeil;

namespace {
constexpr double REM = 0.012;                    // per m: 0,5 x 1,2 kg/m3 x weerstand 0,9 x 22 cm2 / 100 g; het vlak is het gemiddelde bij het tuimelen
constexpr double STAP = 1.0 / 120.0;             // s
constexpr double SCHUIN = 0.65;                  // rad omhoog
constexpr double TOLT = 11.0;                    // rad/s
constexpr double RAND = 0.35;                    // m: steekt iets zoveel boven hem uit, dan raakt hij de zijkant
constexpr double LAAGST = -3.0;
constexpr int16_t NIKS = -30000;
}

double Hoogteraster::op(double x, double z) const {
	const int i = static_cast<int>(std::floor((x - x0) / vak)), j = static_cast<int>(std::floor((z - z0) / vak));
	if (i < 0 || j < 0 || i >= nx || j >= nz) return NAN;
	const int16_t h = cm[static_cast<size_t>(j) * static_cast<size_t>(nx) + static_cast<size_t>(i)];
	return h <= NIKS ? NAN : h * 0.01;
}

/// Uit de vakjes ernaast; bij een rand of een sprong gewoon recht omhoog.
Vector3 Hoogteraster::normaal(double x, double z) const {
	const double a = op(x - vak, z), b = op(x + vak, z), c = op(x, z - vak), d = op(x, z + vak);
	const double dx = (b - a) / (2.0 * vak), dz = (d - c) / (2.0 * vak);
	if (std::isnan(dx) || std::isnan(dz) || std::hypot(dx, dz) > 1.5) return Vector3(0.0, 1.0, 0.0);
	return Vector3(-dx, 1.0, -dz).normalized();
}

bool Bamibaan::lees(const std::string& bin) {
	vorm.clear();
	size_t o = 0;
	const auto neem = [&](void* uit, size_t n) {
		if (bin.size() - o < n) return false;
		std::memcpy(uit, bin.data() + o, n);
		o += n;
		return true;
	};
	int32_t aantal = 0;
	if (!neem(&aantal, 4) || aantal < 1 || aantal > 40) return false;
	for (int k = 0; k < aantal; k++) {
		char naam[13] = {};
		float maat[3];
		int32_t n[2];
		if (!neem(naam, 12) || !neem(maat, 12) || !neem(n, 8) || n[0] < 1 || n[1] < 1 || n[0] > 4000 || n[1] > 4000) return false;
		Hoogteraster& r = vorm[naam];
		r = {maat[0], maat[1], maat[2], n[0], n[1], std::vector<int16_t>(static_cast<size_t>(n[0]) * static_cast<size_t>(n[1]))};
		if (!neem(r.cm.data(), r.cm.size() * 2)) return false;
	}
	return o == bin.size();
}

void Bamibaan::lucht(Vector3& plek, Vector3& snel, const Vector2& wind, double dt) {
	const Vector3 tegen = snel - Vector3(wind.x, 0.0, wind.y);
	snel += (Vector3(0.0, -9.81, 0.0) - tegen * (REM * tegen.length())) * dt;
	plek += snel * dt;
}

Vector3 Bamibaan::vertrek(double ver, double hoog, double koers) {
	const double v = snelheid(ver, hoog);
	return Vector3(std::sin(koers) * std::cos(SCHUIN) * v, std::sin(SCHUIN) * v, -std::cos(koers) * std::cos(SCHUIN) * v);
}

double Bamibaan::snelheid(double ver, double hoog) {
	double laag = 0.0, hard = 40.0;
	for (int k = 0; k < 18; k++) {
		const double v = 0.5 * (laag + hard);
		Vector3 p(0.0, hoog, 0.0), s(std::cos(SCHUIN) * v, std::sin(SCHUIN) * v, 0.0);
		while (p.y > 0.0) lucht(p, s, Vector2(), STAP);
		(p.x < ver ? laag : hard) = v;
	}
	return 0.5 * (laag + hard);
}

void Bamibaan::gooi(const Worp& w, const Wereld& om) {
	if (schijven.size() >= VLIEGT || w.oud >= BLIJFT) return;
	schijven.push_back({w.plek, w.snel, w.wind});
	if (w.oud <= 1.0) return;
	// iemand gooide hem voordat je binnenkwam: alleen de vlek, en alleen aan wal, want de boten liggen nu ergens anders
	Schijf s = schijven.back();
	schijven.pop_back();
	Wereld wal = om;
	wal.boten.clear();
	const size_t klap = klappen.size();
	std::vector<Vlek> eerder;
	eerder.swap(vlekken);
	for (; s.t < 10.0;) {
		const Vector3 van = s.plek;
		lucht(s.plek, s.snel, s.wind, STAP);
		s.t += STAP;
		if (raak(s, van, wal)) break;
	}
	klappen.resize(klap);
	eerder.swap(vlekken);
	for (Vlek v : eerder) {
		v.oud = w.oud;
		bool al = false;      // na een haperende verbinding stuurt de server alles nog eens
		for (const Vlek& q : vlekken) al = al || (q.boot < 0 && q.plek.distance_to(v.plek) < 0.05 && std::fabs(q.oud - v.oud) < 5.0);
		if (!al) {
			plak(v.plek, v.normaal, -1, v.oud);
		}
	}
}

void Bamibaan::plak(const Vector3& plek, const Vector3& normaal, int boot, double oud) {
	if (vlekken.size() >= VLEKKEN) vlekken.erase(std::max_element(vlekken.begin(), vlekken.end(), [](const Vlek& a, const Vlek& b) { return a.oud < b.oud; }));      // de oudste
	vlekken.push_back({plek, normaal, oud, std::fmod(std::fabs(plek.x * 37.0 + plek.z * 53.0), GD_TAU), boot});
}

/// Raakte hij tussen was en nu iets? Dan ligt er een vlek of spat er water.
bool Bamibaan::raak(Schijf& s, const Vector3& was, const Wereld& om) {
	const Vector3 p = s.plek;
	const double hard = s.snel.length();
	const Vector3 terug = Vector3(-s.snel.x, 0.0, -s.snel.z).normalized();
	for (const Boot& b : om.boten) {
		const Basis naar = b.stand.basis.inverse();
		const Vector3 q = naar * (p - b.stand.plek), v = naar * (was - b.stand.plek);
		if (std::fabs(q.y) > 8.0) continue;
		const double h = b.vorm->op(q.x, q.z);
		if (std::isnan(h) || q.y > h) continue;
		const double toen = b.vorm->op(v.x, v.z);
		if (!std::isnan(toen) && v.y < toen - 0.05) continue;      // hij kwam er niet van boven of van opzij in
		const bool zij = h - q.y > RAND;
		plak(zij ? v : Vector3(q.x, h, q.z), zij ? naar * terug : b.vorm->normaal(q.x, q.z), b.nr, 0.0);
		klappen.push_back({p, false, hard});
		return true;
	}
	const auto haven = vorm.find("haven");
	const double vloer = om.grond(p.x, p.z, p.y), dak = haven == vorm.end() ? NAN : haven->second.op(p.x, p.z);
	const double water = om.water(p.x, p.z);
	if (s.binnen && (std::isnan(dak) || p.y > dak)) s.binnen = false;
	if (s.binnen) {
		if (om.muur(p.x, p.y, p.z) && !om.muur(was.x, was.y, was.z)) {
			plak(was, terug, -1, 0.0);
			klappen.push_back({p, false, hard});
			return true;
		}
	} else if (!std::isnan(dak) && p.y <= dak && dak > (std::isnan(vloer) ? water + 0.05 : vloer - 0.3)) {
		const bool zij = dak - p.y > RAND;
		plak(zij ? was : Vector3(p.x, dak, p.z), zij ? terug : haven->second.normaal(p.x, p.z), -1, 0.0);
		klappen.push_back({p, false, hard});
		return true;
	}
	if (std::isnan(vloer) ? p.y > water : p.y > vloer) return p.y < LAAGST;
	if (!std::isnan(vloer)) plak(Vector3(p.x, vloer, p.z), Vector3(0.0, 1.0, 0.0), -1, 0.0);
	klappen.push_back({Vector3(p.x, std::isnan(vloer) ? water : vloer, p.z), std::isnan(vloer), hard});
	return true;
}

void Bamibaan::verder(double dt, const Wereld& om) {
	klappen.clear();
	for (Vlek& v : vlekken) v.oud += dt;
	std::erase_if(vlekken, [](const Vlek& v) { return v.oud >= BLIJFT; });
	std::erase_if(schijven, [&](Schijf& s) {
		for (double rest = std::fmin(dt, 0.25); rest > 0.0; rest -= STAP) {
			const Vector3 was = s.plek;
			lucht(s.plek, s.snel, s.wind, std::fmin(rest, STAP));
			if (raak(s, was, om)) return true;
		}
		s.t += dt;
		return s.t > 12.0;
	});
}

Houding Bamibaan::ligt(const Vlek& v, const Wereld& om) {
	Vector3 plek = v.plek, y = v.normaal;
	Houding weg;
	weg.zichtbaar = false;
	if (v.boot >= 0) {
		const auto b = std::find_if(om.boten.begin(), om.boten.end(), [&](const Boot& q) { return q.nr == v.boot; });
		if (b == om.boten.end()) return weg;
		plek = b->stand * plek;
		y = b->stand.basis * y;
	}
	const Vector3 rand = std::fabs(y.x) < 0.8 ? Vector3(1.0, 0.0, 0.0) : Vector3(0.0, 0.0, 1.0), a = (rand - y * rand.dot(y)).normalized(), c = a.cross(y);
	const Vector3 x = a * std::cos(v.draai) + c * std::sin(v.draai);
	const double maat = clampf((BLIJFT - v.oud) / KRIMPT, 0.01, 1.0);
	return houding({Basis(x * maat, y * maat, x.cross(y) * maat), plek + y * 0.004});
}

/// Hij tolt en wiebelt een beetje.
Houding Bamibaan::vliegt(const Schijf& s) {
	const double koers = std::atan2(-s.snel.z, s.snel.x);
	return houding({draai_y(koers) * draai_z(0.5 * std::sin(s.t * TOLT * 0.7)) * Basis(Vector3(1.0, 0.0, 0.0), s.t * TOLT), s.plek});
}

}  // namespace vletspel
