// Gemaakt uit scripts/core/golf_veld.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#include "golf_veld.h"

namespace zeil {

// [Hs, Tp] (m, s) voor wind U10 (m/s), strijklengte F (m), duur (uur, INF = onbeperkt), diepte (m, INF = diep).
Vector2 GolfVeld::golfgroei(double u10, double strijk, double duur_uur, double diepte) {
	if (u10 <= 0.1 || strijk <= 0.0) {
		return Vector2::ZERO;
	}
	double u = maxf(u10, 0.1);
	double f = strijk;
	if (duur_uur < GD_INF) {
		double t = duur_uur * 3600.0;
		double f_duur = (u * u / G) * std::pow(G * t / (68.8 * u), 1.5);  // g t/U = 68.8 (g F/U^2)^(2/3)
		f = minf(f, f_duur);
	}
	if (f <= 0.0) {
		return Vector2::ZERO;
	}
	double fd = G * f / (u * u);
	double a1 = 1.0;
	double a2 = 1.0;
	if (diepte < GD_INF) {
		double dd = G * diepte / (u * u);
		a1 = std::tanh(0.493 * std::pow(dd, 0.75));
		a2 = std::tanh(0.331 * std::pow(dd, 1.01));
	}
	double b1 = 3.13e-3 * std::pow(fd, 0.57);
	double b2 = 5.215e-4 * std::pow(fd, 0.73);
	double hd = 0.241 * std::pow(a1 * std::tanh(b1 / a1), 0.87);  // g Hs / U^2
	double td = 7.519 * std::pow(a2 * std::tanh(b2 / a2), 0.37);  // g Tp / U
	return Vector2(hd * u * u / G, td * u / G);
}

// Windsnelheid (m/s) bij windkracht (Bft): U = 0.836 B^1.5.
double GolfVeld::beaufort(double bft) {
	return 0.836 * std::pow(bft, 1.5);
}

// Golfgetal k bij hoekfrequentie w op diepte h (benadering van Eckart, binnen ~5 %).
double GolfVeld::golfgetal(double w, double h) {
	return (w * w / G) / std::sqrt(std::tanh(w * w * h / G));
}

// De componenten voor een plas met piekperiodes tussen tp_min en tp_max, wind uit wind_from (rad, nautisch).
// Terug: {f: PackedFloat32Array(NF), df: ..., comp: Array van {dx, dz, k, w, ph, fi}} met fi de index van de frequentie,
// van lang naar kort.
Variant GolfVeld::componenten(double tp_min, double tp_max, double wind_from) {
	RandomNumberGenerator rng;
	rng.zet_seed(SEED);
	double f_max = std::sqrt(G / (GD_TAU * L_MIN));
	double f_min = 0.6 / maxf(tp_max, 0.2);
	double f_hoog = minf(3.0 / maxf(tp_min, 0.1), f_max);
	if (f_hoog <= f_min * 1.5) {
		f_hoog = f_min * 1.5;
	}
	PackedFloat32Array fs;
	PackedFloat32Array dfs;
	double lo = std::log(f_min);
	double hi = std::log(f_hoog);
	for (int64_t i = 0; i < NF; i++) {
		double r0 = std::exp(lerpf(lo, hi, getal(i) / NF));
		double r1 = std::exp(lerpf(lo, hi, getal(i + 1) / NF));
		fs.append(r0 + rng.randf() * (r1 - r0));
		dfs.append(r1 - r0);
	}
	// golven lopen met de wind mee: richting waar de lucht heen gaat (EnvState.wind_vec)
	double th_m = std::atan2(std::cos(wind_from), -std::sin(wind_from));
	Variant comp = Variant::lijst({});
	for (int64_t i = 0; i < NF; i++) {
		double w = GD_TAU * fs[i];
		double k = golfgetal(w, DIEPTE_PLAS);
		for (int64_t j = 0; j < ND; j++) {
			double th = 0.0;
			while (true) {  // trek een richting uit de spreiding
				th = (rng.randf() - 0.5) * GD_PI;
				if (rng.randf() < std::pow(std::cos(th * 0.5), 2.0 * SPREAD_S)) {
					break;
				}
			}
			comp.append(Variant::boek({{"dx", std::cos(th_m + th)}, {"dz", std::sin(th_m + th)}, {"k", k}, {"w", w}, {"ph", rng.randf() * GD_TAU}, {"fi", i}}));
		}
	}
	return Variant::boek({{"f", fs}, {"df", dfs}, {"comp", comp}});
}

// Tabel met de golfvorm bij TP_N piekperiodes van tp_min tot tp_max, voor Hs = 1 m. Alles is evenredig met Hs (de opzet met
// Hs^2), dus wie de Hs en Tp van een plek weet, heeft zo zijn golven. Eén rij: zie RIJ.
PackedFloat32Array GolfVeld::tabel(double tp_min, double tp_max, const PackedFloat32Array& fs, const PackedFloat32Array& dfs, const PackedFloat32Array& k) {
	PackedFloat32Array uit;
	PackedFloat32Array amp;
	amp.resize(NF);
	for (int64_t r = 0; r < TP_N; r++) {
		amplitudes(1.0, lerpf(tp_min, tp_max, r / (TP_N - 1.0)), fs, dfs, amp);
		double steil = 0.0;
		double opzet = 0.0;
		double spreid = 0.0;
		for (int64_t i = 0; i < NF; i++) {
			double a = amp[i] / std::sqrt(ND);
			double ki = k[i * ND];
			double plat = 1.0 / std::tanh(ki * DIEPTE_PLAS);
			uit.append(a);
			steil += ND * a * ki * plat;
			opzet += ND * 0.5 * ki * a * a * plat;
			spreid += ND * 0.5 * std::pow(a * ki * plat, 2.0);
		}
		uit.append(steil);
		uit.append(opzet);
		uit.append(std::sqrt(spreid));
		uit.append(0.0);
	}
	return uit;
}

// Amplitude per frequentie (m) bij de lokale Hs en Tp: sqrt(2 E_i), E_i = JONSWAP-variantie in band i,
// geschaald zodat de totale variantie (Hs/4)^2 is.
void GolfVeld::amplitudes(double hs, double tp, const PackedFloat32Array& fs, const PackedFloat32Array& dfs, PackedFloat32Array& out) {
	if (hs <= 1e-3 || tp <= 0.0) {
		out.fill(0.0);
		return;
	}
	double fp = 1.0 / tp;
	double totaal = 0.0;
	for (int64_t i = 0; i < NF; i++) {
		double f = fs[i];
		double sig = f <= fp ? 0.07 : 0.09;
		double r = std::exp(-(f - fp) * (f - fp) / (2.0 * sig * sig * fp * fp));
		double s = std::pow(f, -5.0) * std::exp(-1.25 * std::pow(fp / f, 4.0)) * std::pow(GAMMA, r) * dfs[i];
		out[i] = s;
		totaal += s;
	}
	double schaal = (hs * 0.25) * (hs * 0.25) / maxf(totaal, 1e-12);
	for (int64_t i = 0; i < NF; i++) {
		out[i] = std::sqrt(2.0 * out[i] * schaal);
	}
}

// Hoeveel keer de gewone spreiding een top steiler moet zijn om wit te worden: dan is er zoveel schuim als op echt water bij
// deze wind (Monahan & O'Muircheartaigh, 1980). De steilte is een som van veel golven, dus normaal verdeeld.
double GolfVeld::schuimgrens(double u10) {
	double wit = minf(0.3, 3.84e-6 * std::pow(maxf(u10, 0.0), 3.41));
	if (wit < 1e-4) {
		return 10.0;
	}
	double q = std::sqrt(-2.0 * std::log(wit));
	return q - (2.30753 + 0.27061 * q) / (1.0 + 0.99229 * q + 0.04481 * q * q);
}

}  // namespace zeil
