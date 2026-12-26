// Gemaakt uit scripts/core/env_state.gd met unreal/gereedschap/gd2cpp.py. Niet met de hand wijzigen: pas de vertaler aan.
#pragma once
#include "gd.h"
#include "golf_veld.h"

namespace zeil {

class EnvState {
public:
	// Shared wind, gust, and 8-component Gerstner wave mathematics.
	// Identical to shaders/water.gdshader so boat physics and rendered water match 1-to-1.

	static constexpr double G = 9.81;
	static constexpr double RHO_W = 1000.0;
	static constexpr double RHO_A = 1.225;
	static constexpr double GUST_L = 120.0;
	// Wave shape: [dir_offset_rad, wavelength_m, relative_amplitude, phase_rad]
	static const Variant WAVE_SHAPE;
	double wind_from = deg_to_rad(225.0);  // meteorological: where wind comes FROM (SW)
	double wind_base_from = deg_to_rad(225.0);
	double wind_speed = 6.2;  // m/s (≈ 4 Bft)
	bool gust_enabled = true;  // false for exact uniform-wind polar wind-tunnel benchmarks
	double sim_time = 0.0;
	Variant waves = Variant::lijst({});  // Array of Dictionaries: dx, dz, k, a, w, ph, q (for water shader)
	PackedFloat32Array _w_dx;
	PackedFloat32Array _w_dz;
	PackedFloat32Array _w_k;
	PackedFloat32Array _w_a;
	PackedFloat32Array _w_w;
	PackedFloat32Array _w_ph;
	PackedFloat32Array _w_qa;
	int64_t _w_count = 0;
	std::function<double(double, double)> amp_scale_cb;  // (x, z) -> 0..1 wave amplitude scale near shore/fetch
	std::function<double(double, double)> shelter_cb;  // (x, z) -> 0..1 wind shadow behind trees
	std::function<double(double, double)> fetch_cb;  // (x, z) -> fetch distance in metres (0..480)
	// Windgolven van de plas (GolfVeld): golf_map_cb(U10, wind_from) rekent het Hs/Tp-veld uit en geeft het
	// Tp-bereik terug, golf_at_cb(x, z) geeft Hs en Tp op een punt. Zonder (tests) de oude 8 golven.
	std::function<Vector2(double, double)> golf_map_cb;
	std::function<Vector2(double, double)> golf_at_cb;
	bool spec_on = false;
	PackedFloat32Array spec_f;  // frequentie per band (Hz)
	PackedFloat32Array spec_df;  // bandbreedte (Hz)
	PackedFloat32Array _s_dx;
	PackedFloat32Array _s_dz;
	PackedFloat32Array _s_k;
	PackedFloat32Array _s_w;
	PackedFloat32Array _s_ph;
	PackedFloat32Array _s_kx;  // k dx
	PackedFloat32Array _s_kz;
	PackedFloat32Array _s_ux;  // uitwijking opzij per m hoogte: dx coth(k h), in ondiep water zijn de rondjes plat
	PackedFloat32Array _s_uz;
	PackedFloat32Array spec_tab;  // GolfVeld.tabel
	Vector2 spec_tp = Vector2(0.5, 1.5);  // eerste en laatste Tp in de tabel
	int64_t _rng_seed = 1337;
	EnvState();
	void reset_rng(int64_t seed_val = 1337);
	double rnd();
	static double smooth_step(double a, double b, double x);
	// Direction the air moves TOWARDS in world XZ (unit vector).
	Vector2 wind_vec();
	static double hash2(double x, double y);
	static double vnoise(double x, double y);
	static double fbm2(double x, double z);
	double gust_raw(double x, double z, double t);
	double gust_at(double x, double z, double t);
	double wind_dir_offset(double x, double z, double t);
	Vector2 wind_vec_at(double x, double z, double t);
	double fetch_at(double x, double z);
	void rebuild_waves();
	// Het golfveld van de plas (GolfVeld): vaste componenten voor de Tp's op de plas; de amplitudes volgen per
	// punt uit de lokale Hs en Tp.
	void _bouw_spectrum(const Vector2& tp_bereik);
	// De golven op (x, z): amplitude per frequentie, dan de scherpte van de toppen en de opzet (zo blijft het water gemiddeld op 0).
	// Leeg als het daar vlak is. Elke vraag krijgt zijn eigen lijst: op de server rekenen meer kernen tegelijk met dezelfde
	// EnvState, en een gedeelde lijst geeft een boot dan de golven van een ander.
	PackedFloat32Array _spec_amps(double x, double z);
	// Rustplek van het waterdeeltje dat nu op (x, z) ligt, tot op ongeveer 1 cm. De rest vangt _spec_hoogte op.
	Vector2 _spec_rust(const PackedFloat32Array& amp, double x, double z, double t);
	// Waterhoogte op (x, z). diep: zoveel m onder water, waar de druk van een golf met exp(-k d) is afgenomen.
	double _spec_hoogte(double x, double z, double t, double diep);
	Vector3 gerstner(double x, double z, double t);
	// Verplaatsing van het waterdeeltje dat in rust op (x, z) ligt, precies zoals de shader het tekent.
	Vector3 _spec_deeltje(double x, double z, double t);
	double water_height(double x, double z, double t);
	// Golfhoogte zoals een romp hem op diepte d (m) voelt: de druk van een golf neemt af met exp(-k d) (Smith).
	double golfdruk(double x, double z, double d, double t);
	// Exact 3D Gerstner/Airy water-particle orbital velocity (m/s) with exponential depth decay exp(k * y).
	// On wave crests (sin(ph) = +1), water particles move forward with the wave (authentic surf-riding!).
	Vector3 wave_orbital_vel(double x, double z, double y, double t);
	static void _neem_over(PackedFloat32Array& doel, Variant bron);
};

}  // namespace zeil
