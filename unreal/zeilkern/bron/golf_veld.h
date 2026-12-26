// Gemaakt uit scripts/core/golf_veld.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"

namespace zeil {

class GolfVeld {
public:
	// Windgolven op de plas: groei uit wind, strijklengte en diepte, en een golfveld uit een JONSWAP-spectrum.
	// Port van de MATLAB-bestanden golfgroei.m, beaufort.m, strijklengte.m en golfveld_init.m / golfveld_hoogte.m.
	//
	// - golfgroei(): Hs en Tp met de groeikrommen van Young & Verhagen (1996), ook gebruikt voor het IJsselmeer:
	//   ondiep water remt de groei. De duur wordt een effectieve strijklengte (JONSWAP); de kleinste beperkt.
	// - Strijklengte per punt: LakeData.update_golfgroei() loopt bovenwinds tot de wal. Onder de hogerwal ~0
	//   (vlak water), voor de lagerwal het grootst. Luwte achter een eiland volgt vanzelf.
	// - Golfveld: NF frequenties x ND golven per frequentie, elk met een eigen willekeurige richting rond de wind
	//   (cos^2s-spreiding) en fase (vaste seed: elke computer rekent hetzelfde). Per punt bepalen de eigen Hs en Tp de
	//   amplitudes (JONSWAP-vorm, geschaald zodat 4 sqrt(variantie) = Hs), dus onder de wal bouwen de golven geleidelijk op.
	//   Waterdeeltjes draaien rondjes (Gerstner): scherpe toppen en vlakke dalen. Naar golfsimulatie.html van Victor.
	//   Dezelfde som staat in shaders/plasgolven.gdshaderinc.

	static constexpr double G = 9.81;
	static constexpr int64_t NF = 16;  // frequenties
	static constexpr int64_t ND = 3;  // golven per frequentie
	static constexpr int64_t N = NF * ND;  // componenten (48)
	static constexpr double GAMMA = 3.3;  // JONSWAP-piekfactor
	static constexpr double SPREAD_S = 10.0;  // richtingsspreiding cos^2s (hoger = smaller)
	static constexpr double DIEPTE_PLAS = 2.6;  // m, voor de dispersie (bodem van de plas, LakeData.ground_h)
	static constexpr double L_MIN = 0.5;  // m, kortste golf in het veld (kortere doet de rimpel in de shader)
	static constexpr double DUUR_UUR = GD_INF;  // de wind waait al lang
	static constexpr int64_t SEED = 1;
	static constexpr double SCHERP = 0.95;  // samen zijn de uitwijkingen nooit groter dan dit deel van omslaan
	static constexpr int64_t TP_N = 32;  // rijen in de tabel met amplitudes
	static constexpr int64_t RIJ = NF + 4;  // per rij: amplitude per golf bij Hs = 1 m, dan steilte, opzet, spreiding van de steilte, 0
	// [Hs, Tp] (m, s) voor wind U10 (m/s), strijklengte F (m), duur (uur, INF = onbeperkt), diepte (m, INF = diep).
	static Vector2 golfgroei(double u10, double strijk, double duur_uur = GD_INF, double diepte = GD_INF);
	// Windsnelheid (m/s) bij windkracht (Bft): U = 0.836 B^1.5.
	static double beaufort(double bft);
	// Golfgetal k bij hoekfrequentie w op diepte h (benadering van Eckart, binnen ~5 %).
	static double golfgetal(double w, double h);
	// De componenten voor een plas met piekperiodes tussen tp_min en tp_max, wind uit wind_from (rad, nautisch).
	// Terug: {f: PackedFloat32Array(NF), df: ..., comp: Array van {dx, dz, k, w, ph, fi}} met fi de index van de frequentie,
	// van lang naar kort.
	static Variant componenten(double tp_min, double tp_max, double wind_from);
	// Tabel met de golfvorm bij TP_N piekperiodes van tp_min tot tp_max, voor Hs = 1 m. Alles is evenredig met Hs (de opzet met
	// Hs^2), dus wie de Hs en Tp van een plek weet, heeft zo zijn golven. Eén rij: zie RIJ.
	static PackedFloat32Array tabel(double tp_min, double tp_max, const PackedFloat32Array& fs, const PackedFloat32Array& dfs, const PackedFloat32Array& k);
	// Amplitude per frequentie (m) bij de lokale Hs en Tp: sqrt(2 E_i), E_i = JONSWAP-variantie in band i,
	// geschaald zodat de totale variantie (Hs/4)^2 is.
	static void amplitudes(double hs, double tp, const PackedFloat32Array& fs, const PackedFloat32Array& dfs, PackedFloat32Array& out);
	// Hoeveel keer de gewone spreiding een top steiler moet zijn om wit te worden: dan is er zoveel schuim als op echt water bij
	// deze wind (Monahan & O'Muircheartaigh, 1980). De steilte is een som van veel golven, dus normaal verdeeld.
	static double schuimgrens(double u10);
};

}  // namespace zeil
