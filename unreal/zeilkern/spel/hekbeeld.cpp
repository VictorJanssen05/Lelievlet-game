// Twee velden met hekgolven waar het beeld tussendoor loopt. Uitleg staat in hekbeeld.h.
#include "hekbeeld.h"

#include <algorithm>

namespace vletspel {

namespace {

constexpr double STAP_MIN = 1.0 / 30.0, STAP_MAX = 0.12;      // s tussen twee velden: vaker hoeft niet, en verder vooruit klopt de gok niet meer
constexpr double RUIMTE = 1.3;                                // zoveel langer dan het rekenen duurt
constexpr double DOOR = 1.5;                                  // komt een veld te laat, dan loopt het beeld zo ver door

}  // namespace

bool Hekbeeld::verder(Hekgolf& h, double t) {
	if (bezig || wacht) return false;
	const Plaat& p = platen[nieuw];
	const bool volgt = p.van == &h && p.reis == h.reis() && t >= p.t - STAP_MAX - 0.05;
	doel = volgt ? std::max(p.t, t) + stap : t;
	if (!h.begin(doel - t)) return false;
	bezig = true;
	begon = t;
	return true;
}

void Hekbeeld::af(const Hekgolf& h, double t) {
	bezig = false;
	wacht = true;
	const double duur = std::clamp((t - begon) * RUIMTE, STAP_MIN, STAP_MAX);
	stap += (duur - stap) * (duur > stap ? 0.5 : 0.05);      // meteen ruimer, langzaam weer krapper
	straks = {&h, h.veld_reis(), h.hoek_x(), h.hoek_z(), h.veld_boot().x, h.veld_boot().z, doel};
}

int Hekbeeld::plaat(double t) {
	const Plaat& p = platen[nieuw];
	if (!wacht || (straks.bij(p) && t < p.t && p.t - t < STAP_MAX + 0.05)) return -1;
	wacht = false;
	nieuw = 1 - nieuw;
	platen[nieuw] = straks;
	return nieuw;
}

Hekbeeld::Vel Hekbeeld::vel(int nr) const {
	const Plaat& p = platen[nr];
	if (!p.van) return {};
	const bool zelfde = p.van->reis() == p.reis;      // anders is de boot ergens anders neergezet
	return {p.x + (zelfde ? p.van->plek().x - p.bx : 0.0), p.z + (zelfde ? p.van->plek().z - p.bz : 0.0)};
}

double Hekbeeld::deel(double t) const {
	const Plaat &b = platen[nieuw], &a = platen[1 - nieuw];
	const double f = a.bij(b) && b.t > a.t ? std::clamp((t - a.t) / (b.t - a.t), 0.0, DOOR) : 1.0;
	return nieuw == 1 ? f : 1.0 - f;
}

}  // namespace vletspel
