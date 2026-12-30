// Uitleg staat in trossen.h.
#include "trossen.h"

namespace boten {

static constexpr double K = 6.0e4, C = 3.0e4;      // N/m en Ns/m: een nylon landvast van ongeveer 24 mm
static constexpr double T_MAX = 9.0e4;             // N, daarboven slipt hij over de bolder
static constexpr double BIJ_HUIS = 6.0;           // m van zijn ligplaats: dan nemen we de bolders daar
static constexpr double REIK = 14.0;               // m, verder weg kun je een lijn niet meer vastmaken
static constexpr double INHAAL = 0.25;             // m/s
// Een lijn in de hand, met slagen om de bolder: nylon van 24 mm breekt bij ongeveer 120 kN en is dan een kwart langer. Wat je met drie slagen houdt, waar
// de tros op is, en hoe snel je hem binnenhaalt zijn aannames.
static constexpr double EA = 4.8e5, HOUDT = 2.5e4;         // N per deel dat hij rekt; N, daarboven slipt hij om de bolder
static constexpr double TROS = 25.0, HAALT = 0.5, SPEEL = 0.3;      // m touw; m/s; en m die hij slap laat
static constexpr double TREKT = 1500.0, VIERT = 0.8, KORTST = 0.6, RUIM_EIND = 23.0;      // N die iemand met slagen om de bolder nog doorhaalt (aanname); m/s; m; en m: het laatste stuk houdt hij vast
static constexpr double WORP = 0.6, GOOI_SLAP = 0.4;       // s vliegt de lus, en m touw extra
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
	thuis_plek = plek;
	thuis_yaw = yaw;
	for (const Variant& q : v) {
		Lijn l;
		l.naam = q["naam"].tekst();
		l.bolder = punt(q["bolder"]);
		l.uit = punt(q["uit"]);
		const Vector3 w = punt(q["wal"]);
		l.wal = b * Vector3(w.x, 0.0, w.z) + plek;
		l.wal.y = w.y;
		l.thuis_wal = l.wal;
		l.thuis_bolder = l.bolder;
		l.thuis_uit = l.uit;
		l.lengte = l.thuis = tot(l, b, plek) + 0.03;
		lijnen.push_back(l);
	}
}

int Trossen::aantal_vast() const {
	int n = 0;
	for (const Lijn& l : lijnen) n += l.vast ? 1 : 0;
	return n;
}

bool Trossen::verstel(int i, double hoe, double s) {
	if (i < 0 || i >= static_cast<int>(lijnen.size()) || !lijnen[static_cast<size_t>(i)].vast) return false;
	Lijn& l = lijnen[static_cast<size_t>(i)];
	l.zelf = true;
	l.trek = signf(hoe);
	l.trek_t = s;
	return true;
}

bool Trossen::zelf_gezet() const {
	for (const Lijn& l : lijnen) if (l.vast && l.zelf) return true;
	return false;
}

void Trossen::zet_alle(bool aan) {
	for (Lijn& l : lijnen) {
		terug(l);
		l.vast = aan;
		l.spanning = 0.0;
		l.lengte = l.thuis;
	}
}

void Trossen::los(int i) {
	Lijn& l = lijnen[static_cast<size_t>(i)];
	terug(l);
	l.vast = false;
	l.spanning = 0.0;
}

bool Trossen::zet(int i, bool aan, const WachtschipPhysics& s) {
	Lijn& l = lijnen[static_cast<size_t>(i)];
	if (aan == l.vast) return true;
	if (aan) {
		const double ver = tot(l, stand(s.yaw, s.pitch, s.roll), s.pos + Vector3(0.0, s.heave, 0.0));
		if (ver >= REIK || s.speed >= 0.6) return false;
		l.lengte = l.elders ? ver + 0.03 : maxf(ver, l.thuis);
	}
	else terug(l);
	l.vast = aan;
	l.spanning = 0.0;
	return true;
}

void Trossen::terug(Lijn& l) {
	l.wal = l.thuis_wal;
	l.in_sluis = l.elders = l.om_paal = l.hand = l.zelf = false;
	l.trek_t = 0.0;
	l.worp = 1.0;
}

void Trossen::naar_kant(Lijn& l, const Vector3& wal, const Vector3& pos, double yaw) {
	const Vector3 daar = wal - pos;
	const double kant = daar.dot(stand(yaw, 0.0, 0.0).kolom(2)) < 0.0 ? -1.0 : 1.0, langs = daar.dot(stand(yaw, 0.0, 0.0).kolom(0));
	// een landvast naar een paal naast het schip gaat vanaf de bolder aan die kant recht over het boord, niet om de boeg of de kont heen
	kant_op(l, kant, l.thuis_bolder.distance_to(l.thuis_uit) > 0.5 && absf(langs) < absf(l.thuis_uit.x));
}

void Trossen::kant_op(Lijn& l, double kant, bool recht) {
	l.bolder = Vector3(l.thuis_bolder.x, l.thuis_bolder.y, l.thuis_bolder.z * kant);
	l.uit = Vector3(l.thuis_uit.x, l.thuis_uit.y, l.thuis_uit.z * kant);
	if (recht) l.uit = l.bolder = Vector3(l.thuis_bolder.x, l.thuis_bolder.y, absf(l.thuis_bolder.z) * kant);
}

void Trossen::leg_om(int i, const Vector3& wal, double straal, bool sluis, const Vector3& bolder, const WachtschipPhysics& s) {
	Lijn& l = lijnen[static_cast<size_t>(i)];
	naar_kant(l, wal, s.pos, s.yaw);
	l.wal = wal;
	l.om = bolder;
	l.straal = straal;
	l.in_sluis = sluis;
	l.om_paal = !sluis;
	l.vast = l.hand = l.elders = true;
	l.zelf = false;
	l.trek_t = 0.0;
	l.worp = l.spanning = 0.0;
	l.lengte = tot(l, stand(s.yaw, s.pitch, s.roll), s.pos + Vector3(0.0, s.heave, 0.0)) + GOOI_SLAP;
}

void Trossen::vlieg(double dt) {
	for (Lijn& l : lijnen) if (l.vast && l.worp < 1.0) l.worp = minf(1.0, l.worp + dt / WORP);
}

/// Alleen kijken: de vier bolders liggen op een rij langs de steiger, ver uit elkaar en even ver van het midden van de ligplaats.
bool Trossen::bij_huis(const Vector3& pos, double yaw, Ligging& uit) const {
	if (lijnen.size() != 4 || std::hypot(pos.x - thuis_plek.x, pos.z - thuis_plek.z) > BIJ_HUIS) return false;
	const Vector3 langs = stand(thuis_yaw, 0.0, 0.0) * Vector3(1.0, 0.0, 0.0), zij = stand(thuis_yaw, 0.0, 0.0) * Vector3(0.0, 0.0, 1.0);
	const Vector3 boeg = stand(yaw, 0.0, 0.0) * Vector3(1.0, 0.0, 0.0);
	const double mee = boeg.dot(langs);
	if (absf(mee) < 0.8 || (lijnen[1].thuis_wal - pos).dot(zij) < 0.0) return false;      // dwars, of aan de andere kant van de steiger
	uit = Ligging();
	uit.thuis = true;
	uit.kant = signf(mee);
	for (size_t i = 0; i < 4; i++) {
		uit.er[i] = true;
		uit.wal[i] = lijnen[mee > 0.0 ? i : 3 - i].thuis_wal;
	}
	return true;
}

void Trossen::richt(Lijn& l, size_t i, const Ligging& waar) {
	if (waar.kant == 0.0) return;
	l.bolder = Vector3(l.thuis_bolder.x, l.thuis_bolder.y, l.thuis_bolder.z * waar.kant);
	l.uit = Vector3(l.thuis_uit.x, l.thuis_uit.y, l.thuis_uit.z * waar.kant);
	l.in_sluis = false;
	l.elders = !waar.thuis;
	l.om_paal = waar.paal[i];
	l.straal = waar.straal[i];
	if (waar.er[i]) l.wal = waar.wal[i];
	else l.wal = l.thuis_wal;      // te ver weg, of thuis
}

void Trossen::richt_los(const Ligging& waar) {
	for (size_t i = 0; i < lijnen.size(); i++) if (lijnen[i].vast && lijnen[i].thuis_uit.z * lijnen[i].uit.z * waar.kant < 0.0) return;
	for (size_t i = 0; i < lijnen.size() && i < 4; i++) if (!lijnen[i].vast) richt(lijnen[i], i, waar);
}

void Trossen::leg(const Ligging& waar, const Vector3& pos, double yaw) {
	const Basis b = stand(yaw, 0.0, 0.0);
	for (size_t i = 0; i < lijnen.size() && i < 4; i++) {
		Lijn& l = lijnen[i];
		terug(l);
		richt(l, i, waar);
		l.vast = waar.er[i];
		l.spanning = 0.0;
		l.lengte = waar.thuis ? l.thuis : tot(l, b, pos) + 0.03;
	}
}

bool Trossen::aan_huis() const {
	for (const Lijn& l : lijnen) if (l.vast && (l.elders || l.in_sluis)) return false;
	return true;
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
	for (size_t i = 0; i < lijnen.size(); i++) {
		Lijn& l = lijnen[i];
		const double stond = l.spanning;
		l.spanning = 0.0;
		if (!l.vast) {
			l.om_palen.vergeet();
			continue;
		}
		if (inhalen && !l.zelf) l.lengte = move_toward(l.lengte, l.thuis, INHAAL * dt);
		const Vector3 u = b * l.uit + p;
		const bool vliegt = l.hand && l.worp < 1.0;
		if (vliegt) l.om_palen.vergeet();      // de lus gaat over de palen heen
		const Omleiding::Pad pad = l.om_palen.volg(vliegt ? nullptr : palen, u, l.wal);
		const bool om = l.om_palen.haakt() > 0;      // dan trekt hij naar de eerste paal
		const double dx = l.wal.x - u.x, dz = l.wal.z - u.z, d = om ? pad.vlak : std::hypot(dx, dz), rek = l.bolder.distance_to(l.uit) + d - l.lengte;
		if (vliegt) {      // tijdens de worp loopt er vrij touw mee
			l.lengte += maxf(rek + GOOI_SLAP, 0.0);
			continue;
		}
		if (l.trek_t > 0.0) {
			l.trek_t -= dt;
			if (l.trek < 0.0) l.lengte = maxf(l.lengte, minf(l.lengte + VIERT * dt, RUIM_EIND));
			else if (stond < TREKT) l.lengte = maxf(l.lengte - HAALT * dt, minf(l.lengte, KORTST));
		} else if (l.hand && !l.zelf && rek < -SPEEL) l.lengte -= minf(HAALT * dt, -SPEEL - rek);
		if (rek <= 0.0 || d < 1e-3) continue;
		const double rx = om ? pad.bij_a.x * pad.lang / d : dx / d, rz = om ? pad.bij_a.z * pad.lang / d : dz / d;
		const Vector3 v = f3 * (s.u - s.r * l.uit.z) + s3 * (s.v + s.r * l.uit.x);
		double t = clampf(K * rek - C * (v.x * rx + v.z * rz), 0.0, T_MAX);
		if (l.hand) {
			const double veer = EA / maxf(l.lengte, 2.0) * rek;
			t = clampf(veer - clampf(C * (v.x * rx + v.z * rz), -veer, veer), 0.0, HOUDT);
			if (veer > HOUDT) l.lengte += rek * (1.0 - HOUDT / veer);      // hij slipt om de bolder, en dat remt het schip af
			if (l.lengte > TROS) {
				terug(l);
				l.vast = false;
				uitgelopen = static_cast<int>(i);
				continue;
			}
		}
		const double fx = t * (rx * f3.x + rz * f3.z), fy = t * (rx * s3.x + rz * s3.z);
		l.spanning = t;
		uit = uit + Vector3(fx, fy, l.uit.x * fy - l.uit.z * fx);
	}
	return uit;
}

}  // namespace boten
