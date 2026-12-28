// Bepaalt per vierkante meter welke planten er staan, met dezelfde regels als oever_groen.gd en onder_groei.gd.
#include "groei.h"

#include <algorithm>
#include <cmath>
#include <cstring>

namespace vletspel {

using namespace planten;

const char* const GROEI_NAAM[GROEI_SOORTEN] = {
	"riet", "gras", "paars", "geel", "wit", "lelie",
	"adelaarsvaren", "wijfjesvaren", "fluitenkruid", "boskortsteel", "kropaar", "kattenstaart", "margriet", "lis", "hazelaar", "vlier",
	"gazon", "madelief", "weide", "kort", "kort_b", "kort_c"
};

namespace {
constexpr double TAU_ = 6.283185307179586;
constexpr double MATEN[GROEI_LAGEN] = {80.0, 40.0, 20.0, 40.0};
constexpr int GEMAAID = 12;      // tot zo hoog (per 2 cm) is het gras gemaaid: rechte korte sprieten
constexpr int LANGS_PAD = 1, ZOOM = 2;      // kruiden: laag langs een pad, hoger gras op de rand van het bos; 3 is bosgrond

uint32_t schud(uint32_t h) {
	h ^= h >> 16;
	h *= 0x7feb352dU;
	h ^= h >> 15;
	h *= 0x846ca68bU;
	return h ^ (h >> 16);
}

struct Toeval {
	uint32_t s;
	double r() { return schud(s += 0x9e3779b9U) / 4294967296.0; }
	double tussen(double a, double b) { return a + (b - a) * r(); }
	int aantal(double n) { return static_cast<int>(n + r()); }      // gemiddeld n
};

double glad(double a, double b, double x) {
	const double t = std::clamp((x - a) / (b - a), 0.0, 1.0);
	return t * t * (3.0 - 2.0 * t);
}

double golf(double x, double z, uint32_t zaad) {
	const double fx = std::floor(x), fz = std::floor(z), u = glad(0.0, 1.0, x - fx), v = glad(0.0, 1.0, z - fz);
	const auto p = [&](int a, int b) { return schud(static_cast<uint32_t>(static_cast<int>(fx) + a) * 374761393U + static_cast<uint32_t>(static_cast<int>(fz) + b) * 668265263U + zaad) / 2147483648.0 - 1.0; };
	return (p(0, 0) * (1.0 - u) + p(1, 0) * u) * (1.0 - v) + (p(0, 1) * (1.0 - u) + p(1, 1) * u) * v;
}

/// Zoveel vakjes uitpakken: steeds een aantal (u16) en een waarde (u8). p loopt mee.
bool pak_uit(const std::string& bin, size_t& p, size_t vakjes, std::vector<uint8_t>& laag) {
	laag.clear();
	laag.reserve(vakjes);
	while (laag.size() < vakjes) {
		if (p + 3 > bin.size()) return false;
		const size_t n = static_cast<uint8_t>(bin[p]) | static_cast<size_t>(static_cast<uint8_t>(bin[p + 1])) << 8;
		if (n == 0 || laag.size() + n > vakjes) return false;
		laag.insert(laag.end(), n, static_cast<uint8_t>(bin[p + 2]));
		p += 3;
	}
	return true;
}

/// Vlekken van ongeveer 1 / per meter, meestal tussen -0,75 en 0,75: even grillig als de ruis van Godot (gemiddeld 0, spreiding 0,25).
double vlekken(double x, double z, double per, uint32_t zaad) {
	double som = 0.0, sterk = 0.52;
	for (int i = 0; i < 4; i++) {
		som += golf(x * per, z * per, zaad + static_cast<uint32_t>(i) * 7919U) * sterk;
		per *= 2.0;
		sterk *= 0.5;
	}
	return som;
}
}  // namespace

double Groei::maat(GroeiLaag laag) { return MATEN[laag]; }

double Groei::afstand(GroeiLaag laag, int i, int j, double x, double z) {
	const double m = MATEN[laag];
	return std::hypot(x - std::clamp(x, i * m, (i + 1) * m), z - std::clamp(z, j * m, (j + 1) * m));
}

bool Groei::lees(const std::string& bin, const Loopkaart& kaart) {
	land = nullptr;
	size_t p = 0;
	for (std::vector<uint8_t>* laag : {&wat, &hoogte, &dicht, &water}) if (!pak_uit(bin, p, static_cast<size_t>(N) * N, *laag)) return false;
	if (p != bin.size()) return false;
	gras.clear();
	vol[WEI].clear();
	for (int laag = 0; laag < WEI; laag++) {
		const int m = static_cast<int>(MATEN[laag]), rij = N / m, masker = laag == OEVER ? 3 : laag == KRUIDEN ? 12 : 48;
		vol[laag].assign(static_cast<size_t>(rij) * rij, false);
		for (int z = 0; z < N; z++) {
			for (int x = 0; x < N; x++) if (wat[plek(x, z)] & masker) vol[laag][static_cast<size_t>(z / m) * rij + static_cast<size_t>(x / m)] = true;
		}
	}
	land = &kaart;
	return true;
}

bool Groei::lees_gras(const std::string& bin) {
	if (bin.empty()) return true;
	size_t p = 0;
	std::vector<uint8_t> g;
	if (!pak_uit(bin, p, static_cast<size_t>(N) * N, g) || p != bin.size()) return false;
	const int m = static_cast<int>(MATEN[WEI]), rij = N / m;
	vol[WEI].assign(static_cast<size_t>(rij) * rij, false);
	for (int z = 0; z < N; z++) {
		for (int x = 0; x < N; x++) if (g[plek(x, z)]) vol[WEI][static_cast<size_t>(z / m) * rij + static_cast<size_t>(x / m)] = true;
	}
	gras = std::move(g);
	return true;
}

/// Kop: aantal vakken (i32). Dan per vak i, j (i16) en zijn hoogtes (i16), en daarna van alle vakken achter elkaar het gras.
bool Groei::lees_strook(const std::string& bin) {
	strook.clear();
	if (bin.empty()) return true;
	int32_t n = 0;
	constexpr size_t KOP = 4 + sizeof(Strook::grond);
	if (bin.size() < 4) return false;
	std::memcpy(&n, bin.data(), 4);
	size_t p = 4 + static_cast<size_t>(std::max(n, 0)) * KOP;
	std::vector<uint8_t> g;
	if (n < 0 || p > bin.size() || !pak_uit(bin, p, static_cast<size_t>(n) * Strook::M * Strook::M, g) || p != bin.size()) return false;
	for (int32_t k = 0; k < n; k++) {
		int16_t ij[2];
		const char* q = bin.data() + 4 + static_cast<size_t>(k) * KOP;
		std::memcpy(ij, q, 4);
		Strook& s = strook[sleutel(ij[0], ij[1])];
		std::memcpy(s.grond.data(), q + 4, sizeof(s.grond));
		std::copy_n(g.begin() + static_cast<std::ptrdiff_t>(k) * Strook::M * Strook::M, Strook::M * Strook::M, s.gras.begin());
	}
	return true;
}

double Groei::Strook::land(double x, double z) const {
	const double fx = std::clamp(x * 0.5, 0.0, P - 1.001), fz = std::clamp(z * 0.5, 0.0, P - 1.001);
	const int i = static_cast<int>(fx), j = static_cast<int>(fz);
	const int16_t* k = &grond[static_cast<size_t>(j * P + i)];
	return 0.01 * ((k[0] * (1.0 - fx + i) + k[1] * (fx - i)) * (1.0 - fz + j) + (k[P] * (1.0 - fx + i) + k[P + 1] * (fx - i)) * (fz - j));
}

bool Groei::iets(GroeiLaag laag, int i, int j) const {
	if (laag == WEI && land && strook.count(sleutel(i, j))) return true;
	const int m = static_cast<int>(MATEN[laag]), rij = N / m, a = i + HALF / m, b = j + HALF / m;
	return land && !vol[laag].empty() && a >= 0 && b >= 0 && a < rij && b < rij && vol[laag][static_cast<size_t>(b) * rij + static_cast<size_t>(a)];
}

bool Groei::riet(double x, double z) const {
	const int a = static_cast<int>(std::floor(x)) + HALF, b = static_cast<int>(std::floor(z)) + HALF;
	return land && a >= 0 && b >= 0 && a < N && b < N && (wat[plek(a, b)] & 3) == 1 && (dicht[plek(a, b)] & 127) > 0;
}

void Groei::vak(GroeiLaag laag, int i, int j, Vakplanten& uit) const {
	for (auto& u : uit) u.clear();
	if (!iets(laag, i, j)) return;
	const int m = static_cast<int>(MATEN[laag]);
	Toeval t{schud(static_cast<uint32_t>(i) * 73856093U ^ static_cast<uint32_t>(j) * 19349663U ^ static_cast<uint32_t>(laag) * 83492791U)};
	const auto los = laag == WEI ? strook.find(sleutel(i, j)) : strook.end();
	const Strook* eigen = los == strook.end() ? nullptr : &los->second;
	const auto op = [&](double x, double z) { return eigen ? eigen->land(x - i * m, z - j * m) : land->land(x, z); };
	const auto zet = [&](GroeiSoort s, double x, double z, double breed, double hoog, double draai) {
		const double y = op(x, z);
		uit[s].push_back({static_cast<float>(x), static_cast<float>(y - 0.01), static_cast<float>(z), static_cast<float>(draai), static_cast<float>(breed), static_cast<float>(hoog),
				static_cast<float>(op(x + 0.5, z) - op(x - 0.5, z)), static_cast<float>(op(x, z + 0.5) - op(x, z - 0.5))});
	};
	/// Verschuiving van een korte pol: vrij in het gras, maar aan een pad of muur van de rand af. Verder van het water is
	/// het gras om en om weggelaten (gras.py), dus pas zonder gras op een en op twee meter is het een rand.
	const auto kaal = [&](int a, int b) {
		if (eigen) return a >= 0 && b >= 0 && a < m && b < m && eigen->gras[static_cast<size_t>(b * m + a)] == 0;
		const int u = i * m + a + HALF, v = j * m + b + HALF;
		return u >= 0 && v >= 0 && u < N && v < N && gras[plek(u, v)] == 0;
	};
	const auto schuif = [&](bool min, bool plus) { return t.tussen(min ? 0.1 : -0.4, plus ? -0.1 : 0.4) * (min && plus ? 0.0 : 1.0); };
	/// Ergens in een vakje van een meter; in het water staat hij op de bodem net onder het oppervlak.
	const auto pol = [&](GroeiSoort s, double x, double z, double breed, double hoog) {
		const double px = x + t.r() - 0.5, pz = z + t.r() - 0.5, y = s == LELIE ? 0.05 : std::max(land->land(px, pz), -0.25);
		if (s != RIET && s != LELIE && std::abs(op(px + 0.3, pz) - op(px - 0.3, pz)) + std::abs(op(px, pz + 0.3) - op(px, pz - 0.3)) > 0.35) return;      // niet halverwege de beschoeiing
		uit[s].push_back({static_cast<float>(px), static_cast<float>(y - 0.03), static_cast<float>(pz), static_cast<float>(t.r() * TAU_), static_cast<float>(breed), static_cast<float>(hoog), 0.0f, 0.0f});
	};
	for (int b = 0; b < m; b++) {
		for (int a = 0; a < m; a++) {
			const double x = i * m + a + 0.5, z = j * m + b + 0.5;
			const size_t p = eigen ? static_cast<size_t>(b * m + a) : plek(i * m + a + HALF, j * m + b + HALF);
			if (laag == WEI) {
				const int lang = eigen ? eigen->gras[p] : gras[p];
				if (lang == 0) continue;
				if (lang <= GEMAAID) {      // los van het raster en in drie soorten door elkaar, anders zie je rijen
					const bool west = kaal(a - 1, b) && kaal(a - 2, b), oost = kaal(a + 1, b) && kaal(a + 2, b);
					const bool noord = kaal(a, b - 1) && kaal(a, b - 2), zuid = kaal(a, b + 1) && kaal(a, b + 2);
					const double px = x + schuif(west, oost), pz = z + schuif(noord, zuid), smal = west || oost || noord || zuid ? 0.65 : 1.0;
					const double h = lang * 0.02 * (1.0 + 0.35 * vlekken(px, pz, 0.09, 33) + 0.6 * vlekken(px, pz, 0.45, 34)) * t.tussen(0.85, 1.15);
					zet(static_cast<GroeiSoort>(KORT + static_cast<int>(t.r() * 3.0)), px, pz, smal * t.tussen(0.95, 1.25), std::max(h, 0.06), t.r() * TAU_);
					continue;
				}
				const double hoog = lang * 0.02 * (1.0 + 0.9 * vlekken(x, z, 0.09, 33) + 0.8 * vlekken(x, z, 0.45, 34)) * t.tussen(0.7, 1.3);      // plekken en pollen met langer en korter gras
				zet(WEIDE, x + t.tussen(-0.2, 0.2), z + t.tussen(-0.2, 0.2), t.tussen(0.95, 1.15), std::max(hoog, 0.06), t.r() * TAU_);
				continue;
			}
			const int w = wat[p];
			if (laag == OEVER) {
				if ((w & 3) == 0) continue;
				const double hoog = hoogte[p] * 0.05, n = (dicht[p] & 127) / 15.0, vlek = 0.5 + 0.9 * vlekken(x, z, 0.05, 9);
				if ((w & 3) == 1) {
					if (vlek <= 0.12) continue;      // hier en daar een gat in de kraag
					for (int q = t.aantal(n); q > 0; q--) pol(RIET, x, z, 1.0, hoog * t.tussen(0.75, 1.1) * (0.75 + 0.25 * glad(0.12, 0.4, vlek)));
				} else if ((w & 3) == 2) {
					for (int q = t.aantal(n); q > 0; q--) pol(GRAS, x, z, std::clamp(hoog * 2.5, 0.7, 1.2), hoog * t.tussen(0.7, 1.25));
					if ((dicht[p] & 128) && vlek > 0.5 && t.r() < 0.30) {
						const GroeiSoort s = static_cast<GroeiSoort>(PAARS + static_cast<int>(t.r() * 3.0));
						pol(s, x, z, 1.0, std::max(hoog, 0.3) * (s == PAARS ? 1.5 : 1.1));
					}
				} else if (vlekken(x + 214.0, z, 0.07, 9) > 0.12) {
					for (int q = t.aantal(n); q > 0; q--) pol(LELIE, x, z, t.tussen(0.7, 1.2), 1.0);
				}
				continue;
			}
			if (laag == GRASVELD) {
				if ((w & 48) == 0) continue;
				const bool bloemen = (w & 48) == 16 && vlekken(x + 69.0, z, 0.078, 21) > 0.22;
				zet(bloemen ? MADELIEF : GAZON, x + t.tussen(-0.35, 0.35), z + t.tussen(-0.35, 0.35), t.tussen(0.95, 1.15), t.tussen(0.8, 1.2), t.r() * TAU_);
				continue;
			}
			const int kruid = (w >> 2) & 3;
			if (kruid == 0) continue;
			const double lx = x + t.tussen(-0.4, 0.4), lz = z + t.tussen(-0.4, 0.4), draai = t.r() * TAU_;
			if (kruid == ZOOM) {
				if (t.r() >= 0.7) continue;
				const double k = t.r();
				zet(k < 0.12 ? FLUITENKRUID : k < 0.22 ? MARGRIET : k < 0.32 ? KROPAAR : BOSKORTSTEEL, lx, lz, t.tussen(0.5, 0.8), t.tussen(0.4, 0.7), draai);
				continue;
			}
			if (kruid == LANGS_PAD) {
				if (t.r() < 0.8) zet(BOSKORTSTEEL, lx, lz, 0.6, t.tussen(0.25, 0.45), draai);
				continue;
			}
			const double vlek = vlekken(x, z, 0.06, 21), vlek2 = vlekken(x + 500.0, z, 0.048, 21), nat = water[p] * 0.1;
			for (int q = 0; q < 2; q++) {      // overal een laag van gras en varens, zodat er geen kale grond is
				const bool varen = vlek2 > 0.05 && t.r() < 0.6;
				const double px = x + t.tussen(-0.5, 0.5), pz = z + t.tussen(-0.5, 0.5), br = t.tussen(0.8, 1.2), ho = t.tussen(0.4, 0.75);
				zet(varen ? WIJFJESVAREN : BOSKORTSTEEL, px, pz, br, ho, t.r() * TAU_);
			}
			const double k = t.r();
			if (nat < 2.2 && t.r() < 0.5) {
				zet(k < 0.12 ? KATTENSTAART : k < 0.4 ? LIS : BOSKORTSTEEL, lx, lz, 0.8, t.tussen(0.5, 0.95), draai);
			} else if (t.r() < 0.02 + 0.10 * glad(0.0, 0.4, vlek) + 0.05 * glad(6.0, 2.0, nat)) {
				const bool haz = vlek2 > 0.0;
				const double h = t.tussen(1.0, 2.2) / (haz ? 4.243 : 5.017);      // 1 tot 2,2 m; het model is een volle struik (assets/bos/maten.json)
				zet(haz ? HAZELAAR : VLIER, lx, lz, h * t.tussen(0.95, 1.25), h, draai);
			} else if (vlek2 > 0.02 && t.r() < 0.6) {
				zet(vlek > 0.1 ? ADELAARSVAREN : WIJFJESVAREN, lx, lz, t.tussen(0.9, 1.3), t.tussen(0.6, 1.0), draai);
			} else if (t.r() < 0.75) {
				zet(k < 0.14 ? FLUITENKRUID : k < 0.22 ? KROPAAR : BOSKORTSTEEL, lx, lz, 0.8, t.tussen(0.35, 0.75), draai);
			}
		}
	}
}

}  // namespace vletspel
