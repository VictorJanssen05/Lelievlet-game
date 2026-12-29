// Waar elk onderdeel, elke lijn en het zeildoek staat (scripts/render/boat_builder.gd, pose_boat_fsi).
#include "doekrand.h"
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
	const Stand3 st_giek{draai_y(g.boom_angle * zwaai - roeier.giek_opzij(wrikker.giek_opzij())), giek};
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
	uit.deel[RIJGLIJN] = doekrand::rijglijn(schouw, giek, (g.boom_angle + g.gaff_twist_rad * 0.5) * zwaai - roeier.giek_opzij(wrikker.giek_opzij()), maxf(0.03, klauw_plek.y / klauw));      // gereefd: zie vlet_rif.cpp
	if (zoals_godot) uit.deel[RIJGLIJN] = houding(st_giek * Stand3{Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, maxf(0.03, klauw_plek.y / klauw), 0.0), Vector3(0.0, 0.0, 1.0)), Vector3()});
	uit.deel[ROER] = houding({Basis(roer_as, vlet.rudder * vlet.rudder_max_angle_rad), roer});

	maak_zwaard(uit);
	const Vector3 lucht = vlet.vlm.eval_velocity_at(vaan, vlet.eval_wind_at_local(vaan));
	if (lucht.x * lucht.x + lucht.z * lucht.z > 0.0001) vaan_hoek = std::atan2(-lucht.z, lucht.x);

	// de bemanning zit aan loef (BoatBuilder.loef_kant)
	const Vector3 wind = vlet.eval_wind_at_local(Vector3(vlet.mast_x_local, 2.5, 0.0));
	const double sterk = std::sqrt(wind.x * wind.x + wind.z * wind.z), giek_nu = g.boom_angle * zwaai;
	if (sterk > 0.5 && absf(wind.z) / sterk > 0.2) loef = -signf(wind.z);
	else if (absf(giek_nu) > 0.15) loef = -signf(giek_nu);
	if (ja(invoer["roeistand"]) || roeier.bezig()) loef = 1.0;      // de stuurman aan stuurboord, daar zit het wrikgat; de vierde aan bakboord
	if (drenkeling.fase == Drenkeling::ZWEMT || drenkeling.fase == Drenkeling::KLIMT) loef = drenkeling.bakboord ? -1.0 : 1.0;      // niemand gaat verzitten zolang er iemand binnenkomt
	const int kant = uit.kant = loef < 0.0 ? 0 : 1;
	uit.aan_boord = drenkeling.aan_boord() ? Bemanning::PLEKKEN : bezig() ? 3 : scouts;

	uit.deel[RIEM] = houding(Wrikker::rust(schouw));
	uit.deel[PUTS] = puts_rust(schouw);
	for (int i = 0; i < Stootwillen::AANTAL; i++) uit.deel[STOOTWIL + i].zichtbaar = !schouw && stoot != 0;

	const Stand3* stel[3] = {&romp, &st_giek, &st_gaffel};
	uit.lijnen.clear();
	for (const Lijn& l : lijnen) maak_lijn(uit.lijnen, *stel[l.van] * l.a, *stel[l.naar] * l.b, l.r);
	const SailCloth& f = vlet.jib_cloth;
	const bool fok_op = vlet.jib_hoist > 0.5;
	maak_zeil(uit.zeil[1], vlet.jib_cloth, vlet.jib_hoist, nullptr, nullptr, 0.0);
	maak_leuvers(uit.leuvers, uit.zeil[1].punten);
	uit.fokpak = fokpak_stand(f.pos[0], vlet.jib_hoist, plat, schouw);
	maak_lijn(uit.lijnen, vec(uit.zeil[1].punten[static_cast<size_t>(nu)]), f.jib_lead_pt, 0.005);
	uit.lijnen.back().zichtbaar &= fok_op;

	// de landvasten, altijd evenveel stukjes. Een lijn die langer is dan nodig hangt door
	const Basis terug = vlet.get_boat_basis().inverse();
	for (size_t i = 0; i < 2; i++) {
		const bool er = i < landvasten.size(), om_bolder = er && landvasten[i].vlak > 0.0;      // in de sluis over de rand van de kade naar een bolder
		const Vector3 wal = er ? terug * ((om_bolder ? plas.route->sluizen.over_rand(landvasten[i].bolder) : landvasten[i].wal) - vlet.pos) : Vector3();
		const Vector3 oog = er ? landvasten[i].oog : Vector3(), omlaag = terug * Vector3(0.0, -1.0, 0.0);
		const bool haakt = er && landvasten[i].om.haakt() > 0;      // achter een andere paal
		const std::vector<Vector3> om_paal = haakt ? landvasten[i].om.punten(vlet.get_boat_basis() * oog + vlet.pos, landvasten[i].wal, BOCHT) : std::vector<Vector3>();
		const double d = oog.distance_to(wal), zak = er && !haakt ? minf(ZAK, std::sqrt(0.375 * d * maxf(landvasten[i].lang - d, 0.0))) : 0.0;
		Vector3 vorige = oog;
		for (int k = 1; k <= BOCHT; k++) {
			const double deel = static_cast<double>(k) / BOCHT;
			const Vector3 p = (haakt ? terug * (om_paal[static_cast<size_t>(k)] - vlet.pos) : oog.lerp(wal, deel)) + omlaag * (4.0 * zak * deel * (1.0 - deel));
			maak_lijn(uit.lijnen, vorige, p, 0.008);
			vorige = p;
		}
		maak_lijn(uit.lijnen, om_bolder ? wal : Vector3(), om_bolder ? terug * (landvasten[i].bolder - vlet.pos) : Vector3(), 0.008);
	}

	maak_zeil(uit.zeil[0], vlet.main_cloth, vlet.main_hoist, &st_giek, &st_gaffel, elev);
	uit.zeil[0].gereefd = g.rif_m > 0.001 ? g.rif_m / vlet.main_cloth._heel_zeil().y : 0.0;
	maak_banden(uit);
	maak_mast(uit);
	maak_sleeplijn(uit.lijnen);      // als laatste, net als bij de anderen

	helling->kleed(uit);
}

/// Waar je de bemanning heen stuurt. Is er iets te doen (hijsen, reven, hozen, roeien, een lijn in de sluis), dan gaan ze eerst naar hun eigen plaats.
Gewicht VletSpel::Binnen::gewicht_nu() {
	const auto anders = [&](const char* k, double nu) { return absf(getal(invoer[k]) - nu) > 0.02; };
	const bool hijst = !plat && (anders("main_hoist", vlet.main_hoist) || (!ja(invoer["stormfok"]) && anders("jib_hoist", vlet.jib_hoist)));
	const bool reeft = vlet.kan_reven() && anders("rif", vlet.rif);
	const bool sluis = !landvasten.empty() && landvasten[0].vlak > 0.0;
	const bool redt = drenkeling.fase == Drenkeling::ZWEMT || drenkeling.fase == Drenkeling::KLIMT;
	const bool klus = hozer.bezig() || zwaardhand.bezig() || (ja(invoer["bailing"]) && vlet.hydro.water_in_boat_kg > 1.0);
	if (film || te_voet || aan_stuur >= 0 || helling->droog() || hijst || reeft || sluis || redt || klus || ja(invoer["roeistand"]) || roeier.bezig() || ja(invoer["wrikstand"]) || wrikker.bezig()) return {};
	return {!ja(invoer["auto_hike"]), getal(invoer["crew_hike_z"]), getal(invoer["crew_trim_x"])};
}

void VletSpel::Binnen::meng_beeld(double t, double dt) {
	beeld.boot = meng(vorig.boot, nieuw.boot, t);
	for (int i = 0; i < DELEN; i++) beeld.deel[i] = meng(vorig.deel[i], nieuw.deel[i], t);
	beeld.lijnen.resize(nieuw.lijnen.size());
	for (size_t i = 0; i < nieuw.lijnen.size(); i++) beeld.lijnen[i] = meng(vorig.lijnen[i], nieuw.lijnen[i], t);
	beeld.fokpak = meng(vorig.fokpak, nieuw.fokpak, t);
	beeld.fokpak.zichtbaar &= nieuw.zeil[1].zichtbaar && !zoals_godot;
	beeld.leuvers.resize(nieuw.leuvers.size());
	for (size_t i = 0; i < nieuw.leuvers.size(); i++) beeld.leuvers[i] = meng(vorig.leuvers[i], nieuw.leuvers[i], t);
	for (int z = 0; z < 2; z++) {
		const Zeil &a = vorig.zeil[z], &c = nieuw.zeil[z];
		beeld.zeil[z].zichtbaar = c.zichtbaar;
		beeld.zeil[z].gereefd = c.gereefd;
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
	g.om = {0.0, {gk.plek.x, gk.plek.y, std::atan2(-gk.x.z, gk.x.x), vlet.main_hoist > 0.5 ? vlet.main_cloth.boom_len : 0.0}, {vlet.sheet, vlet.jib_sheet}, {roer.x, roer.y, roer.z}, {roer_as.x, roer_as.y, roer_as.z}, beeld.roer * vlet.rudder_max_angle_rad, {vlet.main_hoist, vlet.jib_hoist}, true, {vlet.main_cloth.rif_m, rif::dikte(vlet.main_cloth.rif_m, 0.25)}};
	zoek_buur(g, beeld.boot);
	g.beleefd = {les.gelukt, les.gehaald + baan.gehaald, meters.klap_ms};
	g.gewicht = gewicht_nu();
	mensen.volg(dt, houdingen, lijf, schouw, beeld.roer, beeld.kant, nieuw.aan_boord, g, boot_nr);
	mensen.kleed(eigen->p.zeiler);
	if (te_voet || aan_stuur >= 0) mensen.wie[0].zichtbaar = false;      // jij bent de stuurman
	teken_wrikken(dt);
	teken_roeien(dt);
	teken_stootwillen(dt);
	teken_hozen(dt);
	teken_zwaardhand(dt);
	teken_sluislijnen(dt);
	maak_schoten(dt);
	maak_rif(rol, vlet.main_cloth, vorm[0], schouw);
	maak_anderen(t, dt);
}

}  // namespace vletspel
