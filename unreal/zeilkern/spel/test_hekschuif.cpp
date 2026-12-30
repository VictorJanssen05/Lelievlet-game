// De golven achter de boten lopen in beeld vloeiend door, ook in een bocht en naast een andere boot, al komt een nieuw veld pas na een paar beelden.
#include <algorithm>
#include <cmath>
#include <cstdio>

#include "hekbeeld.h"

using namespace vletspel;

namespace {

using Veld = std::vector<float>;

double lees(const Veld& v, double ox, double oz, double x, double z) {
	const double a = (x - ox) / Hekgolf::TEXEL, b = (z - oz) / Hekgolf::TEXEL;
	const int i = static_cast<int>(std::floor(a)), j = static_cast<int>(std::floor(b));
	if (v.empty() || i < 0 || j < 0 || i > Hekgolf::N - 2 || j > Hekgolf::N - 2) return 0.0;
	const auto p = [&](int k, int l) { return v[static_cast<size_t>((l * Hekgolf::N + k) * 4)]; };
	const double f = a - i, g = b - j;
	return (p(i, j) * (1.0 - f) + p(i + 1, j) * f) * (1.0 - g) + (p(i, j + 1) * (1.0 - f) + p(i + 1, j + 1) * f) * g;
}

struct Uitslag { double nieuw = 0.0, oud = 0.0, ernaast = 0.0; };      // m

void reken(Hekgolf& h) {
	for (int n = 0; n < Hekgolf::BLOKKEN; n++) h.blok(n);
	h.klaar();
}

/// Vaart 2,4 m/s met een bocht (graden per s), en een tegenligger of niet; een veld is pas na traag beelden klaar. Geeft hoe ver het water naast de
/// romp per beeld verspringt ten opzichte van de echte golf, en hoe ver het ernaast zit. oud: een veld dat star met de boot meeschuift (tot versie 62).
Uitslag vaar(const Hekgolf& vlet, double fps, double bocht, bool ander, int traag) {
	Hekgolf h = vlet, star = vlet, b = vlet;
	h.vergeet(), star.vergeet(), b.vergeet();
	Hekbeeld film;
	Veld plaat[2], ligt;
	Hekgolf::Plek2 hoek, toen;
	Uitslag uit;
	double was[2][60] = {}, x = 0.0, z = 0.0, koers = 0.0, t = 100.0, star_t = 0.0;
	int klaar = -1, star_klaar = -1;
	const int beelden = static_cast<int>(fps * 0.8), warm = beelden / 3;
	for (int i = 0; i < beelden; i++) {
		const double dt = (i % 5 == 0 ? 1.6 : 0.85) / fps, vx = std::cos(koers) * 2.4, vz = std::sin(koers) * 2.4;      // beelden duren nooit even lang
		t += dt;
		x += vx * dt, z += vz * dt, koers += bocht * dt * 0.01745;
		h.volg(x, z, vx, vz, t);
		star.volg(x, z, vx, vz, t);
		b.volg(3.0 - 3.0 * (t - 100.0), -4.0, -3.0, 0.0, t);
		const std::vector<const Hekgolf*> buren = ander ? std::vector<const Hekgolf*>{&b} : std::vector<const Hekgolf*>{};
		h.zet_buren(buren);
		star.zet_buren(buren);
		if (i == klaar) film.af(h, t);
		if (const int nr = film.plaat(t); nr >= 0) plaat[nr] = h.veld();
		if (film.verder(h, t)) reken(h), klaar = i + traag;
		if (i == star_klaar) {
			ligt = star.veld();
			hoek = {star.hoek_x(), star.hoek_z()};
			toen = star.veld_boot();
		}
		if (i >= star_klaar && t - star_t > 1.0 / 30.0 - 0.002 && star.begin()) reken(star), star_klaar = i + traag, star_t = t;
		for (int k = 0; k < 60; k++) {      // punten die met de boot meevaren
			const double a = -2.0 - 0.7 * (k % 15), d = -3.6 + 0.9 * (k / 15 + (k >= 30 ? 3 : 0)), c = std::cos(koers), s = std::sin(koers), px = x + c * a - s * d, pz = z + s * a + c * d;
			const double echt = h.hoogte(px, pz) + (ander ? b.hoogte(px, pz) : 0.0), f = film.deel(t);
			const double nu[2] = {lees(plaat[0], film.vel(0).x, film.vel(0).z, px, pz) * (1.0 - f) + lees(plaat[1], film.vel(1).x, film.vel(1).z, px, pz) * f - echt,
				lees(ligt, hoek.x + x - toen.x, hoek.z + z - toen.z, px, pz) - echt};
			if (i > warm) {
				uit.nieuw = std::max(uit.nieuw, std::fabs(nu[0] - was[0][k]));
				uit.oud = std::max(uit.oud, std::fabs(nu[1] - was[1][k]));
				uit.ernaast = std::max(uit.ernaast, std::fabs(nu[0]));
			}
			was[0][k] = nu[0], was[1][k] = nu[1];
		}
	}
	return uit;
}

}  // namespace

/// h kent het patroon van een vlet al. Geeft hoeveel er mis is.
int test_hekschuif(Hekgolf h) {
	struct { const char* naam; double fps, bocht; bool ander; int traag; } const proeven[] = {{"rechtuit", 60.0, 0.0, false, 2}, {"in een bocht", 70.0, 25.0, false, 2},
		{"met een tegenligger", 70.0, 0.0, true, 2}, {"tegenligger, trage computer", 40.0, 10.0, true, 3}};
	int mis = 0;
	for (const auto& p : proeven) {
		const Uitslag u = vaar(h, p.fps, p.bocht, p.ander, p.traag);
		const bool ok = u.nieuw < std::max(0.012, 0.25 * u.oud) && u.nieuw < u.oud + 0.001 && u.ernaast < 0.045;
		std::printf("%s golven van boten, %s: verspringt per beeld hooguit %.1f mm (star meeschuiven %.1f mm), ernaast %.1f mm\n", ok ? "[GOED]" : "[FOUT]", p.naam, u.nieuw * 1000.0, u.oud * 1000.0, u.ernaast * 1000.0);
		mis += ok ? 0 : 1;
	}
	// ergens anders neergezet: het oude veld blijft liggen waar het lag, en het nieuwe komt er in een keer voor in de plaats
	h.vergeet();
	Hekbeeld film;
	h.volg(0.0, 0.0, 2.4, 0.0, 100.0);
	bool ok = film.verder(h, 100.0) && !film.verder(h, 100.0);
	reken(h);
	film.af(h, 100.03);
	const int een = film.plaat(100.03);
	const double lag = film.vel(een).x;
	h.volg(500.0, 0.0, 2.4, 0.0, 100.05);
	ok = ok && film.vel(een).x == lag && film.verder(h, 100.05);
	reken(h);
	film.af(h, 100.08);
	const int twee = film.plaat(100.08);
	ok = ok && twee == 1 - een && film.deel(100.08) == (twee == 1 ? 1.0 : 0.0) && film.vel(twee).x > 400.0;
	std::printf("%s golven van boten: boot ergens anders neergezet\n", ok ? "[GOED]" : "[FOUT]");
	return mis + (ok ? 0 : 1);
}
