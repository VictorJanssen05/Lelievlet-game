// De grootschoot en de fokkenschoot voorbij het blok: licht doorhangend naar de hand, en het losse eind in bochten op de vloer.
#include "vlet_binnen.h"

namespace vletspel {
namespace {

constexpr int STRAK = 6, VAL = 14, BOCHTEN = 52;      // punten tot de hand, van de hand naar de vloer, en op de vloer
constexpr double DIK = 0.005, GEWICHT = 0.6;         // m, en N per m
constexpr double PAKT = 0.35;                         // s om hem op te pakken of te laten vallen
constexpr double HANDKRACHT = 8.0;                   // N: zo hard houdt hij een slappe schoot nog vast

/// Waar het losse eind ligt: het midden van de bochten (z voor stuurboord), hun straal en hoe de vloer naar achteren oploopt.
struct Vloer { double x, y, z, straal, helling; };
constexpr Vloer VLOER[2][2] = {
	{{-0.81, -0.085, 0.0, 0.10, 0.0}, {1.03, -0.138, 0.30, 0.10, 0.0}},          // vlet: grootschoot, fokkenschoot; vrij van hun voeten
	{{-1.02, -0.212, 0.0, 0.14, -0.125}, {0.30, -0.217, 0.36, 0.13, 0.0}}};      // schouw

/// Punt t (0..1) van de bochten. Slordig opgeschoten: elke bocht heeft een eigen maat en ligt net ergens anders.
Vector3 bocht(const Vloer& v, double kant, double t, double slagen) {
	const double a = t * slagen * 2.0 * GD_PI, r = v.straal * (0.80 + 0.20 * std::sin(a * 0.37 + 0.8));
	const double x = v.x + r * 1.25 * std::cos(a) + 0.030 * std::sin(a * 0.61), z = v.z * kant + r * std::sin(a) + 0.026 * std::cos(a * 0.43);
	return Vector3(x, v.y + v.helling * (x - v.x) + DIK * (1.0 + 1.6 * t * slagen), z);
}

}  // namespace

/// Waar de touwen in dit beeld liggen. Laat iemand los, dan loopt zijn schoot van het blok over de vloer.
void VletSpel::Binnen::maak_schoten(double dt) {
	const Vector3 blok[2] = {lijnen.empty() ? Vector3() : lijnen[0].a, vlet.jib_cloth.jib_lead_pt};
	const double kracht[2] = {vlet.main_cloth.main_sheet_tension_N, vlet.jib_cloth.jib_sheet_tension_N}, uit[2] = {vlet.sheet, vlet.jib_sheet};
	for (int i = 0; i < 2; i++) {
		Touw& touw = beeld.schoot[i];
		touw.r = DIK;
		touw.punten.clear();
		touw.zichtbaar = i == 0 ? !lijnen.empty() && beeld.lijnen[0].zichtbaar : beeld.zeil[1].zichtbaar && vlet.jib_hoist > 0.5;      // de grootschoot ligt ook met gestreken zeil in de boot
		const Overstap& gang = mensen.gang(i);
		const bool vast_houden = touw.zichtbaar && i < nieuw.aan_boord && mensen.wie[i].zichtbaar && (i > 0 || !overboord.bezig() || overboord.op_plek() > 0.8) && gang.houdt_schoot() && (i > 0 || !wrikker.bezig()) && (i != hozer.wie || !hozer.bezig()) && (i == 0 || sluis_hand[0].f <= 0.0);      // in de sluis heeft hij de landvast in zijn handen
		const std::array<double, 3>& h = gang.schoot();
		if (vast_houden) schoot_hand[i] = Vector3(h[0], h[1], h[2]);
		schoot_vast[i] = dt > 0.0 ? move_toward(schoot_vast[i], vast_houden ? 1.0 : 0.0, dt / PAKT) : vast_houden ? 1.0 : 0.0;
		const double vast_nu = schoot_vast[i] * schoot_vast[i] * (3.0 - 2.0 * schoot_vast[i]);
		const Vloer& v = VLOER[schouw ? 1 : 0][i];
		const double kant = clampf(2.0 * gang.waar() - 1.0, -1.0, 1.0), slagen = lerpf(2.7, 1.5, clampf(uit[i], 0.0, 1.0));      // gevierd ligt er minder touw in de boot
		const Vector3 eerste = bocht(v, kant, 0.0, slagen);
		const Vector3 hand = blok[i].lerp(eerste, 0.5).lerp(schoot_hand[i], vast_nu);
		const auto erbij = [&](const Vector3& p) { touw.punten.push_back({p.x, p.y, p.z}); };

		const double d = blok[i].distance_to(hand), zak = minf(0.10, GEWICHT * d * d / (8.0 * (HANDKRACHT + 0.1 * maxf(kracht[i], 0.0))));
		for (int k = 0; k < STRAK; k++) {
			const double t = static_cast<double>(k) / STRAK;
			erbij(blok[i].lerp(hand, t) - Vector3(0.0, 4.0 * zak * t * (1.0 - t), 0.0));
		}
		for (int k = 0; k < VAL; k++) {
			const double t = static_cast<double>(k) / VAL, y = eerste.y + (hand.y - eerste.y) * std::pow(1.0 - t, 1.8), over = t * t * (3.0 - 2.0 * t);
			erbij(Vector3(lerpf(hand.x, eerste.x, over), y, lerpf(hand.z, eerste.z, over)));
		}
		for (int k = 0; k < BOCHTEN; k++) erbij(bocht(v, kant, static_cast<double>(k) / (BOCHTEN - 1), slagen));
	}
}

}  // namespace vletspel
