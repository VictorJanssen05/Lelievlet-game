// Spetters bij de boeg en de windstrepen in de lucht (scripts/render/spray_and_streaks.gd en romp_spetters.gd).
// Alles in meters op de kaart. Tekenen doet VletEffect.cpp.
#pragma once
#include <cstdint>
#include <functional>
#include <vector>

#include "../bron/rib_physics.h"

namespace vletspel {

struct Druppel {
	zeil::Vector3 plek, snel;
	double oud = 1.0, duur = 1.0, maat = 0.0;      // oud: 0..1, daarna is hij weg
	bool wind = false;                             // de wind neemt hem mee
};

class Spetters {
public:
	static constexpr int BOEG = 160, ROMP = 900, LEK = 480, STREPEN = 200;
	using Water = std::function<double(double, double)>;      // hoogte van het water, m

	Spetters();
	/// De vlet slaat door een golf. plek en voor: waar de boot is en heen wijst; op: m/s omhoog.
	void boeg(const zeil::Vector3& plek, const zeil::Vector2& voor, double vaart, double op, const Water& water, double dt);
	/// Een motorboot: druppels waar de romp met kracht het water in slaat.
	void romp(const zeil::RibPhysics& b, const zeil::EnvState& env, const Water& water, double dt);
	/// Een lek in een sluisdeur. nr: welk lek; plek: de naad bij het lage water; weg: die kant spuit het op; val: m verschil; per_s: druppels.
	void lek(int nr, const zeil::Vector3& plek, const zeil::Vector2& weg, double val, double per_s, const Water& water, double dt);
	/// Water dat achter een schuif opborrelt. plek: de schuif, op het water; weg: die kant stroomt het op; hard: 0..1.
	void borrel(int nr, const zeil::Vector3& plek, const zeil::Vector2& weg, double hard, const Water& water, double dt);
	/// Iemand gooit een puts water leeg. plek: de rand van de puts; snel: m/s; aantal: druppels, ook een deel van een.
	void gooi(const zeil::Vector3& plek, const zeil::Vector3& snel, double aantal);
	/// Alle druppels en strepen verder. wind: m/s; oog: de camera.
	void verder(const zeil::Vector2& wind, const zeil::Vector3& oog, const Water& water, double dt);

	const std::vector<Druppel>& druppels() const { return lijst; }      // eerst BOEG, dan ROMP, dan LEK
	struct Streep { double x, y, z, lang; };
	const std::vector<Streep>& strepen() const { return streep; }

private:
	std::vector<Druppel> lijst;
	std::vector<Streep> streep;
	int boeg_nr = 0, romp_nr = 0, lek_nr = 0;
	double vorig_op = 0.0, rest = 0.0, gooi_rest = 0.0, lek_rest[3] = {}, borrel_rest[2] = {};
	uint32_t zaad = 5;
	double los(double van, double tot);
};

}  // namespace vletspel
