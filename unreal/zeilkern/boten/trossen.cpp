// Uitleg staat in trossen.h.
#include "trossen.h"

namespace boten {

static constexpr double K = 6.0e4, C = 3.0e4;      // N/m en Ns/m: een nylon landvast van ongeveer 24 mm
static constexpr double T_MAX = 9.0e4;             // N, daarboven slipt hij over de bolder
static constexpr double REIK = 14.0;               // m, verder weg kun je een lijn niet meer vastmaken
static constexpr double INHAAL = 0.25;             // m/s
static constexpr double SLUIS_SLAP = 0.05;         // m: zo strak houdt de bemanning hem in een sluis

Basis Trossen::stand(double yaw, double pitch, double roll) {
	return Basis(Vector3(0.0, 1.0, 0.0), yaw) * Basis(Vector3(0.0, 0.0, 1.0), pitch) * Basis(Vector3(1.0, 0.0, 0.0), -roll);
}

/// Lengte langs de lijn, van de bolder aan boord tot die op de steiger, in het platte vlak.
double Trossen::tot(const Lijn& l, const Basis& b, const Vector3& p) {
	const Vector3 u = b * l.uit + p;
	return l.bolder.distance_to(l.uit) + std::hypot(l.wal.x - u.x, l.wal.z - u.z);
}

void Trossen::lees(const Variant& v, const Vector3& plek, double yaw) {
	const auto punt = [](const Variant& p) { return Vector3(getal(p[0]), getal(p[1]), getal(p[2])); };
	const Basis b = stand(yaw, 0.0, 0.0);
	lijnen.clear();
	for (const Variant& q : v) {
		Lijn l;
		l.naam = q["naam"].tekst();
		l.bolder = punt(q["bolder"]);
		l.uit = punt(q["uit"]);
		const Vector3 w = punt(q["wal"]);
		l.wal = b * Vector3(w.x, 0.0, w.z) + plek;
		l.wal.y = w.y;
		l.thuis_wal = l.wal;
		l.lengte = l.thuis = tot(l, b, plek) + 0.03;
		lijnen.push_back(l);
	}
}

int Trossen::aantal_vast() const {
	int n = 0;
	for (const Lijn& l : lijnen) n += l.vast ? 1 : 0;
	return n;
}

void Trossen::zet_alle(bool aan) {
	for (Lijn& l : lijnen) {
		terug(l);
		l.vast = aan;
		l.spanning = 0.0;
		l.lengte = l.thuis;
	}
}

bool Trossen::zet(int i, bool aan, const WachtschipPhysics& s) {
	Lijn& l = lijnen[static_cast<size_t>(i)];
	if (aan == l.vast) return true;
	if (aan) {
		const double ver = tot(l, stand(s.yaw, s.pitch, s.roll), s.pos + Vector3(0.0, s.heave, 0.0));
		if (ver >= REIK || s.speed >= 0.6) return false;
		l.lengte = maxf(ver, l.thuis);
	}
	else terug(l);
	l.vast = aan;
	l.spanning = 0.0;
	return true;
}

void Trossen::terug(Lijn& l) {
	l.wal = l.thuis_wal;
	l.in_sluis = false;
}

void Trossen::om_bolder(int i, const Vector3& rand, const Vector3& bolder, const WachtschipPhysics& s) {
	Lijn& l = lijnen[static_cast<size_t>(i)];
	l.wal = rand;
	l.om = bolder;
	l.in_sluis = l.vast = true;
	l.spanning = 0.0;
	l.lengte = tot(l, stand(s.yaw, s.pitch, s.roll), s.pos + Vector3(0.0, s.heave, 0.0)) + SLUIS_SLAP;
}

Vector3 Trossen::kracht(WachtschipPhysics& s, bool inhalen, double dt) {
	const Basis b = stand(s.yaw, s.pitch, s.roll);
	const Vector3 p = s.pos + Vector3(0.0, s.heave, 0.0), f3 = s.forward(), s3 = s.starboard();
	Vector3 uit;
	for (Lijn& l : lijnen) {
		l.spanning = 0.0;
		if (!l.vast) continue;
		if (inhalen) l.lengte = move_toward(l.lengte, l.thuis, INHAAL * dt);
		const Vector3 u = b * l.uit + p;
		const double dx = l.wal.x - u.x, dz = l.wal.z - u.z, d = std::hypot(dx, dz), rek = l.bolder.distance_to(l.uit) + d - l.lengte;
		if (rek <= 0.0 || d < 1e-3) continue;
		const double rx = dx / d, rz = dz / d;
		const Vector3 v = f3 * (s.u - s.r * l.uit.z) + s3 * (s.v + s.r * l.uit.x);
		const double t = clampf(K * rek - C * (v.x * rx + v.z * rz), 0.0, T_MAX), fx = t * (rx * f3.x + rz * f3.z), fy = t * (rx * s3.x + rz * s3.z);
		l.spanning = t;
		uit = uit + Vector3(fx, fy, l.uit.x * fy - l.uit.z * fx);
	}
	return uit;
}

}  // namespace boten
