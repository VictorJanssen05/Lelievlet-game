// Waar elk onderdeel, elke lijn en het zeildoek staat (scripts/render/boat_builder.gd, pose_boat_fsi).
#include "vlet_binnen.h"

namespace vletspel {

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

	// zwaard met de lopers en de hendel (BoatBuilder._zet_zwaard)
	const double op = vlet.zwaard_standen[0], hoek = deg_to_rad(lerpf(-2.3, 41.0, op) - 27.5);
	const Vector3 gat(-0.874, 0.047, 0.0), pen(-0.048, 0.066, 0.0);
	uit.deel[ZWAARD] = houding({draai_z(hoek), zwaard});
	const Vector3 stang = zwaard + draai_z(hoek) * gat;
	const double over_rand = GD_PI * 0.5 - std::atan2(0.230 - stang.y, stang.x + 0.073);
	const double onder = over_rand * (1.0 - smoothstep(0.0, 0.12, op));
	const Stand3 st_loper{draai_z(onder), stang};
	uit.deel[LOPER] = houding(st_loper);
	uit.deel[HENDEL] = houding(st_loper * Stand3{draai_z(2.40 * (1.0 - smoothstep(0.10, 0.25, op)) - onder), pen - (zwaard + gat)});

	const Vector3 lucht = vlet.vlm.eval_velocity_at(vaan, vlet.eval_wind_at_local(vaan));
	if (lucht.x * lucht.x + lucht.z * lucht.z > 0.0001) vaan_hoek = std::atan2(-lucht.z, lucht.x);
	uit.deel[VAAN] = houding({draai_y(vaan_hoek), vaan});

	// de bemanning zit aan loef (BoatBuilder.loef_kant)
	const Vector3 wind = vlet.eval_wind_at_local(Vector3(vlet.mast_x_local, 2.5, 0.0));
	const double sterk = std::sqrt(wind.x * wind.x + wind.z * wind.z), giek_nu = g.boom_angle * zwaai;
	if (sterk > 0.5 && absf(wind.z) / sterk > 0.2) loef = -signf(wind.z);
	else if (absf(giek_nu) > 0.15) loef = -signf(giek_nu);
	const int kant = loef < 0.0 ? 0 : 1;
	uit.deel[MENSEN_BB].zichtbaar = kant == 0;
	uit.deel[MENSEN_SB].zichtbaar = kant == 1;

	const Stand3* stel[3] = {&romp, &st_giek, &st_gaffel};
	uit.lijnen.clear();
	for (const Lijn& l : lijnen) maak_lijn(uit.lijnen, *stel[l.van] * l.a, *stel[l.naar] * l.b, l.r);
	const SailCloth& f = vlet.jib_cloth;
	const bool fok_op = vlet.jib_hoist > 0.5;
	maak_lijn(uit.lijnen, f.pos[f.nu], f.jib_lead_pt, 0.005);
	uit.lijnen.back().zichtbaar &= fok_op;
	maak_lijn(uit.lijnen, lijnen.empty() ? Vector3() : lijnen[0].a, hand[kant][0], 0.005);      // schoten in de hand
	uit.lijnen.back().zichtbaar &= heeft_hand[kant][0] && vlet.main_hoist > 0.5;
	maak_lijn(uit.lijnen, f.jib_lead_pt, hand[kant][1], 0.005);
	uit.lijnen.back().zichtbaar &= heeft_hand[kant][1] && fok_op;

	// de landvasten, altijd twee lijnen: Unreal maakt ze een keer aan
	const Basis terug = vlet.get_boat_basis().inverse();
	for (size_t i = 0; i < 2; i++) {
		if (i < landvasten.size()) maak_lijn(uit.lijnen, landvasten[i].oog, terug * (landvasten[i].wal - vlet.pos), 0.008);
		else maak_lijn(uit.lijnen, Vector3(), Vector3(), 0.008);
	}

	maak_zeil(uit.zeil[0], vlet.main_cloth, vlet.main_hoist, &st_giek, &st_gaffel, elev);
	maak_zeil(uit.zeil[1], vlet.jib_cloth, vlet.jib_hoist, nullptr, nullptr, 0.0);
}

/// Het doek van de berekening op een fijner net, met de randen precies langs giek en gaffel (BoatBuilder._update_fsi_sail_mesh).
void VletSpel::Binnen::maak_zeil(Zeil& uit, SailCloth& doek, double hijs, const Stand3* giek_st, const Stand3* gaffel_st, double elev) {
	const int64_t cu = doek.nu, cv = doek.nv, rij = cu + 1;
	const PackedVector3Array& p = doek.pos;
	const double h0 = giek_st ? doek.luff_off / std::cos(elev) - doek.head_dy * std::tan(elev) : 0.0;
	const double onderlijk = giek_st ? p[0].distance_to(p[cu]) : 0.0;
	std::vector<Vector3> v(static_cast<size_t>((nu + 1) * (nv + 1)));
	for (int j = 0; j <= nv; j++) {
		const double vf = static_cast<double>(j) / nv, fv = vf * static_cast<double>(cv);
		const int64_t j0 = mini(static_cast<int64_t>(fv), cv - 1);
		const double tv = fv - static_cast<double>(j0);
		for (int i = 0; i <= nu; i++) {
			const double uf = static_cast<double>(i) / nu, fu = uf * static_cast<double>(cu);
			const int64_t i0 = mini(static_cast<int64_t>(fu), cu - 1);
			const double tu = fu - static_cast<double>(i0);
			Vector3 q = p[j0 * rij + i0].lerp(p[j0 * rij + i0 + 1], tu).lerp(p[(j0 + 1) * rij + i0].lerp(p[(j0 + 1) * rij + i0 + 1], tu), tv);
			const Vector3 onder = p[i0].lerp(p[i0 + 1], tu);
			if (hijs < 0.999) q = onder.lerp(q, maxf(hijs, 0.03));      // gestreken: het doek zakt op het onderlijk
			if (giek_st) {
				Vector3 voet = *giek_st * Vector3(-doek.luff_off - uf * onderlijk, doek.foot_dy, 0.0);
				if (doek.losse_broek) voet += (onder - p[0].lerp(p[cu], uf)) * clampf(hijs, 0.0, 1.0);
				const Vector3 kop = *gaffel_st * Vector3(-doek.head_dy + doek.kop_uitwijking(uf), h0 + uf * doek.gaff_len, 0.0);
				const Vector3 boven = p[cv * rij + i0].lerp(p[cv * rij + i0 + 1], tu);
				const double lift = hijs < 0.999 ? maxf(hijs, 0.03) : 1.0;
				q += voet.lerp(kop, vf) - onder.lerp(boven, vf * lift);
			}
			v[static_cast<size_t>(j * (nu + 1) + i)] = q;
		}
	}
	zeil_af(uit, v);
}

/// Punten en normalen van een zeil naar buiten toe.
void VletSpel::Binnen::zeil_af(Zeil& uit, const std::vector<Vector3>& v) const {
	std::vector<Vector3> n(v.size());
	const std::vector<int32_t>& d = vorm[0].driehoeken_bb;      // hetzelfde net voor beide zeilen
	for (size_t t = 0; t + 2 < d.size(); t += 3) {
		const size_t a = static_cast<size_t>(d[t]), b = static_cast<size_t>(d[t + 1]), c = static_cast<size_t>(d[t + 2]);
		const Vector3 k = (v[c] - v[a]).cross(v[b] - v[a]);
		n[a] += k;
		n[b] += k;
		n[c] += k;
	}
	uit.punten.resize(v.size());
	uit.normalen.resize(v.size());
	for (size_t i = 0; i < v.size(); i++) {
		uit.punten[i] = punt(v[i]);
		uit.normalen[i] = punt(n[i].length_squared() > 1e-10 ? n[i].normalized() : Vector3(0.0, 0.0, 1.0));
	}
}

void VletSpel::Binnen::meng_beeld(double t, double dt) {
	beeld.boot = meng(vorig.boot, nieuw.boot, t);
	for (int i = 0; i < DELEN; i++) beeld.deel[i] = meng(vorig.deel[i], nieuw.deel[i], t);
	beeld.lijnen.resize(nieuw.lijnen.size());
	for (size_t i = 0; i < nieuw.lijnen.size(); i++) beeld.lijnen[i] = meng(vorig.lijnen[i], nieuw.lijnen[i], t);
	for (int z = 0; z < 2; z++) {
		const Zeil &a = vorig.zeil[z], &c = nieuw.zeil[z];
		beeld.zeil[z].punten.resize(c.punten.size());
		beeld.zeil[z].normalen.resize(c.punten.size());
		for (size_t i = 0; i < c.punten.size(); i++) {
			beeld.zeil[z].punten[i] = meng(a.punten[i], c.punten[i], t);
			beeld.zeil[z].normalen[i] = meng(a.normalen[i], c.normalen[i], t);
		}
	}
	beeld.tijd = lerpf(vorig.tijd, nieuw.tijd, t);
	beeld.roer = lerpf(vorig.roer, nieuw.roer, t);
	// de stuurman volgt de helmstok van dit beeld, en de grootschoot loopt naar zijn vrije hand
	man_nieuw = man.volg(dt, beeld.roer, beeld.deel[MENSEN_BB].zichtbaar ? 0 : 1);
	const size_t schoot_nr = lijnen.size() + 1;
	const float* h = man.vrije_hand();
	std::vector<Houding> een;
	maak_lijn(een, lijnen.empty() ? Vector3() : lijnen[0].a, Vector3(h[0], h[1], h[2]), 0.005);
	een[0].zichtbaar &= beeld.lijnen[schoot_nr].zichtbaar;
	beeld.lijnen[schoot_nr] = een[0];
	maak_anderen(t);
}

}  // namespace vletspel
