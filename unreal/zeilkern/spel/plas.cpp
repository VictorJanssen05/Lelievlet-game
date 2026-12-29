// De kaart van het vaargebied inlezen, en per plek oever, luwte en golven uitrekenen.
#include "plas.h"

#include <cstring>

namespace zeil {

static std::string ontcijfer(const std::string& b64) {
	int8_t waarde[256];
	std::memset(waarde, -1, sizeof(waarde));
	const char* tekens = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
	for (int i = 0; i < 64; i++) waarde[static_cast<uint8_t>(tekens[i])] = static_cast<int8_t>(i);
	std::string uit;
	uit.reserve(b64.size() / 4 * 3);
	uint32_t rest = 0;
	int bits = 0;
	for (const char c : b64) {
		const int8_t w = waarde[static_cast<uint8_t>(c)];
		if (w < 0) continue;
		rest = rest << 6 | static_cast<uint32_t>(w);
		bits += 6;
		if (bits >= 8) {
			bits -= 8;
			uit.push_back(static_cast<char>(rest >> bits & 255u));
		}
	}
	return uit;
}

bool Plas::lees(const std::string& json) {
	bool goed = false;
	const Variant d = Variant::lees_json(json, &goed);
	if (!goed || !d.has("sdf") || !d.has("n") || d.get("fmt").tekst() != "f32") return false;
	vertrek = Vector2(getal(d["poi"]["vertrek"][0]), getal(d["poi"]["vertrek"][1]));
	n = geheel(d["n"]);
	cel = MAAT / static_cast<double>(n);
	begin = -1200.0 + cel * 0.5;
	const std::string ruw = ontcijfer(d["sdf"].tekst());
	if (n < 2 || ruw.size() < static_cast<size_t>(n * n) * 4) return false;
	sdf.resize(static_cast<size_t>(n * n));
	std::memcpy(sdf.data(), ruw.data(), static_cast<size_t>(n * n) * 4);
	if (d.has("diepte")) {
		diepte_n = geheel(d["diepte"]["n"]);
		diepte = ontcijfer(d["diepte"]["dm"].tekst());
		if (diepte.size() < static_cast<size_t>(diepte_n * diepte_n)) return false;
	}
	if (d.has("ver")) {
		ver_n = geheel(d["ver"]["n"]);
		ver_half = getal(d["ver"]["half"]);
		ver_stap = getal(d["ver"]["stap"]);
		ver = ontcijfer(d["ver"]["sdf"].tekst());
		if (ver.size() < static_cast<size_t>(ver_n * ver_n)) return false;
	}
	return true;
}

bool Plas::lees_route(const Variant& kop, const std::string& bin) {
	auto r = std::make_unique<route::Vaarroute>();
	if (!r->lees(kop, bin)) return false;
	for (const Variant& g : r->geul) sdf[geheel(g[0])] = getal(g[1]);
	route = std::move(r);
	return true;
}

Vector2 Plas::golf_at(double x, double z) const {
	return buiten(x) ? Vector2(route->lees_amp(x, z, 2), route->lees_amp(x, z, 3)) : Vector2(rooster(hs, 1, 0, x, z), rooster(tp, 1, 0, x, z));
}
double Plas::amp_at(double x, double z, int64_t kanaal) const { return buiten(x) ? route->lees_amp(x, z, static_cast<int>(kanaal)) : rooster(amp, 2, kanaal, x, z); }
double Plas::fetch_at(double x, double z) const { return buiten(x) ? 60.0 : rooster(fetch, 1, 0, x, z); }      // smal water

double Plas::land_sdf(double x, double z) const {
	const double fx = (x - begin) / cel, fz = (z - begin) / cel;
	if (fx < 0.0 && route) return route->land_sdf(x, z);
	if (fx < 0.0 || fz < 0.0 || fx >= static_cast<double>(n - 1) || fz >= static_cast<double>(n - 1)) {
		if (ver_n == 0) return 600.0;
		const auto vak = [&](double w) { return static_cast<int64_t>(clampf((w + ver_half) * static_cast<double>(ver_n) / (ver_half * 2.0), 0.0, static_cast<double>(ver_n - 1))); };
		return static_cast<double>(static_cast<int8_t>(ver[static_cast<size_t>(vak(z) * ver_n + vak(x))])) * ver_stap;
	}
	const int64_t i = static_cast<int64_t>(std::floor(fx)), j = static_cast<int64_t>(std::floor(fz)), k = j * n + i;
	const double u = fx - static_cast<double>(i), v = fz - static_cast<double>(j);
	return lerpf(lerpf(sdf[k], sdf[k + 1], u), lerpf(sdf[k + n], sdf[k + n + 1], u), v);
}

/// Zonder dieptekaart volgt de bodem uit de afstand tot de oever.
double Plas::bodem_op(double x, double z, double s) const {
	if (diepte_n == 0) return maxf(-2.6, 0.12 + s * 0.11);
	const double vak = MAAT / static_cast<double>(diepte_n);
	const double fx = clampf((x + MAAT * 0.5) / vak - 0.5, 0.0, static_cast<double>(diepte_n) - 1.001);
	const double fz = clampf((z + MAAT * 0.5) / vak - 0.5, 0.0, static_cast<double>(diepte_n) - 1.001);
	const int64_t i = static_cast<int64_t>(fx), j = static_cast<int64_t>(fz), k = j * diepte_n + i;
	const double u = fx - static_cast<double>(i), v = fz - static_cast<double>(j);
	const auto dm = [&](int64_t q) { return static_cast<double>(static_cast<uint8_t>(diepte[static_cast<size_t>(q)])); };
	const double d = lerpf(lerpf(dm(k), dm(k + 1), u), lerpf(dm(k + diepte_n), dm(k + diepte_n + 1), u), v);
	return minf(maxf(0.12 + s * 0.11, -0.3), -0.1 * d);      // de kaart is te grof voor de laatste meters bij de oever
}

/// Diepte voor een schip dat er vaart. De haven en de vaarten zijn uitgebaggerd; de bodem hierboven is te ruw zo dicht bij de kant.
/// Schie 3,5 m, Rotte en Noorderkanaal minstens 1,3 m: vaarwegprofielen van de provincie Zuid-Holland. Drempel Kralingseverlaat 1,40 m: waterkaart.net.
void Plas::vaarwater(double x, double z, const Vector2& dwars, double half, double t, double& diep, double& breed) const {
	constexpr double HAVEN = 1.3, KANT = 1.2, HELLING = 0.35, VAART[2] = {1.5, 3.5}, DREMPEL[2] = {1.4, 2.5};      // aanname: haven, 1,5 m in de Rotte en 2,5 m in de Bergsluis
	const double s = land_sdf(x, z);
	if (!op_route(x)) {
		diep = maxf(-bodem_op(x, z, s), diepte_n > 0 ? 0.0 : HAVEN);
		return;
	}
	const int k = route->sluizen.kolk(Vector2(x, z));
	if (k >= 0) {
		const double laag = route->sluizen.peil_vast(x, z);
		diep = DREMPEL[k] + route->sluizen.peil(x, z, t) - laag;
		breed = 2.0 * route->sluizen.lijst[static_cast<size_t>(k)].half;
		return;
	}
	const int w = route->sluizen.gebied(x, z);
	diep = w == route::PLAS ? VAART[0] : minf(VAART[w == route::SCHIE ? 1 : 0], KANT - s * HELLING);
	breed = 2.0 * half - land_sdf(x + dwars.x * half, z + dwars.y * half) - land_sdf(x - dwars.x * half, z - dwars.y * half);
}

Vector2 Plas::land_grad(double x, double z) const {
	const double e = 2.0;
	const double gx = land_sdf(x + e, z) - land_sdf(x - e, z), gz = land_sdf(x, z + e) - land_sdf(x, z - e);
	const double l = std::sqrt(gx * gx + gz * gz);
	return l < 1e-6 ? Vector2(1.0, 0.0) : Vector2(gx / l, gz / l);
}

double Plas::rooster(const PackedFloat32Array& r, int64_t breed, int64_t kanaal, double x, double z) {
	const double fx = clampf((x - AMP_MIN) / AMP_CEL, 0.0, static_cast<double>(AMP_N) - 1.001);
	const double fz = clampf((z - AMP_MIN) / AMP_CEL, 0.0, static_cast<double>(AMP_N) - 1.001);
	const int64_t i = static_cast<int64_t>(std::floor(fx)), j = static_cast<int64_t>(std::floor(fz));
	const int64_t k = (j * AMP_N + i) * breed + kanaal, rij = AMP_N * breed;
	const double u = fx - static_cast<double>(i), v = fz - static_cast<double>(j);
	return lerpf(lerpf(r[k], r[k + breed], u), lerpf(r[k + rij], r[k + rij + breed], u), v);
}

void Plas::reken_luwte(double wind_van) {
	const double fx = std::sin(wind_van), fz = -std::cos(wind_van);
	amp.resize(static_cast<size_t>(AMP_N * AMP_N * 2));
	fetch.resize(static_cast<size_t>(AMP_N * AMP_N));
	for (int64_t j = 0; j < AMP_N; j++) {
		for (int64_t i = 0; i < AMP_N; i++) {
			const double x = AMP_MIN + static_cast<double>(i) * AMP_CEL, z = AMP_MIN + static_cast<double>(j) * AMP_CEL;
			double f = 0.0;
			if (land_sdf(x, z) < 5.0)
				while (f < 480.0 && land_sdf(x + fx * f, z + fz * f) < 0.0) f += 12.0;
			const int64_t k = j * AMP_N + i;
			amp[k * 2] = 0.22 + 0.78 * EnvState::smooth_step(0.0, 380.0, f);
			amp[k * 2 + 1] = 0.42 + 0.58 * EnvState::smooth_step(10.0, 170.0, f);
			fetch[k] = maxf(f, 12.0);
		}
	}
	if (route) route->reken_luwte([this](double x, double z) { return land_sdf(x, z); }, wind_van);
}

/// De wind waarmee de golven groeien. Boven windkracht 4 een stukje harder dan het waait: Victor wil bij harde wind iets hogere golven. Hoogte en
/// lengte groeien zo samen, dus ze worden niet onecht steil. Bij windkracht 6 zijn ze een kwart hoger, tot en met 4 blijft alles gelijk.
double Plas::golfwind(double u10) {
	constexpr double MEER = 0.21;
	const double vier = GolfVeld::beaufort(4.0), zes = GolfVeld::beaufort(6.0);
	return u10 * (1.0 + MEER * clampf((u10 - vier) / (zes - vier), 0.0, 1.0));
}

/// Hs en Tp per vak uit strijklengte en diepte (LakeData.update_golfgroei). Geeft de kleinste en grootste Tp.
Vector2 Plas::reken_golven(double wind, double wind_van) {
	const double u10 = golfwind(wind);
	const Vector2 op(std::sin(wind_van), -std::cos(wind_van));
	double laag = GD_INF, hoog = 0.0;
	hs.resize(static_cast<size_t>(AMP_N * AMP_N));
	tp.resize(static_cast<size_t>(AMP_N * AMP_N));
	for (int64_t j = 0; j < AMP_N; j++) {
		for (int64_t i = 0; i < AMP_N; i++) {
			const double x = AMP_MIN + static_cast<double>(i) * AMP_CEL, z = AMP_MIN + static_cast<double>(j) * AMP_CEL;
			const double s = land_sdf(x, z);
			Vector2 g;
			if (s < 0.0) {
				double f = 0.0;
				for (double d = s; d < 0.0 && f < MAAT * 1.5; d = land_sdf(x + op.x * f, z + op.y * f)) f += maxf(-d, 1.0);
				g = GolfVeld::golfgroei(u10, f, GolfVeld::DUUR_UUR, maxf(-bodem_op(x, z, s), 0.3));
			}
			hs[j * AMP_N + i] = g.x;
			tp[j * AMP_N + i] = g.y;
			if (g.x > 0.01) {
				laag = minf(laag, g.y);
				hoog = maxf(hoog, g.y);
			}
		}
	}
	const Vector2 bereik = hoog > 0.0 ? Vector2(laag, hoog) : Vector2(0.5, 1.5);
	if (route) route->reken_golven([this](double x, double z) { return land_sdf(x, z); }, u10, bereik, wind_van);
	return bereik;
}

void Plas::koppel(EnvState& env) {
	env.amp_scale_cb = [this](double x, double z) { return clampf(-land_sdf(x, z) / 14.0, 0.15, 1.0) * amp_at(x, z, 0); };
	env.shelter_cb = [this](double x, double z) { return amp_at(x, z, 1); };
	env.fetch_cb = [this](double x, double z) { return fetch_at(x, z); };
	env.golf_map_cb = [this](double u10, double wind_van) { return reken_golven(u10, wind_van); };
	env.golf_at_cb = [this](double x, double z) { return golf_at(x, z); };
	reken_luwte(env.wind_base_from);
	env.rebuild_waves();
}

}  // namespace zeil
