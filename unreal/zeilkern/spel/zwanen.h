// De knobbelzwanen langs de oever: ze zwemmen met zijn tweeën, eten, poetsen, rusten en gaan voor een boot opzij. Alleen beeld: geen boot voelt ze.
// Het model is Bron/zwaan.glb met botten in zijn hals (gereedschap/zwaan/maak_zwaan.py); welke houding daarbij hoort staat in zwaan_houding.cpp.
#pragma once
#include <functional>
#include <vector>

#include "../bron/gd.h"
#include "beeld.h"

namespace vletspel {

/// Hoe hij zijn hals houdt: hoeken in graden per gewricht, omhoog en opzij. Sommen tellen door naar de kop.
struct ZwaanHouding {
	double omhoog[7] = {}, opzij[7] = {};
	void naar(const ZwaanHouding& h, double deel);
	/// kijk: graden die de kop naar rechts draait, los van de houding.
	void botten(float* uit, double kijk) const;
};

struct Zwaan {
	enum Doet { ZWEMT, RUST, EET, POETST, KIJKT_OP, SOORTEN } doet = ZWEMT;
	zeil::Vector2 plek, thuis;
	double koers = 0.0, vaart = 0.0, wil_vaart = 0.0, wil_koers = 0.0;      // rad (0 = oost, met de klok mee van boven), m/s
	int partner = -1;            // achter wie hij aan zwemt, -1 = hij bepaalt het zelf
	double nog = 0.0;            // s dat hij dit nog doet
	double slag = 0.0;           // fase van zijn poten
	double kijk = 0.0, wil_kijk = 0.0, kijk_nog = 0.0, schrik = 0.0;      // graden, graden, s, s
	double duik = 0.0;           // s in deze hap
	int kant = 1;                // waar hij zich poetst
	ZwaanHouding houding, onderweg;        // onderweg gaat voorop, zo begint en stopt elke beweging zacht
	std::vector<zeil::Vector2> palen;      // punten van steigers en palen in de buurt
	double zoek = 0.0;           // s tot hij daar weer naar kijkt
	static const ZwaanHouding& stand(Doet d, double duik);
};

class Zwanen {
public:
	static constexpr double DIEP_GENOEG = 5.0;      // m, zo ver blijven ze van de kant
	struct Boot {
		zeil::Vector2 plek, voor;              // midden, en waar de boeg heen wijst
		double half = 2.8, breed = 1.0;        // m
		zeil::Vector2 gang;                    // m/s
	};
	struct Water {
		std::function<double(double, double)> oever;      // m, onder nul is water
		std::function<double(double, double)> hoogte;     // m boven de plas
		std::function<void(const zeil::Vector2&, double, std::vector<zeil::Vector2>&)> palen;      // wat er in de buurt in het water staat
	};

	/// Een stel dicht bij waar je begint, de rest verspreid langs de oever tot half van het midden.
	void begin(const Water& water, const zeil::Vector2& start, double half, uint32_t zaad);
	void verder(const Water& water, const std::vector<Boot>& boten, const zeil::Vector2& oog, double dt);
	const std::vector<Zwaan>& lijst() const { return zwanen; }
	const std::vector<ZwaanBeeld>& beeld() const { return uit; }
	bool begonnen() const { return tijd > 0.0; }
	void leeg() { tijd = 0.0; zwanen.clear(); uit.clear(); vorig.clear(); }

private:
	std::vector<Zwaan> zwanen;
	std::vector<ZwaanBeeld> uit;
	std::vector<Boot> vorig;
	uint32_t dobbel = 1;
	double tijd = 0.0;

	double kans() { dobbel = dobbel * 1664525u + 1013904223u; return static_cast<double>(dobbel >> 8) / 16777216.0; }
	double tussen(double a, double b) { return a + (b - a) * kans(); }
	bool zet(const Water& water, const zeil::Vector2& bij, double van, double tot);
	void kies(Zwaan& z);
	/// Weg van een boot die eraan komt; ja als hij moet maken dat hij wegkomt.
	bool wijk(Zwaan& z, const std::vector<Boot>& boten);
	void stuur(Zwaan& z, const Water& water);
	void zwem(Zwaan& z, const std::vector<Boot>& boten, double dt);
	void beweeg(Zwaan& z, double dt);
	void teken(const Zwaan& z, const Water& water, ZwaanBeeld& b) const;
};

}  // namespace vletspel
