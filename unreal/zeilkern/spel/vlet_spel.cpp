#include "vlet_spel.h"

#include <cmath>

#include "../bron/boat_physics.h"
#include "plas.h"

namespace vletspel {

using namespace zeil;

const char* const DEEL_NAAM[DELEN] = {"romp", "giek", "gaffel", "rijglijn", "roer", "zwaard", "loper", "hendel", "vaan", "mensen_bb", "mensen_sb"};

static constexpr double STAP = 1.0 / 60.0;
static constexpr int MAX_STAPPEN = 4;      // op een trage computer gaat het spel langzamer in plaats van te haperen

// ---------------------------------------------------------------- hulpjes
static Punt punt(const Vector3& v) { return {v.x, v.y, v.z}; }
static Vector3 vec(const Variant& v) { return Vector3(getal(v[0]), getal(v[1]), getal(v[2])); }

struct Stand3 {      // Transform3D
	Basis basis;
	Vector3 plek;
	Vector3 operator*(const Vector3& p) const { return basis * p + plek; }
	Stand3 operator*(const Stand3& o) const { return {basis * o.basis, basis * o.plek + plek}; }
};
static Houding houding(const Stand3& s) { return {punt(s.basis.kolom(0)), punt(s.basis.kolom(1)), punt(s.basis.kolom(2)), punt(s.plek), true}; }
static Basis draai_y(double h) { return Basis(Vector3(0.0, 1.0, 0.0), h); }
static Basis draai_z(double h) { return Basis(Vector3(0.0, 0.0, 1.0), h); }

static Punt meng(const Punt& a, const Punt& b, double t) { return {lerpf(a.x, b.x, t), lerpf(a.y, b.y, t), lerpf(a.z, b.z, t)}; }
static Houding meng(const Houding& a, const Houding& b, double t) {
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
	double tijd = 0.0;
};

struct Lijn {
	int van, naar;      // 0 romp, 1 giek, 2 gaffel
	Vector3 a, b;
	double r;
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
	PackedFloat32Array rimpel;
	std::vector<Lijn> lijnen;
	Vector3 giek, roer, roer_as, zwaard, vaan, hand[2][2];
	bool heeft_hand[2][2] = {};
	double gaffel_y = 0.0, gaffel_hoek = 0.0, rest = 0.0, windkracht = 4.0, koers_som = 0.0, vaan_hoek = 0.0, loef = 1.0;
	int nu = 14, nv = 12, stappen = 0;
	struct Vorm { Vector2 a, b; double r; };
	std::vector<Vorm> vormen;      // steigers, palen, kades en afgemeerde boten van de hele plas
	Vector2 vormen_bij = Vector2(1e9, 1e9);
	Beeld vorig, nieuw, beeld;

	void lees_vlet(const Variant& d);
	void begin();
	void zet_wind();
	void zoek_vormen();
	void bestuur(double dt, const Invoer& in);
	void maak(Beeld& uit);
	void maak_zeil(Zeil& uit, SailCloth& doek, double hijs, const Stand3* giek_st, const Stand3* gaffel_st, double elev);
	static void maak_lijn(std::vector<Houding>& uit, const Vector3& a, const Vector3& b, double r);
	void lees_meters();
	void meng_beeld(double t);
};

/// Geeft de boot alleen wat dichtbij ligt. Opnieuw na een paar meter varen.
void VletSpel::Binnen::zoek_vormen() {
	const double RUIM = 16.0, STUK = 4.0;      // m; de boot is 2,9 m naar voren en naar achteren
	const Vector2 p(vlet.pos.x, vlet.pos.z);
	if (p.distance_squared_to(vormen_bij) < STUK * STUK) return;
	vormen_bij = p;
	Variant bij = Variant::lijst({});
	for (const Vorm& v : vormen) {
		const Vector2 d = v.b - v.a;
		const double l2 = d.dot(d), t = l2 > 0.0 ? clampf((p - v.a).dot(d) / l2, 0.0, 1.0) : 0.0;
		const double ver = v.r + RUIM;
		if (p.distance_squared_to(v.a + d * t) < ver * ver) bij.append(Variant::boek({{"a", v.a}, {"b", v.b}, {"r", v.r}}));
	}
	vlet.static_obstacles = bij;
}

// ---------------------------------------------------------------- laden
void VletSpel::Binnen::lees_vlet(const Variant& d) {
	nu = static_cast<int>(geheel(d["nu"]));
	nv = static_cast<int>(geheel(d["nv"]));
	giek = vec(d["giek"]);
	roer = vec(d["roer"]);
	roer_as = vec(d["roer_as"]);
	zwaard = vec(d["zwaard"]);
	vaan = vec(d["vaan"]);
	gaffel_y = d["gaffel_y"];
	gaffel_hoek = d["gaffel_hoek"];
	const auto stel = [](const std::string& s) { return s == "boom" ? 1 : s == "gaff" ? 2 : 0; };
	for (const Variant& l : d["lijnen"]) lijnen.push_back({stel(l["fa"].tekst()), stel(l["fb"].tekst()), vec(l["a"]), vec(l["b"]), l["r"]});
	for (int k = 0; k < 2; k++) {
		const Variant& h = d["handen"][k == 0 ? "bb" : "sb"];
		for (int i = 0; i < 2 && i < h.size(); i++) {
			heeft_hand[k][i] = h[i].size() == 3;
			if (heeft_hand[k][i]) hand[k][i] = vec(h[i]);
		}
	}
	for (int z = 0; z < 2; z++) {
		const Variant& q = d[z == 0 ? "main" : "jib"];
		for (const Variant& w : q["uv_front"]) vorm[z].uv_bb.push_back(static_cast<float>(getal(w)));
		for (const Variant& w : q["uv_back"]) vorm[z].uv_sb.push_back(static_cast<float>(getal(w)));
		for (int j = 0; j < nv; j++) {
			for (int i = 0; i < nu; i++) {
				const int a = j * (nu + 1) + i, o = a + nu + 1;
				for (const int k : {a, o, a + 1, a + 1, o, o + 1}) vorm[z].driehoeken_bb.push_back(k);
				for (const int k : {a, a + 1, o, a + 1, o + 1, o}) vorm[z].driehoeken_sb.push_back(k);
			}
		}
	}
}

void VletSpel::Binnen::begin() {
	hek.vergeet();
	invoer = Variant::boek({{"rudder", 0.0}, {"player", 0.0}, {"sheet", 0.25}, {"jib_sheet", 0.28}, {"jib_mode", "normal"}, {"board", 1.0}, {"piekeval", 0.45},
			{"main_hoist", 1.0}, {"jib_hoist", 1.0}, {"rif", 0.0}, {"stormfok", false}, {"outhaul", 0.3}, {"jib_lead", 0.35}, {"crew_trim_x", 0.0}, {"crew_hike_z", 0.0},
			{"crew_count", 3}, {"auto_hike", true}, {"bailing", false}, {"wrik", 0.0}, {"wrikstand", false}, {"free_helm", false}});
	schoot = SchootLoop();
	koers_som = rest = 0.0;
	const Vector3 p = vec(start["plek"]);
	vlet.crew_count = 3;
	vlet.reset_state(p.x, p.z, deg_to_rad(getal(start["koers"])));
	vlet.zet_rif(0.0);
	vlet.u = 1.5;
	for (int i = 0; i < 180; i++) {      // zeilen laten vollopen voordat het beeld opengaat
		vlet.step(invoer, env, &plas, STAP);
		env.sim_time += STAP;
	}
	maak(vorig);
	nieuw = vorig;
}

void VletSpel::Binnen::zet_wind() {
	env.wind_speed = GolfVeld::beaufort(windkracht);
	plas.koppel(env);
	water.tp_laag = env.spec_tp.x;
	water.tp_hoog = env.spec_tp.y;
	water.rimpel = clampf(env.wind_speed / 7.0, 0.05, 1.0);
	water.tabel.assign(static_cast<size_t>(Golfplaatjes::TAB_B * Golfplaatjes::TAB_H * 4), 0.0f);
	for (size_t i = 0; i < water.tabel.size() && i < static_cast<size_t>(env.spec_tab.size()); i++) water.tabel[i] = env.spec_tab[static_cast<int64_t>(i)].v;
	water.veld.assign(static_cast<size_t>(Golfplaatjes::VELD * Golfplaatjes::VELD * 4), 0.0f);
	for (int64_t i = 0; i < Plas::AMP_N * Plas::AMP_N; i++) {
		water.veld[static_cast<size_t>(i * 4)] = plas.hs[i].v;
		water.veld[static_cast<size_t>(i * 4 + 1)] = plas.tp[i].v;
	}
	water.versie++;
	// richting x, z, golfgetal en fase van de kleine rimpels (GolfVeld.rimpels)
	RandomNumberGenerator rng;
	rng.zet_seed(3);
	const double midden = std::atan2(std::cos(env.wind_base_from), -std::sin(env.wind_base_from));
	rimpel.clear();
	for (int i = 0; i < 24; i++) {
		double th = rng.randf();
		th += rng.randf();
		th += rng.randf();
		th = midden + (th - 1.5) * 1.1;
		rimpel.append(std::cos(th));
		rimpel.append(std::sin(th));
		rimpel.append(GD_TAU / (0.2 * std::pow(15.0, rng.randf())));
		rimpel.append(rng.randf() * GD_TAU);
	}
}

// ---------------------------------------------------------------- besturing (scripts/main.gd, _boot_toetsen)
void VletSpel::Binnen::bestuur(double dt, const Invoer& in) {
	const auto schuif = [&](const char* k, double snelheid, double lo = 0.0) { invoer[k] = clampf(getal(invoer[k]) + dt * snelheid, lo, 1.0); };
	const auto wissel = [&](const char* k) { invoer[k] = getal(invoer[k]) > 0.5 ? 0.0 : 1.0; return getal(invoer[k]) > 0.5; };

	if (in.automaat) {
		double fout = deg_to_rad(in.koers_doel) - vlet.get_compass_heading();
		fout = std::atan2(std::sin(fout), std::cos(fout));
		koers_som = clampf(koers_som + fout * dt, -0.6, 0.6);
		invoer["player"] = vlet.pilot_helm(fout * 2.6 + koers_som * 1.1 + vlet.r * 1.4);
		invoer["free_helm"] = false;
	} else {
		const double kr = clampf(in.roer + in.stick, -1.0, 1.0);
		if (in.roer_midden) invoer["player"] = 0.0;
		else invoer["player"] = lerpf(getal(invoer["player"]), kr, minf(1.0, dt * (in.stick != 0.0 ? 8.0 : kr != 0.0 ? 3.0 : 5.0)));
		const bool los = absf(kr) < 1e-5 && !in.roer_midden;      // niemand aan de helmstok: het roer zoekt zelf zijn stand
		invoer["free_helm"] = los;
		if (los) invoer["player"] = vlet.rudder;
	}
	invoer["rudder"] = getal(invoer["player"]);
	vlet.kies_fok_kant(invoer);

	const bool gestreken = getal(invoer["main_hoist"]) < 0.5 && getal(invoer["jib_hoist"]) < 0.5;
	invoer["wrik"] = gestreken ? clampf(-in.grootschoot + in.groot_trigger - in.fok_trigger, -1.0, 1.0) : 0.0;
	invoer["wrikstand"] = gestreken;
	const double vlot = schoot.factor(vlet.boom, env.wind_from - vlet.get_compass_heading(), dt);
	double s = invoer["sheet"];
	if (in.grootschoot != 0.0) s = SchootLoop::trek(s, dt * 0.3 * in.grootschoot * (in.grootschoot > 0.0 ? vlot : 1.0));
	if (in.groot_trigger > 0.0) s = SchootLoop::trek(s, -dt * 0.45 * in.groot_trigger);
	invoer["sheet"] = s;
	s = invoer["jib_sheet"];
	if (in.fokkenschoot != 0.0) s = SchootLoop::trek(s, dt * 0.3 * in.fokkenschoot);
	if (in.fok_trigger > 0.0) s = SchootLoop::trek(s, -dt * 0.45 * in.fok_trigger);
	invoer["jib_sheet"] = s;

	schuif("crew_trim_x", 0.8 * in.bemanning_voor, -1.0);
	if (in.uitzitten != 0.0) {
		invoer["auto_hike"] = false;
		schuif("crew_hike_z", 1.2 * in.uitzitten, -1.0);
	}
	schuif("piekeval", 0.4 * in.piekeval);
	schuif("outhaul", 0.4 * in.onderlijk);
	schuif("jib_lead", 0.4 * in.leioog);

	std::string& zeg = meters.bericht;
	zeg.clear();
	if (in.fok_over) { vlet.wissel_fok(invoer); zeg = "Fok over"; }
	if (in.zwaard) zeg = wissel("board") ? "Zwaard omlaag" : "Zwaard omhoog";
	if (in.hijs_groot) zeg = wissel("main_hoist") ? "Grootzeil hijsen" : "Grootzeil strijken";
	if (in.hijs_fok) zeg = wissel("jib_hoist") ? "Fok hijsen" : "Fok strijken";
	if (in.rif && vlet.rif_max > 0) {
		const int64_t r = (std::llround(getal(invoer["rif"])) + 1) % (vlet.rif_max + 1);
		invoer["rif"] = static_cast<double>(r);
		zeg = r == 0 ? "Alle riffen eruit" : "Rif " + std::to_string(r);
	}
	if (in.stormfok && vlet.heeft_stormfok()) {
		invoer["stormfok"] = !ja(invoer["stormfok"]);
		zeg = ja(invoer["stormfok"]) ? "Stormfok" : "Gewone fok";
	}
	if (in.hozen) {
		invoer["bailing"] = !ja(invoer["bailing"]);
		zeg = ja(invoer["bailing"]) ? "Hozen" : "Stoppen met hozen";
	}
	if (in.vanzelf_uitzitten) {
		invoer["auto_hike"] = !ja(invoer["auto_hike"]);
		zeg = ja(invoer["auto_hike"]) ? "Vanzelf uitzitten: aan" : "Zelf uitzitten";
	}
	if (in.windkracht != 0) {
		windkracht = clampf(windkracht + in.windkracht, 0.0, 8.0);
		zet_wind();
		zeg = "Windkracht " + std::to_string(static_cast<int>(windkracht));
	}
}

// ---------------------------------------------------------------- waar alles staat (scripts/render/boat_builder.gd, pose_boat_fsi)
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

void VletSpel::Binnen::meng_beeld(double t) {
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
}

void VletSpel::Binnen::lees_meters() {
	const auto graden = [](double r) { return rad_to_deg(wrapf(r, -GD_PI, GD_PI)); };
	const double koers = vlet.get_compass_heading();
	meters.vaart_kn = std::sqrt(vlet.u * vlet.u + vlet.v * vlet.v) * 1.943844;
	meters.koers = fposmod(rad_to_deg(koers), 360.0);
	meters.helling = rad_to_deg(vlet.phi);
	meters.wind_van = fposmod(rad_to_deg(vlet.wind_van), 360.0);
	meters.windkracht = windkracht;
	meters.wind_hoek = graden(vlet.wind_van - koers);
	meters.wind_schijn = graden(vlet.schijn_hoek);
	meters.grootschoot = invoer["sheet"];
	meters.fokkenschoot = invoer["jib_sheet"];
	meters.zwaard = vlet.board;
	meters.water_kg = vlet.hydro.water_in_boat_kg;
	meters.rif = static_cast<int>(std::llround(vlet.rif));
	meters.grootzeil_op = getal(invoer["main_hoist"]) > 0.5;
	meters.fok_op = getal(invoer["jib_hoist"]) > 0.5;
	meters.fok_bak = vlet.fok_over;
	meters.stormfok = vlet.stormfok;
	meters.hoost = ja(invoer["bailing"]);
	meters.vanzelf_uitzitten = ja(invoer["auto_hike"]);
	meters.aan_de_grond = vlet.on_land;
	meters.vol = vlet.flooded;
}

// ---------------------------------------------------------------- naar buiten
VletSpel::VletSpel() : b(new Binnen) {}
VletSpel::~VletSpel() = default;

std::string VletSpel::laad(const std::function<std::string(const char*)>& lees) {
	bool goed = false;
	const auto json = [&](const char* naam) {
		const Variant v = Variant::lees_json(lees(naam), &goed);
		goed = goed && v.soort == Variant::BOEK;
		return v;
	};
	if (!b->model.lees(lees("lelievlet.json"))) return "lelievlet.json";
	const Variant maten = json("vlet_physics.json");
	if (!goed) return "vlet_physics.json";
	const Variant delen = json("vlet.json");
	if (!goed) return "vlet.json";
	const Variant scene = json("scene.json");
	if (!goed || !scene.has("start")) return "scene.json";
	if (!b->plas.lees(lees("plas.json"))) return "plas.json";
	const Variant kop = json("kielzog.json");
	if (!goed) return "kielzog.json";
	const Variant& hv = kop["boten"]["vlet"];
	if (!b->hek.lees(lees("kielzog.bin"), static_cast<int>(geheel(kop["nx"])), static_cast<int>(geheel(kop["ny"])), getal(kop["x0"]), getal(kop["dx"]), getal(kop["stap"]),
			static_cast<int>(geheel(hv["laag"])), static_cast<int>(geheel(hv["lagen"])), getal(hv["v0"]))) return "kielzog.bin";
	b->start = scene["start"];
	if (scene.has("obstakels")) {
		for (const Variant& v : scene["obstakels"]) b->vormen.push_back({Vector2(getal(v[0]), getal(v[1])), Vector2(getal(v[2]), getal(v[3])), getal(v[4])});
	}
	b->lees_vlet(delen);
	b->env.wind_from = b->env.wind_base_from = deg_to_rad(getal(b->start["wind"]));
	b->zet_wind();
	b->vlet.load_config(maten);
	b->vlet.init_geometry(b->model);
	b->begin();
	b->meng_beeld(1.0);
	b->lees_meters();
	return "";
}

void VletSpel::zet_start(double x, double z, double koers) {
	b->start["plek"] = Variant::lijst({x, 0.0, z});
	b->start["koers"] = koers;
	b->begin();
	b->meng_beeld(1.0);
	b->lees_meters();
}

void VletSpel::verder(double dt, const Invoer& in) {
	dt = clampf(dt, 0.0, 0.25);
	if (in.opnieuw) b->begin();
	b->bestuur(dt, in);
	if (in.opnieuw) b->meters.bericht = "Opnieuw";
	b->rest += dt;
	b->stappen = 0;
	while (b->rest >= STAP - 1e-6 && b->stappen < MAX_STAPPEN) {
		b->rest = maxf(0.0, b->rest - STAP);
		b->stappen++;
		b->zoek_vormen();
		b->vlet.step(b->invoer, b->env, &b->plas, STAP);
		b->env.sim_time += STAP;
		std::swap(b->vorig, b->nieuw);
		b->maak(b->nieuw);
	}
	if (b->stappen == MAX_STAPPEN) b->rest = 0.0;
	b->meng_beeld(clampf(b->rest / STAP, 0.0, 1.0));
	b->lees_meters();
}

Houding VletSpel::boot() const { return b->beeld.boot; }
Houding VletSpel::deel(Deel d) const { return b->beeld.deel[d]; }
const std::vector<Houding>& VletSpel::lijnen() const { return b->beeld.lijnen; }
const Zeil& VletSpel::zeil(int nr) const { return b->beeld.zeil[nr]; }
const ZeilVorm& VletSpel::zeilvorm(int nr) const { return b->vorm[nr]; }
const Meters& VletSpel::meters() const { return b->meters; }
double VletSpel::waterhoogte(double x, double z) const { return b->env.water_height(x, z, b->beeld.tijd); }
double VletSpel::tijd() const { return b->beeld.tijd; }
int VletSpel::laatste_stappen() const { return b->stappen; }

Hekgolf& VletSpel::hekgolf() {
	const Vector3 v = b->vlet.get_world_velocity();
	b->hek.volg(b->beeld.boot.plek.x, b->beeld.boot.plek.z, v.x, v.z, b->beeld.tijd);
	return b->hek;
}

const Golfplaatjes& VletSpel::golven(double x, double z) {
	Golfplaatjes& w = b->water;
	const EnvState& e = b->env;
	const double t = b->beeld.tijd;
	const auto fase = [](double f) { return static_cast<float>(std::remainder(f, GD_TAU)); };
	w.golven.assign(static_cast<size_t>(Golfplaatjes::GOLF_B * Golfplaatjes::GOLF_H * 4), 0.0f);
	float* g = w.golven.data();
	for (int64_t c = 0; c < mini(e._s_k.size(), Golfplaatjes::GOLF_B); c++) {
		float *r0 = g + c * 4, *r1 = r0 + Golfplaatjes::GOLF_B * 4;
		r0[0] = e._s_kx[c].v;
		r0[1] = e._s_kz[c].v;
		r0[2] = fase(e._s_kx[c] * x + e._s_kz[c] * z - e._s_w[c] * t + e._s_ph[c]);
		r0[3] = e._s_k[c].v;
		r1[0] = e._s_ux[c].v;
		r1[1] = e._s_uz[c].v;
	}
	for (int64_t i = 0; i < 24; i++) {
		const double k = b->rimpel[i * 4 + 2];
		float* r = g + Golfplaatjes::GOLF_B * 8 + i * 4;
		r[0] = b->rimpel[i * 4].v;
		r[1] = b->rimpel[i * 4 + 1].v;
		r[2] = b->rimpel[i * 4 + 2].v;
		r[3] = fase(k * (b->rimpel[i * 4] * x + b->rimpel[i * 4 + 1] * z) - std::sqrt(9.81 * k) * t + b->rimpel[i * 4 + 3]);
	}
	return w;
}

}  // namespace vletspel
