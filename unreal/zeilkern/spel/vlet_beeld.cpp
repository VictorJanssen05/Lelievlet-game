// Waar elk onderdeel, elke lijn en het zeildoek staat (scripts/render/boat_builder.gd, pose_boat_fsi).
#include "eigen.h"
#include "helling.h"

namespace vletspel {

static constexpr int BOCHT = 6;           // stukjes van een landvast
static constexpr double ZAK = 0.5;        // m die hij hooguit doorhangt

void VletSpel::Binnen::maak_lijn(std::vector<Houding>& uit, const Vector3& a, const Vector3& b, double r) {
	const Vector3 d = b - a;
	const double lang = d.length();
	Houding h;
	h.zichtbaar = lang > 1e-4;
	if (h.zichtbaar) {
		const Vector3 y = d / lang;
		const Vector3 x = y.cross(absf(y.z) < 0.9 ? Vector3(0.0, 0.0, -1.0) : Vector3(1.0, 0.0, 0.0)).normalized();
		h = houding({Basis(x * r, y * lang, x.cross(y) * r), (a + b) * 0.5});
	}
	uit.push_back(h);
}

void VletSpel::Binnen::maak(Beeld& uit) {
	const SailCloth& g = vlet.main_cloth;
	const double zwaai = clampf(vlet.main_hoist, 0.0, 1.0);      // gestreken ligt de giek midscheeps
	const Stand3 romp;
	const Stand3 st_giek{draai_y(g.boom_angle * zwaai), giek};
	const double klauw = gaffel_y - g.rif_m;
	const Vector3 klauw_plek(0.0, lerpf(0.12, klauw, vlet.main_hoist), 0.0);
	const double elev = lerpf(0.04, gaffel_hoek + lerpf(-0.18, 0.14, vlet.piekeval), vlet.main_hoist);
	const Stand3 st_gaffel = st_giek * Stand3{draai_y(g.gaff_twist_rad * zwaai), klauw_plek} * Stand3{draai_z(GD_PI * 0.5 - elev), Vector3()};

	uit.tijd = env.sim_time;
	uit.roer = vlet.rudder;
	uit.boot = houding({vlet.get_boat_basis(), vlet.pos});
	uit.deel[ROMP] = houding(romp);
	uit.deel[GIEK] = houding(st_giek);
	uit.deel[GAFFEL] = houding(st_gaffel);
	Basis kort;
	kort.m[1][1] = static_cast<float>(maxf(0.03, klauw_plek.y / klauw));
	uit.deel[RIJGLIJN] = houding(st_giek * Stand3{kort, Vector3()});
	uit.deel[ROER] = houding({Basis(roer_as, vlet.rudder * vlet.rudder_max_angle_rad), roer});

	maak_zwaard(uit);
	const Vector3 lucht = vlet.vlm.eval_velocity_at(vaan, vlet.eval_wind_at_local(vaan));
	if (lucht.x * lucht.x + lucht.z * lucht.z > 0.0001) vaan_hoek = std::atan2(-lucht.z, lucht.x);

	// de bemanning zit aan loef (BoatBuilder.loef_kant)
	const Vector3 wind = vlet.eval_wind_at_local(Vector3(vlet.mast_x_local, 2.5, 0.0));
	const double sterk = std::sqrt(wind.x * wind.x + wind.z * wind.z), giek_nu = g.boom_angle * zwaai;
	if (sterk > 0.5 && absf(wind.z) / sterk > 0.2) loef = -signf(wind.z);
	else if (absf(giek_nu) > 0.15) loef = -signf(giek_nu);
	const int kant = uit.kant = loef < 0.0 ? 0 : 1;
	uit.aan_boord = bezig() ? 3 : scouts;

	uit.deel[STOOT_BUITEN].zichtbaar = !schouw && stoot == 1;
	uit.deel[STOOT_BINNEN].zichtbaar = !schouw && stoot == 2;

	const Stand3* stel[3] = {&romp, &st_giek, &st_gaffel};
	uit.lijnen.clear();
	for (const Lijn& l : lijnen) maak_lijn(uit.lijnen, *stel[l.van] * l.a, *stel[l.naar] * l.b, l.r);
	const SailCloth& f = vlet.jib_cloth;
	const bool fok_op = vlet.jib_hoist > 0.5;
	maak_zeil(uit.zeil[1], vlet.jib_cloth, vlet.jib_hoist, nullptr, nullptr, 0.0);
	maak_leuvers(uit.leuvers, uit.zeil[1].punten);
	maak_lijn(uit.lijnen, vec(uit.zeil[1].punten[static_cast<size_t>(nu)]), f.jib_lead_pt, 0.005);
	uit.lijnen.back().zichtbaar &= fok_op;
	maak_lijn(uit.lijnen, lijnen.empty() ? Vector3() : lijnen[0].a, hand[kant][0], 0.005);      // schoten in de hand
	uit.lijnen.back().zichtbaar &= heeft_hand[kant][0] && vlet.main_hoist > 0.5;
	maak_lijn(uit.lijnen, f.jib_lead_pt, hand[kant][1], 0.005);
	uit.lijnen.back().zichtbaar &= heeft_hand[kant][1] && fok_op;

	// de landvasten, altijd evenveel stukjes. Een lijn die langer is dan nodig hangt door
	const Basis terug = vlet.get_boat_basis().inverse();
	for (size_t i = 0; i < 2; i++) {
		const bool er = i < landvasten.size(), om_bolder = er && landvasten[i].vlak > 0.0;      // in de sluis over de rand van de kade naar een bolder
		const Vector3 wal = er ? terug * (landvasten[i].wal - vlet.pos) : Vector3();
		const Vector3 oog = er ? landvasten[i].oog : Vector3(), omlaag = terug * Vector3(0.0, -1.0, 0.0);
		const double d = oog.distance_to(wal), zak = er ? minf(ZAK, std::sqrt(0.375 * d * maxf(landvasten[i].lang - d, 0.0))) : 0.0;
		Vector3 vorige = oog;
		for (int k = 1; k <= BOCHT; k++) {
			const double deel = static_cast<double>(k) / BOCHT;
			const Vector3 p = oog.lerp(wal, deel) + omlaag * (4.0 * zak * deel * (1.0 - deel));
			maak_lijn(uit.lijnen, vorige, p, 0.008);
			vorige = p;
		}
		maak_lijn(uit.lijnen, om_bolder ? wal : Vector3(), om_bolder ? terug * (landvasten[i].bolder - vlet.pos) : Vector3(), 0.008);
	}

	maak_zeil(uit.zeil[0], vlet.main_cloth, vlet.main_hoist, &st_giek, &st_gaffel, elev);
	maak_banden(uit);
	maak_mast(uit);
	maak_sleeplijn(uit.lijnen);      // als laatste, net als bij de anderen

	helling->kleed(uit);
}

void VletSpel::Binnen::meng_beeld(double t, double dt) {
	beeld.boot = meng(vorig.boot, nieuw.boot, t);
	for (int i = 0; i < DELEN; i++) beeld.deel[i] = meng(vorig.deel[i], nieuw.deel[i], t);
	beeld.lijnen.resize(nieuw.lijnen.size());
	for (size_t i = 0; i < nieuw.lijnen.size(); i++) beeld.lijnen[i] = meng(vorig.lijnen[i], nieuw.lijnen[i], t);
	beeld.leuvers.resize(nieuw.leuvers.size());
	for (size_t i = 0; i < nieuw.leuvers.size(); i++) beeld.leuvers[i] = meng(vorig.leuvers[i], nieuw.leuvers[i], t);
	for (int z = 0; z < 2; z++) {
		const Zeil &a = vorig.zeil[z], &c = nieuw.zeil[z];
		beeld.zeil[z].zichtbaar = c.zichtbaar;
		beeld.zeil[z].punten.resize(c.punten.size());
		beeld.zeil[z].normalen.resize(c.punten.size());
		for (size_t i = 0; i < c.punten.size(); i++) {
			beeld.zeil[z].punten[i] = meng(a.punten[i], c.punten[i], t);
			beeld.zeil[z].normalen[i] = meng(a.normalen[i], c.normalen[i], t);
		}
	}
	beeld.tijd = lerpf(vorig.tijd, nieuw.tijd, t);
	beeld.roer = lerpf(vorig.roer, nieuw.roer, t);
	// de stuurman volgt de helmstok van dit beeld, en iedereen bukt voor de giek van dit beeld
	beeld.kant = nieuw.kant;
	Gevoel g = mensen.voel(dt, beeld.boot.x.x, beeld.boot.x.y, beeld.boot.x.z, beeld.boot.z.y);
	const Houding& gk = beeld.deel[GIEK];
	g.om = {0.0, {gk.plek.x, gk.plek.y, std::atan2(-gk.x.z, gk.x.x), vlet.main_hoist > 0.5 ? vlet.main_cloth.boom_len : 0.0}, {vlet.sheet, vlet.jib_sheet}, {roer.x, roer.y, roer.z}, {roer_as.x, roer_as.y, roer_as.z}, beeld.roer * vlet.rudder_max_angle_rad, true};
	mensen.volg(dt, houdingen, lijf, schouw, beeld.roer, beeld.kant, nieuw.aan_boord, g, boot_nr);
	mensen.kleed(eigen->p.zeiler);
	if (te_voet || aan_stuur >= 0) mensen.wie[0].zichtbaar = false;      // jij bent de stuurman
	for (int i = 0; i < 2; i++) {      // allebei de schoten lopen naar de hand die ze vasthoudt
		Houding& lijn = beeld.lijnen[lijnen.size() + 1 + static_cast<size_t>(i)];
		const std::array<double, 3>& h = mensen.gang(i).schoot();
		std::vector<Houding> een;
		maak_lijn(een, i == 1 ? vlet.jib_cloth.jib_lead_pt : lijnen.empty() ? Vector3() : lijnen[0].a, Vector3(h[0], h[1], h[2]), 0.005);
		een[0].zichtbaar &= lijn.zichtbaar && mensen.gang(i).houdt_schoot() && i < nieuw.aan_boord;
		lijn = een[0];
	}
	maak_anderen(t, dt);
}

}  // namespace vletspel
