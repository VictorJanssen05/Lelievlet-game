// Het binnenwerk van VletSpel, gedeeld door de vlet_*.cpp hiernaast. Unreal ziet dit bestand niet.
#pragma once
#include <cmath>

#include "../boten/motorboot.h"
#include "../boten/zeilen.h"
#include "../bron/boat_physics.h"
#include "baan_scherm.h"
#include "les_scherm.h"
#include "plas.h"
#include "vlet_spel.h"

namespace vletspel {

using namespace zeil;

constexpr double STAP = 1.0 / 60.0;

inline Punt punt(const Vector3& v) { return {v.x, v.y, v.z}; }
inline Vector3 vec(const Variant& v) { return Vector3(getal(v[0]), getal(v[1]), getal(v[2])); }

struct Stand3 {      // Transform3D
	Basis basis;
	Vector3 plek;
	Vector3 operator*(const Vector3& p) const { return basis * p + plek; }
	Stand3 operator*(const Stand3& o) const { return {basis * o.basis, basis * o.plek + plek}; }
};
inline Houding houding(const Stand3& s) { return {punt(s.basis.kolom(0)), punt(s.basis.kolom(1)), punt(s.basis.kolom(2)), punt(s.plek), true}; }
inline Basis draai_y(double h) { return Basis(Vector3(0.0, 1.0, 0.0), h); }
inline Basis draai_z(double h) { return Basis(Vector3(0.0, 0.0, 1.0), h); }

inline Punt meng(const Punt& a, const Punt& b, double t) { return {lerpf(a.x, b.x, t), lerpf(a.y, b.y, t), lerpf(a.z, b.z, t)}; }
inline Houding meng(const Houding& a, const Houding& b, double t) {
	return {meng(a.x, b.x, t), meng(a.y, b.y, t), meng(a.z, b.z, t), meng(a.plek, b.plek, t), b.zichtbaar};
}

/// Hoe snel de grootschoot loopt (scripts/.../SchootLoop): fijn als hij bijna strak is, vlot vlak na een gijp.
struct SchootLoop {
	double kant = 0.0, over = 0.0;
	double factor(double giek, double twa, double dt) {
		over = maxf(0.0, over - dt);
		const double nu = absf(giek) > deg_to_rad(2.5) ? signf(giek) : 0.0;
		if (nu != 0.0 && nu != kant) {
			if (kant != 0.0 && absf(rad_to_deg(wrapf(twa, -GD_PI, GD_PI))) > 90.0) over = 6.0;
			kant = nu;
		}
		return over > 0.0 ? 3.0 : 1.0;
	}
	static double trek(double s, double deel) {
		const double strak = SailCloth::STRAK;
		const bool fijn = s < strak || (deel < 0.0 && is_equal_approx(s, strak));
		if (!fijn && s + deel < strak) deel += (strak - s - deel) * 0.5;
		else if (fijn) deel *= 0.5;
		return clampf(s + deel, 0.0, 1.0);
	}
};

/// Alles wat je ziet na één rekenstap.
struct Beeld {
	Houding boot, deel[DELEN];
	std::vector<Houding> lijnen;
	Zeil zeil[2];
	double tijd = 0.0, roer = 0.0;      // roer: -1..1
};

struct Lijn {
	int van, naar;      // 0 romp, 1 giek, 2 gaffel
	Vector3 a, b;
	double r;
};

/// Een lijn van de boot naar de steiger of een paal.
struct Landvast {
	Vector3 oog, wal;      // in de boot, en op de kaart
	double lang = 0.0;
};

struct VletSpel::Binnen {
	ModelData model;
	Plas plas;
	EnvState env;
	BoatPhysics vlet;
	Variant invoer, start;
	SchootLoop schoot;
	Meters meters;
	ZeilVorm vorm[2];
	Golfplaatjes water;
	Hekgolf hek;
	Stuurman man;
	bool man_nieuw = false;
	PackedFloat32Array rimpel;
	std::vector<Lijn> lijnen;
	Vector3 giek, roer, roer_as, zwaard, vaan, hand[2][2];
	bool heeft_hand[2][2] = {};
	double gaffel_y = 0.0, gaffel_hoek = 0.0, rest = 0.0, windkracht = 4.0, koers_som = 0.0, vaan_hoek = 0.0, loef = 1.0;
	int nu = 14, nv = 12, stappen = 0, vlaag_rij = 0;
	struct Vorm { Vector2 a, b; double r; bool boot; };
	std::vector<Vorm> vormen;      // steigers, palen, kades en afgemeerde boten van de hele plas
	Vector2 vormen_bij = Vector2(1e9, 1e9);
	std::vector<Landvast> landvasten;
	int vast = 0;      // 0 los, 1 aan een steiger, 2 met de neus aan een paal
	Beeld vorig, nieuw, beeld;
	Loopkaart kaart;
	Loper loper;
	Lijf lijf;
	bool te_voet = false;
	std::vector<AndereBoot> anderen;
	boten::Motorboot rib;          // vlet_rib.cpp
	boten::MotorInvoer rib_in;
	RibBeeld rib_beeld;
	Hekgolf rib_hek;
	bool in_rib = false;
	Vector3 rib_motor, rib_schroef;
	Vector2 rib_plek, rib_vormen_bij = Vector2(1e9, 1e9);
	Variant rib_vormen = Variant::lijst({});
	double rib_koers = 0.0, rib_schaal = 1.0;
	Vector3 fok_hals, fok_top;     // maten van de fok, voor de andere boten
	double fok_voet = 0.0, fok_op = 0.0;
	LesSpel les{vlet, env, plas, invoer};
	LesScherm scherm{les};
	BaanSpel baan{vlet, env, plas, invoer};
	BaanScherm baan_scherm{baan};

	bool bezig() const { return les.bezig() || baan.bezig(); }
	void koppel_les();
	void op_nieuwe_plek();
	void lees_vlet(const Variant& d);
	void begin();
	void zet_wind() { zet_wind(GolfVeld::beaufort(windkracht)); }
	void zet_wind(double ms);
	void reken_vlagen(int rijen);
	void zoek_vormen();
	Variant vormen_rond(const Vector2& p, double ruim) const;
	int zoek_wal(std::vector<Landvast>& uit);
	int kan_vast();
	void wissel_vast();
	void trek_lijnen();
	double tot_boot();
	bool uitstap(double& x, double& z) const;
	bool kan_in();
	void in_uit();
	void loop(double dt, const Invoer& in);
	void laat_vlet_los();
	bool lees_rib(const Variant& d);
	void leg_rib();
	double tot_rib() const;
	bool kan_rib() const;
	void in_rib_stappen();
	bool uit_rib(double& x, double& z) const;
	void uit_rib_stappen();
	void vaar_rib(const Invoer& in);
	void stap_rib();
	void roep_rib();
	Loper::Romp rib_romp() const;
	void meng_rib(double t);
	void meters_rib();
	void bestuur(double dt, const Invoer& in);
	void maak(Beeld& uit);
	void maak_zeil(Zeil& uit, SailCloth& doek, double hijs, const Stand3* giek_st, const Stand3* gaffel_st, double elev);
	void zeil_af(Zeil& uit, const std::vector<Vector3>& v) const;
	void meet_fok();
	void maak_ander(AndereBoot& uit, const BootStand& s);
	void maak_anderen(double t);
	static void maak_lijn(std::vector<Houding>& uit, const Vector3& a, const Vector3& b, double r);
	void lees_meters();
	void meng_beeld(double t, double dt);
};

}  // namespace vletspel
