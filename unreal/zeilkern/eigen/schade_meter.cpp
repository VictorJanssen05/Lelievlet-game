// Van losse contactkrachten naar klappen en schuursporen. Eén aanraking geeft één klap, hoe lang de boot er daarna ook tegenaan ligt.
#include "schade_meter.h"

#include <algorithm>
#include <cmath>

namespace eigen {

namespace {
constexpr double RUST = 0.35;          // s los voordat een volgende aanraking weer een nieuwe klap is
constexpr double OPNIEUW = 0.45;       // m/s: wie zonder los te komen zo hard terugkomt, botst opnieuw
constexpr double STUK = 0.38;          // m schuren per gebeurtenis
constexpr double DRUK_MIN = 90.0;      // N: lichter langs de steiger glijden schuurt niet
constexpr double E_MIN = 6.0;          // J
}

void SchadeMeter::contact(int64_t wie, Stof stof, double x, double z, double nx, double nz, double vn, double vt, double f_n, double deel, double dt) {
	const auto [plek, nieuw] = open.try_emplace(wie);
	Contact& c = plek->second;
	if (nieuw) c.stof = stof;
	c.t = t;
	if (vn < 0.0 && !c.klaar) {
		const double de = -vn * f_n * dt;
		c.e += de;
		c.stoot += f_n * dt;
		c.v = std::max(c.v, -vn);
		c.x += x * de;
		c.z += z * de;
		c.nx += nx * de;
		c.nz += nz * de;
		if (std::fabs(vt) > std::fabs(c.vt)) c.vt = vt;
	} else if (c.klaar && -vn > OPNIEUW) {
		c.klaar = false;
		c.e = c.stoot = c.v = c.vt = c.x = c.z = c.nx = c.nz = 0.0;
	}
	if (f_n > DRUK_MIN * deel && std::fabs(vt) > 0.06) {
		const double ds = std::fabs(vt) * dt * deel;
		c.druk += f_n / deel * ds;
		c.weg += ds;
		c.sx += x * ds;
		c.sz += z * ds;
		c.snx += nx * ds;
		c.snz += nz * ds;
		c.kant += vt * dt * deel;
	}
	c.duwt += vn * f_n;
}

void SchadeMeter::stap(double dt) {
	t += dt;
	for (auto i = open.begin(); i != open.end();) {
		Contact& c = i->second;
		const bool los = t - c.t > RUST;
		if (!c.klaar && (los || c.duwt > 0.0)) {      // de boot veert terug: de klap is compleet
			c.klaar = true;
			if (c.e > E_MIN) {
				Klap k;
				k.stof = c.stof;
				k.x = c.x / c.e;
				k.z = c.z / c.e;
				k.nx = c.nx;
				k.nz = c.nz;
				k.e = c.e;
				k.stootkracht = c.stoot;
				k.v = c.v;
				k.vt = c.vt;
				meld(k);
			}
		}
		c.duwt = 0.0;
		if (c.weg > STUK || (los && c.weg > STUK * 0.4)) {
			Klap k;
			k.schuur = true;
			k.stof = c.stof;
			k.x = c.sx / c.weg;
			k.z = c.sz / c.weg;
			k.nx = c.snx;
			k.nz = c.snz;
			k.druk = c.druk / c.weg;
			k.weg = c.weg;
			k.vt = c.kant;
			meld(k);
			c.weg = c.druk = c.kant = c.sx = c.sz = c.snx = c.snz = 0.0;
		}
		i = los ? open.erase(i) : std::next(i);
	}
}

void SchadeMeter::wal(bool vooruit, double zij, double v, double massa) {
	if (v <= 0.05) return;
	Klap k;
	k.stof = GROND;
	k.wal = true;
	k.x = vooruit ? 2.1 : -2.2;
	k.z = zij > 0.0 ? 0.4 : zij < 0.0 ? -0.4 : 0.0;
	k.nx = vooruit ? -1.0 : 1.0;
	k.e = 0.5 * massa * v * v;
	k.stootkracht = massa * v;
	k.v = v;
	meld(k);
}

void SchadeMeter::meld(Klap k) {
	const double l = std::hypot(k.nx, k.nz);
	k.nx = l > 0.0 ? -k.nx / l : 0.0;
	k.nz = l > 0.0 ? -k.nz / l : 0.0;
	k.stoot = stootwillen;
	if (klappen.size() < 32) klappen.push_back(k);
}

std::vector<Klap> SchadeMeter::haal() {
	std::vector<Klap> uit;
	uit.swap(klappen);
	return uit;
}

void SchadeMeter::wis() {
	open.clear();
	klappen.clear();
}

}  // namespace eigen
