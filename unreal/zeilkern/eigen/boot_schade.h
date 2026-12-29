// De schade van één boot of één stuk houtwerk: de plekken met hun raster, de deuken die je heet stookt, en het vel dat eroverheen getekend wordt
// (scripts/gameplay/boot_schade.gd). Wat een botsing aanricht staat in schade_regels.h, het klussen aan een plek in klus_plek.h.
#pragma once
#include <map>
#include <memory>
#include <string>
#include <vector>

#include "klus_plek.h"
#include "romp.h"
#include "schade_regels.h"

namespace eigen {

/// Wat Unreal tekent (VletSchade.cpp): losse driehoeken over de romp, en drie plaatjes voor het materiaal M_schade.
struct SchadeBeeld {
	static constexpr int VAKKEN = 8, PLEKKEN = VAKKEN * VAKKEN, ZIJDE = VAKKEN * KlusPlek::N, RIJEN = 3;
	int vorm_versie = 0, plaat_versie = 0;                     // gaat omhoog als vel, of a, b en eig veranderd zijn
	std::vector<float> punten, normalen, uv;                   // 3, 3 en 2 per punt, in de assen van de boot; uv = plek in de plaatjes
	std::vector<uint8_t> a, b;                                 // ZIJDE x ZIJDE x 4: schade, fijn, vuil, sop en nat, verf, vorm, 0
	std::vector<uint8_t> eig;                                  // PLEKKEN x RIJEN x 4: kleur en hout; ernst, maat / 0,6 m, zaad, droog; wijs, gaaf, hitte, gronden
};

class BootSchade {
public:
	enum Stook { GEEN_DEUK, HEET, KOUD, BEZIG, DEUK_ERUIT };
	static constexpr double VERS = 5.0;                        // s dat nieuwe verf nog nat glanst
	static constexpr double GENOEG_HEET = 0.35;                // vanaf hier geeft het staal mee onder de hamer
	static constexpr double ZELF_R = 0.17;                     // m, halve zijde van een plek die je zelf opschuurt

	/// huid is alleen nodig om te stoken. De romp mag later pas ingelezen worden: tot dan is er niets te zien.
	BootSchade(const Romp& r, const Huid& h) : romp(r), huid(h) {}
	uint32_t lak = 0;                                          // sRGB, kleur van gelakt hout; 0 = die uit klus_spullen.h

	/// Neem over wat er in de staat veranderde. Aan plekken die gelijk bleven, blijft je werk zitten.
	void neem_over(const Schade& s);
	/// Zet de plekken terug in de staat. Ja: er veranderde iets.
	bool bewaar(Schade& s) const;
	/// Drogen, afkoelen, en plekken waarvan de nieuwe verf droog is weghalen. Zoveel zijn er nu echt gerepareerd.
	int verder(double dt);
	void ruim_op();                                            // plekken waar je alleen even overheen hebt geveegd, vergeten
	int open_plekken() const;

	struct Raak { KlusPlek* plek = nullptr; double u = 0.0, v = 0.0; Plaats punt; };
	/// Welke plek raakt een kijklijn binnen ver m? houd: waar je al mee bezig bent, die houd je zolang je er niet vanaf gaat.
	Raak raak(const Plaats& van, const Plaats& richting, double ver, const KlusPlek* houd = nullptr) const;
	/// Begin een plek op goede verf. Leeg, of waarom het hier niet kan.
	std::string begin_plek(const Romp::Raak& hier);
	void wijs_aan(const KlusPlek* k) { wijs = k; }             // de rand licht op

	const Deuk* deuk_bij(const Plaats& q) const;
	double warm(const Deuk& d) const;                          // 0 koud .. 1 roodgloeiend
	Stook stook(Schade& s, const Plaats& q, double dt, int64_t tijd);
	Stook sla(Schade& s, const Plaats& q, double dt);          // de hamer
	const std::vector<Kuil>& kuil() const { return putten; }
	int deuk_versie() const { return deuken_versie; }

	/// De leiding repareert alle deuken, of al het lakwerk. Hoeveel het er waren; schuurplekken op goede verf tellen niet.
	int leiding(Schade& s, bool deuken);

	/// Werk het beeld bij.
	const SchadeBeeld& beeld();

private:
	struct Bezit { std::unique_ptr<KlusPlek> k; int vak; std::vector<float> p, n, uv; };
	const Romp& romp;
	const Huid& huid;
	std::vector<Bezit> bezit;
	std::vector<Deuk> deuken;
	std::vector<Kuil> putten;
	std::map<int, double> hitte;                               // nummer van de deuk -> warm, alleen tijdens het klussen
	const KlusPlek* wijs = nullptr;
	SchadeBeeld b;
	int deuken_versie = 0;
	double deuk_t = 0.0;
	bool nieuwe_vorm = true;

	bool erbij(const SchadePlek& p, bool altijd);
	void zet_deuken(const std::vector<Deuk>& d);
	void maak_vel(Bezit& q) const;
	void teken(const Bezit& q);
};

}  // namespace eigen
