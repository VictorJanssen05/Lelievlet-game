// Zeeschouw Aphrodite: 8,20 m, 6 ton, een diesel van 24 pk met een vaste schroef voor het roer, en een helmstok.
// Alle maten van de romp, het roer, de schroef en wat er wind vangt komen uit haar 3D-model (gereedschap/aphrodite/varen.py, "aphrodite" in motorboten.json).
// Dezelfde natuurkunde als sleepboot Thor (bron/thor_physics.h, daar staat de uitleg per kracht); haar golven staan in zeeschouw_golf.cpp.
#pragma once
#include <array>
#include <vector>

#include "motorboot.h"
#include "zijvlak.h"
#include "zeiltuig.h"

namespace boten {

class Zeeschouw : public Motorboot {
public:
	// Aannames, want van de echte Aphrodite kennen we alleen het vermogen: een diesel zoals de Yanmar 3GM30 (24 pk bij 3400 toeren), keerkoppeling 2,61 : 1,
	// en bij die toeren en deze doorsnee past een schroef met een spoed van 0,7 x de doorsnee (16 x 11 duim). Hij draait rechtsom.
	static constexpr double RPM_STAT = 850.0, RPM_VOL = 3400.0, RPM_AF = 400.0, GEAR = 2.61, NEUTRAL = 0.12;
	static constexpr double KT0 = 0.29, KQ0 = 0.033, J_T = 0.77, J_Q = 0.87, WAKE = 0.22, ZOG = 0.18, PROP_D = 0.40, HAND = 1.0;
	static constexpr double ROER_VOL = 0.61;      // rad, 35 graden; verder komt de helmstok boven de banken en grijpt het roer toch niet meer

	explicit Zeeschouw(const Variant& maten);
	Vector3 plek() const override { return pos + Vector3(0.0, diep, 0.0); }
	Basis houding() const override;
	Vector3 snelheid() const override { return voor() * u + zij() * v; }
	void neem_vaart(const Vector3& w) override { u = w.dot(voor()), v = w.dot(zij()); }
	double koers() const override { return GD_PI * 0.5 - yaw; }
	double draait() const override { return r; }
	Massa massa() const override { return {kg * 1.06, kg + dwars_m, traag_z()}; }
	double gas() const override { return hendel; }
	double toeren() const override { return rpm; }
	double roer_vol() const override { return ROER_VOL; }
	int64_t botsingen() const override { return klappen; }

	/// Langsweerstand van de romp (N) bij u m/s.
	double weerstand(double u) const;
	/// Koppel van de motor bij vol gas, N m.
	static double koppel(double rpm);
	double metacenter() const { return gm; }
	double stuwkracht() const { return stuw; }
	Zeeschouw* zeeschouw() override { return this; }
	Zeiltuig tuig;
	bool zeilen_op = false;                                           // de bemanning hijst alles na elkaar, of haalt het neer; zonder iemand aan boord gaat het omlaag
	bool trimt = true;                                                // zij zet ook de schoten en het zwaard; nee in een proefvaart
	double hijst() const { return hijs; }                             // 0 = boegspriet omhoog en alles opgedoekt .. 1 = drie zeilen vol
	void neem_tuig(double stand, double giek);                        // zo stond het bij wie haar net nog voer (samen zeilen)
	double schijnbaar() const { return wind_hoek; }                    // rad, op 4 m hoogte: 0 = recht van voren, + = hij waait naar stuurboord

protected:
	void geef_stoot(const Lichaam& l) override;
	void zet_neer(double x, double z, double koers) override;
	void reken(const MotorInvoer& in, bool bemand, EnvState& env, LakeData* plas, const Variant& trek) override;
	void houd_vast(const Vector3& p, double koers) override;
	void til(double hoogte) override { pos.y += hoogte; }
	void op_golf(const Golfvlak& g, const Vector2& begin, bool op) override;
	void waarden(Stand& s) const override;
	double afzetten() const override { return 400.0; }      // iemand met de haak tegen de wal

private:
	struct Span { double x, opp, breed, diep, druk; };                 // m en m2 onder water; druk: hoogte van het drukpunt
	struct Vak { double x, vlak, naast, inhoud, druk; };               // stuk romp dat het water voelt: links en rechts op naast
	struct Zij { double x = 0.0, y = 0.0, n = 0.0; };                  // N naar voren, naar stuurboord, en N m naar stuurboord
	static constexpr int VAKKEN = 7;

	// uit het model
	Zijvlak zijvlak;                                                   // het water opzij tegen romp en scheg; de wind meet varen.py fijner, met het want erbij
	std::vector<Span> spanten;
	std::array<Vak, VAKKEN> vakken{};
	double kg = 0.0, lang = 0.0, lwl = 0.0, bwl = 0.0, nat = 0.0;      // kg, m over alles, m op het water, m2 natte romp
	double roer_a = 0.0, roer_x = 0.0, roer_y = 0.0, roer_in = 0.0, roer_cl = 0.0;      // m2, m, m, deel in de schroefstraal, lift per sin(hoek)
	double schroef_x = 0.0, schroef_y = 0.0;
	double wind_zij = 0.0, wind_voor = 0.0, wind_x = 0.0, wind_y = 0.0;
	double kg_y = 0.0, gm = 0.0, awp = 0.0, dwars_m = 0.0, dwars_i = 0.0, k_stamp = 0.0, k_rol = 0.0;
	Variant omtrek;

	// hoe ze vaart
	Vector3 pos;                                                       // zwaartepunt, op de waterlijn
	double yaw = 0.0, u = 0.0, v = 0.0, r = 0.0;                        // rad, m/s vooruit en naar stuurboord, rad/s naar stuurboord
	double diep = 0.0, stamp = 0.0, rol = 0.0, diep_v = 0.0, stamp_v = 0.0, rol_v = 0.0;
	double hendel = 0.0, roer = 0.0, rpm = 0.0, stuw = 0.0, schroef_q = 0.0, schroef_n = 0.0, in_water = 1.0;
	bool draait_motor = false, raakt = false;
	int64_t klappen = 0;
	Zij golven;
	double wind_hoek = 0.0, hijs = 0.0;
	Vector3 zeil_k, zeil_m;                                            // N in de wereld, N m in de assen van de boot
	std::array<double, VAKKEN * 2> nat_was{};
	double nat_t = -1.0;

	Vector3 voor() const { return Vector3(std::cos(yaw), 0.0, -std::sin(yaw)); }
	Vector3 zij() const { return Vector3(std::sin(yaw), 0.0, std::cos(yaw)); }
	double traag_z() const { return kg * std::pow(0.25 * lang, 2.0) + dwars_i; }
	void maak_vakken(double dx);
	void motor();
	double op_roer() const;
	Zij langs_de_romp() const;
	void zeil(const Vector2& wind);
	void bemanning(bool aan_boord);
	void deinen(EnvState& env, const Variant& trek, double y_romp, double y_achter, double y_wind);
};

}  // namespace boten
