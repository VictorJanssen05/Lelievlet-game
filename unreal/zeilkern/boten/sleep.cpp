// De sleep (scripts/physics/sleep.gd). Een lijn kan alleen trekken; strak rekt hij, met wat demping in het touw. Snokken,
// bochten afsnijden en slingeren volgen daaruit.
#include "sleep.h"

#include <cmath>

namespace boten {

namespace {
constexpr double TUSSEN = 4.0;                       // m water tussen twee boten
constexpr double DEMP = 1500.0;                      // N per m/s, nooit meer dan de veerkracht zelf
constexpr double VER = 1.3;                          // maal de lengte: dan is een boot teruggezet; breken doet de lijn niet
constexpr double HAAK_AF = 9.0, HAAK_V = 1.5;        // m: zo ver gooi je een lijn, en m/s verschil waarbij dat nog lukt
constexpr double HAAL_V = 0.6, HAAL_F = 400.0;       // m/s waarmee je de lijn inhaalt, en N die je daarbij trekt
constexpr double SLIP_VER = 5.0;                     // m lijn die om de beting naar buiten kan slippen
}

void Sleep::lees(const Variant& d) {
	beting = Vector3(getal(d["beting"][0]), getal(d["beting"][1]), getal(d["beting"][2]));
	hek_x = getal(d["hek_x"]);
	ea = getal(d["ea"]);
	slip = getal(d["slip"]);
	hoogstens = static_cast<int>(geheel(d["hoogstens"]));
}

double Sleep::rust(size_t nr) const { return TUSSEN + (nr == 0 ? beting.x - hek_x : 0.0); }
bool Sleep::kan_slippen(double lang) const { return slip > 0.0 && lang < rust(0) + SLIP_VER; }

bool Sleep::kan(const Vector3& haakpunt, const Vector3& boeg, const Vector3& verschil) {
	return std::hypot(haakpunt.x - boeg.x, haakpunt.z - boeg.z) < HAAK_AF && verschil.length() < HAAK_V;
}

int Sleep::plek(int id) const {
	for (size_t i = 0; i < links.size(); i++) if (links[i].id == id) return static_cast<int>(i);
	return -1;
}

void Sleep::haak(int id, double afstand) {
	if (plek(id) < 0 && static_cast<int>(links.size()) < hoogstens) links.push_back({id, maxf(rust(links.size()), afstand), afstand, 0.0});
}

void Sleep::los(int id) {
	const int i = plek(id);
	if (i >= 0) links.resize(static_cast<size_t>(i));
}

Vector3 Sleep::stap(const Basis& stand, const Vector3& waar, const std::vector<Sleepling>& boten, std::vector<Kracht>& uit, double dt) {
	Vector3 op_beting, a = stand * beting + waar;
	uit.assign(links.size(), Kracht());
	for (size_t i = 0; i < links.size(); i++) {
		Link& l = links[i];
		const Sleepling& b = boten[i];
		const Omleiding::Pad pad = l.om.volg(palen, a, b.stand * b.boeg + b.plek);
		const double d = pad.lang;
		if (l.f < HAAL_F && l.lang > rust(i)) l.lang = maxf(rust(i), minf(l.lang, maxf(d, rust(i))) - HAAL_V * dt);
		if (i == 0 && kan_slippen(l.lang)) l.lang = maxf(l.lang, minf(d / (1.0 + slip / ea), rust(0) + SLIP_VER));
		const double veer = maxf(0.0, ea / l.lang * (d - l.lang));
		double f = veer + clampf(DEMP * (d - l.d) / dt, -veer, veer);
		if (i == 0 && kan_slippen(l.lang)) f = minf(f, slip);
		if (d > l.lang * VER) {
			links.resize(i);
			uit.resize(i);
			break;
		}
		l.f = f;
		l.d = d;
		const Vector3 k = pad.bij_a * f;      // trekt a naar de boeg, of naar de paal waar de lijn omheen ligt
		if (i == 0) op_beting = k;
		else uit[i - 1].hek = k;
		uit[i].boeg = pad.bij_b * f;
		a = b.stand * b.hek + b.plek;
	}
	return op_beting;
}

}  // namespace boten
