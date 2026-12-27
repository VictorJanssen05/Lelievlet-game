// Inlezen van de vaarroute, en hoe de wind en de golven er per plek zijn.
#include "vaarroute.h"

#include <cmath>
#include <cstring>
#include <map>

#include "../bron/env_state.h"

namespace route {

bool Vaarroute::lees(const Variant& kop, const std::string& bin) {
	if (!kop.has("sluizen") || !kop.has("cellen")) return false;
	x0 = getal(kop["x0"]);
	z0 = getal(kop["z0"]);
	cel = getal(kop["cel"]);
	golf_cel = getal(kop["golf"]);
	nx = static_cast<int>(geheel(kop["nx"]));
	nz = static_cast<int>(geheel(kop["nz"]));
	gx = static_cast<int>(nx * cel / golf_cel);
	gz = static_cast<int>(nz * cel / golf_cel);
	const size_t n = static_cast<size_t>(nx) * static_cast<size_t>(nz), c = static_cast<size_t>(geheel(kop["cellen"]));
	if (bin.size() != (n + c * 4) * sizeof(float)) return false;
	sdf.resize(n);
	std::memcpy(sdf.data(), bin.data(), n * sizeof(float));
	std::vector<float> ruw(c * 4);
	std::memcpy(ruw.data(), bin.data() + n * sizeof(float), ruw.size() * sizeof(float));
	cellen.clear();
	for (size_t k = 0; k < c; k++) cellen.push_back({static_cast<int>(ruw[k * 4]), static_cast<int>(ruw[k * 4 + 1]), ruw[k * 4 + 2], ruw[k * 4 + 3]});
	amp.assign(static_cast<size_t>(gx) * static_cast<size_t>(gz) * 4, 0.0f);
	sluizen.lees(kop["sluizen"]);
	bruggen.lees(kop["bruggen"]);
	geul = kop["geul"];
	lijn.clear();
	for (const Variant& p : kop["lijn"]) lijn.push_back(Vector2(getal(p[0]), getal(p[1])));
	return sluizen.lijst.size() == 2;
}

double Vaarroute::land_sdf(double x, double z) const {
	const double fx = (x - x0) / cel - 0.5, fz = (z - z0) / cel - 0.5;
	if (fx < 0.0 || fz < 0.0 || fx >= nx - 1 || fz >= nz - 1) return 600.0;
	const int i = static_cast<int>(fx), j = static_cast<int>(fz);
	const float* k = &sdf[static_cast<size_t>(j) * static_cast<size_t>(nx) + static_cast<size_t>(i)];
	return lerpf(lerpf(k[0], k[1], fx - i), lerpf(k[nx], k[nx + 1], fx - i), fz - j);
}

double Vaarroute::lees_amp(double x, double z, int kanaal) const {
	const double fx = clampf((x - x0) / golf_cel - 0.5, 0.0, gx - 1.001), fz = clampf((z - z0) / golf_cel - 0.5, 0.0, gz - 1.001);
	const int i = static_cast<int>(fx), j = static_cast<int>(fz), rij = gx * 4;
	const float* k = &amp[static_cast<size_t>((j * gx + i) * 4 + kanaal)];
	return lerpf(lerpf(k[0], k[4], fx - i), lerpf(k[rij], k[rij + 4], fx - i), fz - j);
}

/// Op het smalle water waait het vooral langs de vaart; dwars erop liggen de huizen in de weg.
void Vaarroute::reken_luwte(const Oever& oever, double wind_van) {
	const double fx = std::sin(wind_van), fz = -std::cos(wind_van);
	for (const Cel& c : cellen) {
		double f = 0.0;
		while (f < 480.0 && oever(c.x + fx * f, c.z + fz * f) < 0.0) f += 8.0;
		float* k = &amp[static_cast<size_t>((c.j * gx + c.i) * 4)];
		k[0] = static_cast<float>(0.22 + 0.78 * EnvState::smooth_step(0.0, 380.0, f));
		k[1] = static_cast<float>(0.42 + 0.58 * EnvState::smooth_step(10.0, 170.0, f));
	}
	naar_land();
}

void Vaarroute::reken_golven(const Oever& oever, double u10, const Vector2& bereik, double wind_van) {
	const double fx = std::sin(wind_van), fz = -std::cos(wind_van);
	for (const Cel& c : cellen) {
		const double hier = oever(c.x, c.z);
		double f = 0.0;
		for (double d = hier; d < 0.0 && f < 1500.0; d = oever(c.x + fx * f, c.z + fz * f)) f += maxf(-d, 1.0);
		const double bodem = maxf(-2.6, 0.12 + minf(hier, -0.01) * 0.11);
		const Vector2 g = GolfVeld::golfgroei(u10, f, GolfVeld::DUUR_UUR, maxf(-bodem, 0.3));
		float* k = &amp[static_cast<size_t>((c.j * gx + c.i) * 4)];
		k[2] = static_cast<float>(getal(g.x));
		k[3] = static_cast<float>(clampf(g.y, bereik.x, bereik.y));      // de frequenties horen bij de plas
	}
	naar_land();
}

/// Vakken op het land nemen het gemiddelde van het water ernaast over, zodat de golven niet verdwijnen langs de kant.
void Vaarroute::naar_land() {
	std::vector<bool> nat(amp.size() / 4, false);
	for (const Cel& c : cellen) nat[static_cast<size_t>(c.j * gx + c.i)] = true;
	struct Som { double w[4] = {}; int n = 0; };
	std::map<int, Som> som;
	for (const Cel& c : cellen) {
		const int k = c.j * gx + c.i;
		for (const int o : {-1, 1, -gx, gx, -gx - 1, -gx + 1, gx - 1, gx + 1}) {
			const int b = k + o;
			if (b < 0 || b >= gx * gz || nat[static_cast<size_t>(b)]) continue;
			Som& s = som[b];
			for (int q = 0; q < 4; q++) s.w[q] += amp[static_cast<size_t>(k * 4 + q)];
			s.n++;
		}
	}
	for (const auto& s : som) for (int q = 0; q < 4; q++) amp[static_cast<size_t>(s.first * 4 + q)] = static_cast<float>(s.second.w[q] / s.second.n);
}

}  // namespace route
