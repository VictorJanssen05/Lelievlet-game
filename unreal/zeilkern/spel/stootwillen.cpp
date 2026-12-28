// Stootwillen over het boord tillen (stootwillen.h).
#include "stootwillen.h"

#include <algorithm>
#include <cmath>

#include "../bron/gd.h"

namespace vletspel {

namespace {
/// Waar het touwtje vastzit, in m: van achter naar voren, omhoog, en hoe ver uit het midden als hij binnen ligt en als hij buiten hangt (vlet_stoot_binnen en _buiten).
struct Plek { double x, y, binnen, buiten; };
constexpr Plek PLEK[2] = {{-1.0, 0.530, 0.625, 0.878}, {0.75, 0.527, 0.724, 0.977}};
constexpr double ERHEEN = 1.0 ;       // s om zijn hand uit te steken, en om hem weer terug te nemen
constexpr double TILT = 1.7;          // s om er een over het boord te tillen
constexpr double HOOG = 0.55;         // m: zover moet hij omhoog, want hij is ruim een halve meter lang
constexpr double SNEL = 1.5;          // m/s, zijn hand van de ene naar de andere
constexpr double GEDULD = 4.0;        // s: kan er dan nog niemand bij, dan komt hij vanzelf op zijn plek
constexpr double SCHUIFT = 1.05, BUKT = 0.60;      // m, rad: naar het andere boord schuift hij over de bank, onder de giek door
}

std::array<double, 3> Stootwillen::plek(int i) const {
	const Plek& p = PLEK[i / 2];
	const double u = zeil::smoothstep(0.0, 1.0, uit[i]);
	return {p.x, p.y + HOOG * std::sin(zeil::GD_PI * u), (i % 2 == 0 ? -1.0 : 1.0) * (p.binnen + (p.buiten - p.binnen) * u)};
}

bool Stootwillen::bezig_met(int wie) const {
	return std::any_of(doet.begin(), doet.end(), [&](const Doet& d) { return d.wie == wie && d.f > 0.0; });
}

void Stootwillen::volg(double dt, bool buiten, const std::array<Klus, KLUSSEN>& klus) {
	const double doel = buiten ? 1.0 : 0.0;
	bool gedaan[AANTAL] = {};
	for (size_t k = 0; k < KLUSSEN; k++) {
		const Klus& w = klus[k];
		Doet& d = doet[k];
		if (d.f <= 0.0) d.wie = w.wie, d.vast = false;
		if (d.nu < 0 || uit[d.nu] == doel) {
			d.nu = -1;
			d.vast = false;
			for (const int i : w.wil) if (d.nu < 0 && uit[i] != doel) d.nu = i;
		}
		const bool kan = w.mag && w.wie >= 0 && d.wie == w.wie && d.nu >= 0;
		d.f = zeil::move_toward(d.f, kan ? 1.0 : 0.0, dt / ERHEEN);
		for (const int i : w.wil) gedaan[i] = true;
		if (d.nu < 0) continue;
		if (!kan) {
			d.wacht += dt;
			d.vast = false;
			const bool half = uit[d.nu] > 0.0 && uit[d.nu] < 1.0;
			if (w.wie < 0) for (const int i : w.wil) uit[i] = doel;
			else if (half || d.wacht > GEDULD) uit[d.nu] = zeil::move_toward(uit[d.nu], doel, dt / TILT);
			continue;
		}
		d.wacht = 0.0;
		const std::array<double, 3> daar = plek(d.nu);
		const double ver = std::hypot(daar[0] - d.hand[0], daar[1] - d.hand[1], daar[2] - d.hand[2]);
		if (d.f <= dt / ERHEEN) d.hand = daar;      // hij begint pas
		else if (!d.vast) {
			const double stap = std::min(1.0, SNEL * dt / std::max(ver, 1e-9));
			for (size_t as = 0; as < 3; as++) d.hand[as] += (daar[as] - d.hand[as]) * stap;
			d.vast = d.f >= 1.0 && stap >= 1.0;
		}
		if (!d.vast) continue;
		uit[d.nu] = zeil::move_toward(uit[d.nu], doel, dt / TILT);
		d.hand = plek(d.nu);
	}
	for (int i = 0; i < AANTAL; i++) if (!gedaan[i]) uit[i] = doel;
}

std::vector<float> Stootwillen::til(double dt, int k, Lijf& lijf, const std::vector<float>& zat, const std::array<const std::vector<float>*, 2>& dicht) {
	Doet& d = doet[static_cast<size_t>(k)];
	const std::array<double, 3> heup = lijf.heup_in(zat);
	if (d.f < 0.1) {
		d.met = (d.hand[0] > heup[0]) == (heup[2] > 0.0) ? 1 : 0;      // hij kijkt naar het midden: aan stuurboord is de boeg rechts van hem
		if (d.f <= dt / ERHEEN) d.reiker.los();
	}
	return d.reiker.reik(dt, lijf, zat, d.hand, d.met, zeil::smoothstep(0.0, 1.0, d.f), SCHUIFT, BUKT, dicht[static_cast<size_t>(d.met)]);
}

}  // namespace vletspel
