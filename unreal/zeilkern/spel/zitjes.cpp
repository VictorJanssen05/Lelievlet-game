// De maten komen van de modellen zelf (Bron/*.glb): de hoogte van elke bank, drijver en vloer recht onder de plek.
#include "zitjes.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

namespace {
constexpr double HEUP = 0.10, ENKEL = 0.08, NAAST = 0.10;      // m: heupgewricht boven de bank, enkel boven de vloer, en elke voet naast het midden

// in de RIB zit je op de drijver, met je voeten binnen
constexpr double RIB = 0.34, RIB_VLOER = 0.135;
const Zitje IN_RIB[] = {{{0.0, RIB, 0.50}, 60.0, 0.46, RIB_VLOER}, {{0.32, RIB, -0.50}, -82.0, 0.44, RIB_VLOER}};
const Zitje IN_BALDUR[] = {
	{{-0.15, 0.31, 0.58}, 70.0, 0.36, -0.24}, {{-0.15, 0.31, -0.58}, -70.0, 0.36, -0.24},
	{{0.29, 0.31, 0.58}, 62.0, 0.34, -0.24}, {{0.29, 0.31, -0.58}, -62.0, 0.34, -0.24}};
const Zitje IN_WHALY[] = {
	{{0.22, 0.228, 0.27}, 0.0, 0.48, -0.015}, {{0.22, 0.228, -0.27}, 0.0, 0.48, -0.015},
	{{1.38, 0.228, 0.24}, 12.0, 0.40, -0.005}, {{1.38, 0.228, -0.24}, -12.0, 0.40, -0.005}};
const Zitje IN_ANIMAL[] = {
	{{0.95, 0.277, 0.24}, 0.0, 0.46, -0.046}, {{0.95, 0.277, -0.24}, 0.0, 0.46, -0.046},
	{{-0.50, 0.234, 0.42}, 0.0, 0.46, -0.046}, {{2.62, 0.308, 0.0}, 180.0, 0.44, -0.046}};
// in het jeugdbestuursbootje op het voordek, met je gezicht naar de schipper
const Zitje IN_JEUGD[] = {{{0.98, 0.334, 0.27}, 180.0, 0.42, -0.135}, {{0.98, 0.334, -0.27}, 180.0, 0.42, -0.135}};
// de bank in de kuip van de Thor loopt achterlangs; met je voeten op het dek
constexpr double THOR = 0.525, THOR_VLOER = 0.045;
const Zitje IN_THOR[] = {
	{{-1.75, THOR, 0.86}, 80.0, 0.40, THOR_VLOER}, {{-1.75, THOR, -0.86}, -80.0, 0.40, THOR_VLOER},
	{{-2.70, THOR, 0.0}, 0.0, 0.40, THOR_VLOER}, {{-2.25, THOR, 0.86}, 80.0, 0.38, THOR_VLOER}, {{-2.25, THOR, -0.86}, -80.0, 0.38, THOR_VLOER}};
// in de kuip van de Aphrodite, op de banken langszij; verder naar achteren zwaait de helmstok over de bank
constexpr double SCHOUW = 0.487, SCHOUW_VLOER = 0.181;
const Zitje IN_APHRODITE[] = {{{-1.75, SCHOUW, 0.72}, 80.0, 0.42, SCHOUW_VLOER}, {{-1.70, SCHOUW, -0.76}, -80.0, 0.42, SCHOUW_VLOER}, {{-2.22, SCHOUW, 0.76}, 80.0, 0.42, SCHOUW_VLOER}};
static_assert(std::size(IN_THOR) == ZITJES_MEEST);
}

std::span<const Zitje> zitjes(const std::string& s) {
	if (s == "rib") return IN_RIB;
	if (s == "baldur") return IN_BALDUR;
	if (s == "whaly") return IN_WHALY;
	if (s == "animal") return IN_ANIMAL;
	if (s == "jeugd") return IN_JEUGD;
	if (s == "thor") return IN_THOR;
	if (s == "aphrodite") return IN_APHRODITE;
	return {};      // op de Avontuur loop je rond
}

AanBoord::Stand zit_op(Lijf& lijf, const AanBoord::Stand& zo, const Zitje& z) {
	const std::array<double, 3> h = lijf.heup_in(zo);
	const double links = deg_to_rad(z.links), was = std::atan2(-zo[8], zo[6]);
	const Vector3 voor(std::cos(links), 0.0, -std::sin(links)), opzij(-std::sin(links), 0.0, -std::cos(links));      // opzij: naar zijn linkerhand
	Verzet v;
	v.schuif[0] = z.plek.x - h[0];
	v.schuif[1] = z.plek.y + HEUP - h[1];
	v.schuif[2] = z.plek.z - h[2];
	v.draai = wrapf(links - was, -GD_PI, GD_PI);
	for (int k = 0; k < 2; k++) {
		const Vector3 e = z.plek + voor * z.voet + opzij * (k == 0 ? NAAST : -NAAST);
		v.enkel[k][0] = e.x;
		v.enkel[k][1] = z.vloer + ENKEL;
		v.enkel[k][2] = e.z;
	}
	return lijf.verzet(zo, v);
}

AanBoord::Stand aan_helmstok(Lijf& lijf, const AanBoord::Stand& zo) {
	constexpr double STOK[3] = {-0.27, 0.825, 0.16}, LINKS[3] = {0.06, 0.80, -0.27};      // m vanaf de vloer onder hem: het eind van de helmstok, en naast zijn been
	const std::array<double, 3> h = lijf.heup_in(zo);
	Verzet v;
	v.schuif[0] = -h[0], v.schuif[2] = -h[2];
	for (int k = 0; k < 2; k++) {
		const std::array<double, 3> e = lijf.enkel_in(zo, k);
		v.enkel[k][0] = e[0] - h[0], v.enkel[k][1] = e[1], v.enkel[k][2] = e[2] - h[2];
		v.hand[k].f = 1.0;
		v.hand[k].knik = 0.8;
		std::copy_n(k == 0 ? LINKS : STOK, 3, v.hand[k].plek.begin());
	}
	return lijf.verzet(zo, v);
}

}  // namespace vletspel
