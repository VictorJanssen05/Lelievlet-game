// De golf achter de boot: scripts/physics/kielzog.gd en de baan uit scripts/render/boat_waves.gd, voor een vierkant stuk water.
// Gewone C++ zonder de zeilkern. De patronen komen uit data/kielzog.bin (tools/kielzog).
#pragma once
#include <cmath>
#include <cstdint>
#include <memory>
#include <string>
#include <vector>

namespace vletspel {

class Hekgolf {
public:
	static constexpr int N = 288;                 // punten per zijde
	static constexpr int BLOK = 32;               // punten per zijde van een blok; blokken mogen tegelijk gerekend worden
	static constexpr int TEGEL = 3;               // binnen een blok kiest elk vakje van 3 x 3 punten zelf welke stukken baan meetellen
	static constexpr int BLOKKEN = (N / BLOK) * (N / BLOK);
	static constexpr double TEXEL = 0.25;         // m

	/// Vaart in dezelfde soort boot als h, zonder het bestand nog eens te lezen.
	void neem_patroon(const Hekgolf& h);
	/// bin: de inhoud van kielzog.bin; de getallen van de vlet uit kielzog.json.
	bool lees(const std::string& bin, int nx, int ny, double x0, double dx, double stap, int laag, int lagen, double v0);
	void vergeet() { weg = true; }
	/// Elk beeld een keer: waar is de boot (m), hoe snel vaart hij (m/s) en hoe laat is het (s).
	void volg(double x, double z, double vx, double vz, double t);
	/// De boten in de buurt, na hun volg(): hun golven komen ook op dit vierkant. Hooguit BUREN, de rest telt niet mee.
	void zet_buren(const std::vector<const Hekgolf*>& boten);
	static constexpr size_t BUREN = 4;
	/// Legt het vierkant om de boot en zijn hekgolf. Ja: reken daarna elk blok een keer uit. Nee: het vorige veld is nog goed;
	/// 30 keer per seconde is genoeg, want ertussen schuift het beeld mee met de boot (schuif).
	bool begin();
	/// Rekent met de stand van het laatste begin(), dus het mag op de achtergrond terwijl volg() doorgaat. Na alle blokken: klaar(), en dan pas weer begin().
	void blok(int nr);
	void klaar();
	double hoogte(double x, double z) const;      // alleen van deze boot
	/// Per punt: hoogte (m), helling naar x en naar z, en hoe glad het water is in het spoor van de romp (0..1). Aan de rand loopt alles af naar 0.
	const std::vector<float>& veld() const { return uit; }
	double hoek_x() const { return uit_x; }       // plek van het eerste punt
	double hoek_z() const { return uit_z; }
	struct Plek2 { double x = 0.0, z = 0.0; };
	Plek2 veld_boot() const { return {uit_px, uit_pz}; }      // waar de boot was toen dit veld begon; lees dit en de hoek niet terwijl er blokken lopen
	/// Hoe ver de boot sindsdien voer, m. De golf vaart met de boot mee, dus schuif het veld elk beeld zo ver op: blijft het liggen, dan schokt de
	/// golf ten opzichte van de romp. Nul als de boot ergens anders is neergezet. Mag terwijl er blokken lopen.
	Plek2 schuif(const Plek2& toen) const { return weg || std::hypot(px - toen.x, pz - toen.z) > SPRONG ? Plek2{} : Plek2{px - toen.x, pz - toen.z}; }

private:
	struct Punt2 { double x, z, rx, rz, v, t; };
	struct Stuk { double lang, sterk0, sterk1, laag0, laag1; };      // per stuk baan: lengte, en aan begin en eind hoe sterk en welke laag
	/// De golven die een soort boot bij elke vaart maakt; verandert na het lezen niet meer, dus boten delen hem.
	struct Patroon {
		int nx = 0, ny = 0, lagen = 0;
		double x0 = 0.0, dx = 1.0, lr = 1.0, v0 = 1.0;
		std::vector<float> tabel;                 // alle lagen
		std::vector<double> rek;                  // per laag: (vaart van die laag)^2 / dx
		double laag_op(int i, double fx, double fy) const;
		double hoogte(double sterk, double laag, double vaart, double x, double y) const;
	};
	/// Alles waar de golf uit volgt: de baan (nieuwste eerst, de boot zelf vooraan), hoe laat het is en waar het vierkant ligt.
	struct Moment {
		std::shared_ptr<const Patroon> patroon;
		std::vector<Punt2> baan;
		std::vector<Stuk> stuk;
		double tijd = 0.0, ox = 0.0, oz = 0.0;
		int64_t nummer = PUNTEN * 12;             // van het nieuwste punt van de baan; telt door
	};
	static constexpr int PUNTEN = 99;
	static constexpr double SPRONG = 8.0;         // m in een keer: dan is de boot verplaatst
	bool weg = true;
	double t_veld = -1.0, px = 0.0, pz = 0.0, rx = 1.0, rz = 0.0, v = 0.0, uit_x = 0.0, uit_z = 0.0, uit_px = 0.0, uit_pz = 0.0;      // uit_px, uit_pz: waar de boot was bij het veld in uit
	std::vector<Punt2> punten;                    // nieuwste eerst
	Moment nu;
	std::vector<const Hekgolf*> buren;
	std::vector<Moment> werk;                     // waar de blokken nu mee rekenen: deze boot, en dan de buren
	std::vector<float> uit, werk_uit;

	static double spoor(const Moment& m, const int* welke, int n, double x, double z);
	static int zoek(const Moment& m, double x, double z, double straal, int* welke);
	/// De stukken baan in de buurt van een punt, per getal achter elkaar: begin, richting, 1 / lengte in het kwadraat, en welk stuk het is.
	struct Dichtbij { double ax[PUNTEN + 1], az[PUNTEN + 1], ex[PUNTEN + 1], ez[PUNTEN + 1], per[PUNTEN + 1]; int welke[PUNTEN + 1], n = 0; };
	static void leg_klaar(const Moment& m, const int* welke, int n, Dichtbij& k);
	static double meet(const Dichtbij& k, double x, double z, double* d, double* f);
	static void kies(const Moment& m, const Dichtbij& k, double x, double z, double straal, Dichtbij& uit_);
	static double som(const Moment& m, const Dichtbij& k, double x, double z);
};

}  // namespace vletspel
