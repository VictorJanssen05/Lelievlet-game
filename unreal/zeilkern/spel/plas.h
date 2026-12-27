// Het vaargebied (Kralingse Plas of Harderhaven) voor de zeilberekening: oever, bodem, luwte en golven per plek. Naar scripts/core/lake_data.gd,
// zonder de vaarroute naar de Coolhaven (die komt in een latere stap van OVERSTAP.md).
#pragma once
#include "../bron/env_state.h"
#include "../bron/lake_data.h"

namespace zeil {

class Plas : public LakeData {
public:
	static constexpr double MAAT = 2400.0;
	static constexpr int64_t AMP_N = 128;
	static constexpr double AMP_CEL = MAAT / static_cast<double>(AMP_N);
	static constexpr double AMP_MIN = -1200.0 + AMP_CEL * 0.5;

	/// Leest de tekst van data/plas.json of data/harderhaven/kaart.json.
	bool lees(const std::string& json);
	/// Laat de wind en de golven van env uit deze plas komen. Opnieuw aanroepen als de wind verandert.
	void koppel(EnvState& env);

	double land_sdf(double x, double z) const override;
	Vector2 land_grad(double x, double z) const override;
	bool heeft_diepte() const override { return diepte_n > 0; }
	double bodem_op(double x, double z, double s) const override;
	Vector2 golf_at(double x, double z) const { return Vector2(rooster(hs, 1, 0, x, z), rooster(tp, 1, 0, x, z)); }
	double amp_at(double x, double z, int64_t kanaal) const { return rooster(amp, 2, kanaal, x, z); }
	double fetch_at(double x, double z) const { return rooster(fetch, 1, 0, x, z); }

	Vector2 vertrek;                // hier begint het spel; de parkoersen liggen eromheen
	PackedFloat32Array hs, tp;      // per vak van AMP_CEL meter

private:
	int64_t n = 0;
	double cel = 1.0, begin = 0.0;
	PackedFloat32Array sdf, amp, fetch;
	int64_t diepte_n = 0, ver_n = 0;
	std::string diepte, ver;        // dm water per vak, en buiten de kaart de afstand tot de oever in stappen
	double ver_half = 0.0, ver_stap = 0.0;
	void reken_luwte(double wind_van);
	Vector2 reken_golven(double u10, double wind_van);
	static double rooster(const PackedFloat32Array& r, int64_t breed, int64_t kanaal, double x, double z);
};

}  // namespace zeil
