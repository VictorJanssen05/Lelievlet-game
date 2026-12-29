// Het vaargebied (Kralingse Plas of Harderhaven) voor de zeilberekening: oever, bodem, luwte en golven per plek. Naar scripts/core/lake_data.gd,
// op de plas met de vaarroute naar de Coolhaven eraan vast (route/vaarroute.h).
#pragma once
#include "../bron/env_state.h"
#include "../bron/lake_data.h"
#include "../route/vaarroute.h"

namespace zeil {

class Plas : public LakeData {
public:
	static constexpr double MAAT = 2400.0;
	static constexpr int64_t AMP_N = 128;
	static constexpr double AMP_CEL = MAAT / static_cast<double>(AMP_N);
	static constexpr double AMP_MIN = -1200.0 + AMP_CEL * 0.5;

	/// Leest de tekst van data/plas.json of data/harderhaven/kaart.json.
	bool lees(const std::string& json);
	/// Hangt de vaarroute achter de sluis eraan, en graaft de vaargeul ernaartoe uit.
	bool lees_route(const Variant& kop, const std::string& bin);
	/// Laat de wind en de golven van env uit deze plas komen. Opnieuw aanroepen als de wind verandert.
	void koppel(EnvState& env);

	double land_sdf(double x, double z) const override;
	Vector2 land_grad(double x, double z) const override;
	bool heeft_diepte() const override { return diepte_n > 0; }
	double bodem_op(double x, double z, double s) const override;
	void vaarwater(double x, double z, const Vector2& dwars, double half, double t, double& diep, double& breed) const override;
	bool op_route(double x) const override { return route && x <= route::BRUG_OOST; }
	double peil(double x, double z, double t) const override { return op_route(x) ? route->sluizen.peil(x, z, t) : 0.0; }
	bool onder_brug(const Vector2& p) const override { return op_route(p.x) && route->bruggen.boven(p); }
	Vector2 mast_kracht(const Vector2& p, const Vector2& v) const override { return op_route(p.x) ? route->bruggen.mast_kracht(p, v) : Vector2(); }
	/// N waarmee het water van een sluis die werkt een boot meetrekt.
	Vector2 stroom(const Vector2& p, double t) const override { return op_route(p.x) ? route->sluizen.stroom(p, t) : Vector2(); }
	/// De golven op het water van de plek zelf, m boven de plas.
	double water_y(const EnvState& env, double x, double z, double t) const { return const_cast<EnvState&>(env).water_height(x, z, t) + peil(x, z, t); }
	/// Sluisdeuren waar een boot hier tegenaan kan varen, erbij in uit.
	void deuren(double x, double z, double t, Variant& uit) const { if (op_route(x)) route->sluizen.deuren_dik(x, z, t, uit); }
	Vector2 golf_at(double x, double z) const;
	static double golfwind(double u10);      // m/s
	double amp_at(double x, double z, int64_t kanaal) const;
	double fetch_at(double x, double z) const;

	Vector2 vertrek;                // hier begint het spel; de parkoersen liggen eromheen
	PackedFloat32Array hs, tp;      // per vak van AMP_CEL meter
	std::unique_ptr<route::Vaarroute> route;      // niets in Harderhaven

private:
	int64_t n = 0;
	double cel = 1.0, begin = 0.0;
	PackedFloat32Array sdf, amp, fetch;
	int64_t diepte_n = 0, ver_n = 0;
	std::string diepte, ver;        // dm water per vak, en buiten de kaart de afstand tot de oever in stappen
	double ver_half = 0.0, ver_stap = 0.0;
	bool buiten(double x) const { return route && x < route::RAND_X; }      // daar geldt de kaart van de route
	void reken_luwte(double wind_van);
	Vector2 reken_golven(double u10, double wind_van);
	static double rooster(const PackedFloat32Array& r, int64_t breed, int64_t kanaal, double x, double z);
};

}  // namespace zeil
