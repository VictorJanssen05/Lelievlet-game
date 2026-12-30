// De twee sluizen van de vaarroute: Kralingseverlaat (plas en Boezem) en de Bergsluis (Boezem en Schie). Naar scripts/world/route/vaarroute.gd.
// Alles volgt uit de tijd waarop iemand op de knop drukte, dus bij samen zeilen ziet iedereen hetzelfde.
#pragma once
#include <string>
#include <vector>

#include "../bron/gd.h"

namespace route {

using namespace zeil;

enum Water { PLAS, BOEZEM, SCHIE, KOLK };              // KOLK + nummer van de sluis
constexpr double PEIL[3] = {0.0, 1.35, 1.95};          // m boven de plas
constexpr double BRUG_OOST = -780.0;                   // ten oosten hiervan is er geen sluis, brug of ander peil

struct Sluis {
	std::string naam;
	Vector2 a, b, r, q;      // deur a en b, richting langs en dwars
	double half = 0.0, lang = 0.0;
};

class Sluizen {
public:
	static constexpr double DICHT = 8.0, VUL = 26.0, OPEN = 8.0;      // s: deuren dicht, schuiven open en de kolk vullen of legen, deuren open
	static constexpr double SCHUT = DICHT + VUL + OPEN;
	static constexpr double DEUR_R = 0.14;
	static constexpr double SCHUIF = 4.0;                             // s om de schuiven op te draaien
	static constexpr double KADE[2] = {2.2, 2.6};                     // m boven de plas

	void lees(const Variant& lijst);
	/// Bij welk water hoort deze plek?
	int gebied(double x, double z) const;
	double peil(double x, double z, double t) const;
	double peil_vast(double x, double z) const;      // zonder op het schutten te letten: een kolk telt als het lage water
	double kolk_peil(int nr, double t) const;
	/// Hoe ver de schuiven in de deur aan deze kant open staan, 0..1. Alleen in de deur die daarna opengaat.
	double schuif_open(int nr, int kant, double t) const;
	/// m/s waarmee het water in de kolk stijgt (+) of zakt (-).
	double stijging(int nr, double t) const;
	/// m dat het water aan de hoge kant van dit paar deuren hoger staat dan aan de lage kant.
	double verval(int nr, int kant, double t) const;
	/// Hoe hard het door de schuiven spuit, 0..1; 1 is met alles open en het volle verschil.
	double straal(int nr, double t) const;
	/// N waarmee het stromende water een boot hier meetrekt.
	Vector2 stroom(const Vector2& p, double t) const;
	/// Ligt deze plek van de wal aan een sluis? Dan komt hier de hoogte van de kade in, m boven de plas.
	bool kade_bij(const Vector2& p, double& hoogte) const;
	/// De kolk waar deze plek in ligt (0 of 1), -1 als het geen kolk is.
	int kolk(const Vector2& p) const { return gebied(p.x, p.y) - KOLK; }
	/// m dwars van het midden van die kolk, + is de kant van q; ook voor plekken naast de kolk.
	double opzij(int nr, const Vector2& p) const { return (p - lijst[static_cast<size_t>(nr)].a).dot(lijst[static_cast<size_t>(nr)].q); }
	/// De bolder op de kade het dichtst bij deze plek in een kolk: het midden van de kop, m boven de plas.
	Vector3 bolder(const Vector2& p) const;
	/// Alle bolders langs de kolk waar p in ligt, tot reik m van p. Ligt p niet in een kolk, dan geen: over de hoge kade gooit niemand heen.
	void bolders_bij(const Vector2& p, double reik, std::vector<Vector3>& uit) const;
	/// Waar een lijn naar deze bolder over de rand van de kade gaat: net boven en net voor de dekstenen.
	Vector3 over_rand(const Vector3& bolder) const;
	bool in_kolk(const Vector2& p) const { return gebied(p.x, p.y) >= KOLK; }
	double deur_open(int nr, int kant, double t) const;      // 0..1
	double bezig(int nr, double t) const;                    // s tot de deuren open zijn
	double ver(const Vector2& p) const;                      // m tot de dichtstbijzijnde sluis
	int knop_bij(const Vector2& p) const;                    // sluis waar je hier de knop van kunt bedienen, of -1
	/// Op de knop drukken. Leeg als het schutten begint, anders waarom niet. boten: hun midden; romp: punten langs de rand van een lang schip.
	std::string schut(const Vector2& p, double t, const std::vector<Vector2>& boten, const std::vector<Vector2>& romp = {});
	/// Van het hoge naar het lage water: die kant spuit het altijd op.
	Vector2 omlaag(int nr) const { return lijst[static_cast<size_t>(nr)].r * (nr == 0 ? 1.0 : -1.0); }
	struct Blad { Vector2 scharnier, eind; };
	/// De twee deurbladen aan kant 0 (a) of 1 (b).
	void bladen(int nr, int kant, double open, Blad uit[2]) const;
	/// De deuren waar je hier tegenaan kunt varen, erbij in uit.
	void deuren_bij(double x, double z, double t, Variant& uit, double vrij = 2.4) const;      // vrij, m: wie zo ver in de opening ligt, krijgt de deur niet dwars door de boot
	/// Dezelfde deuren, maar dik aan de kant waar de boot niet is: hiertegen botst hij.
	void deuren_dik(double x, double z, double t, Variant& uit) const;
	static int water_aan(int nr, int kant) { return kant == (nr == 0 ? 0 : 1) ? (nr == 0 ? BOEZEM : SCHIE) : (nr == 0 ? PLAS : BOEZEM); }

	std::vector<Sluis> lijst;
	struct Stand { int kant; double toen; } stand[2] = {{1, -1000.0}, {0, -1000.0}};      // welke kant opengaat, en wanneer er gedrukt is
};

}  // namespace route
