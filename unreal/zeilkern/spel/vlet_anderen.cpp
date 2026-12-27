// Waar romp, giek, gaffel, roer en zeilen van de computerboten staan. Hun zeilen zijn een vaste bolling, geen berekend doek.
#include "vlet_binnen.h"

namespace vletspel {

static constexpr double BOL_GROOT = 0.11, BOL_FOK = 0.13;      // diepte van het zeil, deel van de breedte

/// Naar lij gebold: niets aan de randen, het meest op een derde van voren.
static double bol(double u, double v) { return 4.0 * u * (1.0 - u) * (1.25 - 0.5 * u) * std::sin(GD_PI * clampf(0.12 + 0.80 * v, 0.0, 1.0)); }

/// Onthoudt de maten van de fok uit het doek van de eigen boot. Eén keer, als de zeilen gehesen staan.
void VletSpel::Binnen::meet_fok() {
	const SailCloth& f = vlet.jib_cloth;
	const Vector3 hals = f.pos[0], schoothoek = f.pos[f.nu], top = f.pos[f.nv * (f.nu + 1)];
	fok_hals = hals;
	fok_top = top;
	fok_voet = std::hypot(schoothoek.x - hals.x, schoothoek.z - hals.z);
	fok_op = schoothoek.y - hals.y;
}

void VletSpel::Binnen::maak_ander(AndereBoot& uit, const BootStand& s) {
	SailCloth& g = vlet.main_cloth;
	const Basis stand = draai_y(s.yaw) * draai_z(s.duik) * Basis(Vector3(1.0, 0.0, 0.0), s.helling);
	uit.boot = houding({stand, Vector3(s.plek.x, s.hoogte, s.plek.y)});
	const double kant = s.giek < 0.0 ? -1.0 : 1.0, twist = kant * deg_to_rad(6.0 + 14.0 * absf(s.giek) / boten::GIEK_MAX);
	const double elev = gaffel_hoek + lerpf(-0.18, 0.14, 0.45);
	const Stand3 st_giek{draai_y(s.giek), giek}, st_gaffel = st_giek * Stand3{draai_y(twist), Vector3(0.0, gaffel_y, 0.0)} * Stand3{draai_z(GD_PI * 0.5 - elev), Vector3()};
	uit.giek = houding(st_giek);
	uit.gaffel = houding(st_gaffel);
	uit.roer = houding({Basis(roer_as, s.roer * vlet.rudder_max_angle_rad), roer});
	uit.aan_stuurboord = s.wind > 0.0;      // de bemanning zit aan loef

	std::vector<Vector3> groot, fok;
	const double h0 = g.luff_off / std::cos(elev) - g.head_dy * std::tan(elev), voet = g.pos[0].distance_to(g.pos[g.nu]);
	const Vector3 lij = st_giek.basis * Vector3(0.0, 0.0, kant);
	const double fk = s.fok < 0.0 ? -1.0 : 1.0;
	for (int j = 0; j <= nv; j++) {
		const double v = static_cast<double>(j) / nv;
		for (int i = 0; i <= nu; i++) {
			const double u = static_cast<double>(i) / nu;
			const Vector3 onder = st_giek * Vector3(-g.luff_off - u * voet, g.foot_dy, 0.0), boven = st_gaffel * Vector3(-g.head_dy + g.kop_uitwijking(u), h0 + u * g.gaff_len, 0.0);
			groot.push_back(onder.lerp(boven, v) + lij * (BOL_GROOT * voet * bol(u, v)));
			const double h = s.fok + fk * deg_to_rad(10.0) * v, breed = fok_voet * (1.0 - v);
			const Vector3 langs(-std::cos(h), 0.0, std::sin(h)), dwars(std::sin(h) * fk, 0.0, std::cos(h) * fk);
			fok.push_back(fok_hals.lerp(fok_top, v) + langs * (u * breed) + Vector3(0.0, fok_op * u * (1.0 - v), 0.0) + dwars * (BOL_FOK * breed * bol(u, 0.5)));
		}
	}
	zeil_af(uit.zeil[0], groot);
	zeil_af(uit.zeil[1], fok);
}

void VletSpel::Binnen::maak_anderen(double t) {
	const RaceSpel* r = baan.wedstrijd();
	anderen.resize(r ? r->nieuw.size() : 0);
	for (size_t i = 0; i < anderen.size(); i++) {
		anderen[i].vloot = r->race.boten[i].boot;
		anderen[i].naam = r->race.boten[i].naam;
		maak_ander(anderen[i], meng(r->vorig[i], r->nieuw[i], t));
	}
}

const std::vector<AndereBoot>& VletSpel::anderen() const { return b->anderen; }

}  // namespace vletspel
