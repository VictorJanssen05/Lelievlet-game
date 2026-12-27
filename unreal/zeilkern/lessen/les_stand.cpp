// Het oefenveld zoeken, en de stand van de boot aflezen (scripts/academy/wsa/oefenveld.gd en les_stand.gd).
#include "les_stand.h"

namespace lessen {

Oefenveld::Oefenveld(const Vector2& m, double wind, double r) : midden(m), wind_van(wind), straal(r) {
	op = Vector2(std::sin(wind), -std::cos(wind));
	rechts = Vector2(-op.y, op.x);
}

Oefenveld Oefenveld::zoek(const LakeData& plas, const Vector2& thuis, double wind, double r) {
	Vector2 beste = thuis;
	double ruimte = -GD_INF;
	for (int ring = 0; ring < 1500; ring += 30) {
		const int n = std::max(1, ring / 15);
		for (int k = 0; k < n; k++) {
			const double h = GD_TAU * k / n;
			const Vector2 p = thuis + Vector2(std::cos(h), std::sin(h)) * ring;
			const double vrij = -plas.land_sdf(p.x, p.y);
			if (vrij > ruimte) {
				ruimte = vrij;
				beste = p;
			}
			if (vrij >= r) return Oefenveld(p, wind, vrij);
		}
	}
	return Oefenveld(beste, wind, ruimte);
}

Vector2 Oefenveld::van_wereld(const Vector2& w) const {
	const Vector2 d = w - midden;
	return Vector2(d.dot(rechts), d.dot(op));
}

void LesStand::lees(BoatPhysics& phys, const EnvState& env, const Oefenveld& veld, const Variant& inp) {
	p = veld.van_wereld(Vector2(phys.pos.x, phys.pos.z));
	rel = rad_to_deg(wrapf(phys.get_compass_heading() - env.wind_from, -GD_PI, GD_PI));
	hoek = absf(rel);
	boeg = Vector2(std::sin(deg_to_rad(rel)), std::cos(deg_to_rad(rel)));
	u = phys.u;
	v = Vector2(phys.u, phys.v).length();
	helling = absf(rad_to_deg(phys.phi));
	schoot = getal(inp.get("sheet", 0.5));
	fok = getal(inp.get("jib_sheet", 0.5));
	bak = phys.fok_staat_bak(tekst(inp.get("jib_mode", "normal")));
	giek = rad_to_deg(phys.boom);
	groot_op = phys.main_hoist;
	fok_op = phys.jib_hoist;
	anker = ja(inp.get("anker", false));      // zet spel/vlet_aanleggen.cpp
	lijn_strak = ja(inp.get("lijn_strak", false));
}

double LesStand::peiling(const Vector2& naar) const {
	const Vector2 d = naar - p;
	return rad_to_deg(std::atan2(getal(d.x), getal(d.y)));
}

double LesStand::goede_schoot(double windhoek) {
	static const double pts[6][2] = {{40.0, 0.12}, {55.0, 0.16}, {90.0, 0.56}, {135.0, 0.85}, {160.0, 0.96}, {180.0, 0.98}};
	if (windhoek <= pts[0][0]) return pts[0][1];
	for (int i = 1; i < 6; i++) {
		if (windhoek <= pts[i][0]) return lerpf(pts[i - 1][1], pts[i][1], (windhoek - pts[i - 1][0]) / (pts[i][0] - pts[i - 1][0]));
	}
	return 0.98;
}

}  // namespace lessen
