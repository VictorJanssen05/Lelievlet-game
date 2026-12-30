// Wat er om je heen is dat geluid maakt: riet, bomen, oever, masten, je eigen boot en andere motorboten. Hoe hard dat klinkt, staat in klanken.cpp.
#include <iterator>

#include "frituur.h"
#include "helling.h"
#include "klus.h"
#include "masten.h"
#include "samen.h"
#include "sloepen.h"
#include "vlet_binnen.h"

namespace vletspel {

namespace {
constexpr double BOOMVAK = 20.0;      // m
constexpr double RONDKIJK = 0.25;     // s tussen twee keer rondkijken: zo snel verandert het niet
constexpr double LOOPT[KLANKEN] = {1.0, 450.0, 380.0, 1.0};      // toeren: daaronder loopt de motor niet (geluid.h, Klank)
constexpr double N302[][2] = {{-656.0, 161.5}, {-572.8, 234.8}, {-330.0, 425.0}, {-125.0, 550.0}, {130.0, 715.0}};      // Harderbrug (BGT, harderbrug.gd), het eiland, het aquaduct
constexpr int64_t RIJ = 100000;
int64_t boomvak(double x, double z) { return static_cast<int64_t>(std::floor(x / BOOMVAK)) * RIJ + static_cast<int64_t>(std::floor(z / BOOMVAK)); }

void erbij(Rondom& w, double hoeveel, double x, double z, double ver) {
	w.veel += hoeveel;
	if (ver < 1e-6) return;
	w.x += hoeveel * x / ver;
	w.z += hoeveel * z / ver;
}
void klaar(Rondom& w) {
	if (w.veel < 1e-9) return;
	w.x /= w.veel;
	w.z /= w.veel;
}
}  // namespace

/// Telt de bomen van scene.json per vak; een struik ruist minder dan een boom.
void VletSpel::Binnen::tel_bomen(const Variant& scene) {
	bomen.clear();
	for (const char* lijst : {"bomen", "route_bomen"}) {
		if (!scene.has(lijst)) continue;
		for (const Variant& v : scene[lijst]) bomen[boomvak(getal(v[1]), getal(v[3]))] += getal(v[0]) > 5.5 && getal(v[0]) < 7.5 ? 0.3f : 1.0f;      // na de wilg (5) komen hazelaar en vlier, en dan de treurwilg
	}
}

/// Vier keer per seconde: wat ligt er rond het oor?
void VletSpel::Binnen::kijk_rond(KlankStand& s) {
	const double x = s.oor.x, z = s.oor.z;
	s.oever = plas.land_sdf(x, z);
	const Vector2 weg = plas.land_grad(x, z);      // van het land af
	const double nat = maxf(0.0, 4.0 - s.oever);
	s.golf = plas.golf_at(x + weg.x * nat, z + weg.y * nat).x;
	const double kant = s.oever > 0.0 ? 1.0 : -1.0, ver_kant = clampf(std::fabs(s.oever) / 6.0, 0.0, 1.0);
	s.kant = {1.0, -weg.x * kant * ver_kant, -weg.y * kant * ver_kant};
	s.riet = s.bomen = s.masten = {};
	for (double r = 2.0; r < 90.0; r *= 1.45) {      // ringen, steeds wijder; elke stip staat voor zijn stuk van de ring
		const double vlak = GD_TAU / 16.0 * r * r * 0.37;
		for (int k = 0; k < 16; k++) {
			const double h = GD_TAU * (k + 0.5 * (static_cast<int>(r) % 2)) / 16.0, dx = std::cos(h) * r, dz = std::sin(h) * r;
			if (groei.riet(x + dx, z + dz)) erbij(s.riet, vlak / (r * r + 25.0), dx, dz, r);
		}
	}
	klaar(s.riet);
	for (int i = -6; i <= 6; i++) {
		for (int j = -6; j <= 6; j++) {
			const double mx = (std::floor(x / BOOMVAK) + i + 0.5) * BOOMVAK, mz = (std::floor(z / BOOMVAK) + j + 0.5) * BOOMVAK, dx = mx - x, dz = mz - z, r = std::hypot(dx, dz);
			const auto v = bomen.find(boomvak(mx, mz));
			if (v != bomen.end()) erbij(s.bomen, v->second / (r * r + 150.0), dx, dz, r);
		}
	}
	klaar(s.bomen);
	const int hier = s.stad ? 0 : 1;
	for (const Mastplek& m : MASTPLEKKEN) {
		const double dx = m.x - x, dz = m.z - z, r = std::hypot(dx, dz);
		if (m.gebied == hier && r < 500.0) erbij(s.masten, m.masten / (r * r + 900.0), dx, dz, r);
	}
	klaar(s.masten);
}

void VletSpel::Binnen::luister(const Punt& oor, int dag) {
	KlankStand& s = klankstand;
	double dt = beeld.tijd - klank_tijd;
	klank_tijd = beeld.tijd;
	const Houding& ik = aan_stuur >= 0 ? motor_beeld[aan_stuur].boot : beeld.boot;
	if (dt < 0.0 || dt > 2.0 || std::hypot(ik.plek.x - s.boot.x, ik.plek.z - s.boot.z) > 20.0) {      // opnieuw begonnen, ergens anders, of in een andere boot
		dt = clampf(dt, 0.0, 0.1);
		klanken.vergeet();
		klank_wacht = 0.0;
		s.boot = ik.plek;
	}
	s.oor = oor;
	s.dag = dag;
	s.stad = samen->gebied == 0;
	klank_wacht -= dt;
	if (klank_wacht <= 0.0) {
		klank_wacht = RONDKIJK;
		kijk_rond(s);
	}
	s.binnen = meters.in_kajuit || klus->bezig();
	s.wind = env.wind_speed * clampf(env.gust_raw(oor.x, oor.z, beeld.tijd), 0.3, 1.8) * env.wind_vec_at(oor.x, oor.z, beeld.tijd).length();
	s.op = dt > 0.0 ? clampf((ik.plek.y - s.boot.y) / dt, -5.0, 5.0) : s.op;
	s.boot = ik.plek;
	s.zeilt = aan_stuur < 0 && !te_voet && !ja(invoer["wrikstand"]) && !ja(invoer["roeistand"]);
	s.droog = aan_stuur < 0 && helling->droog();
	s.vaart = aan_stuur >= 0 ? motorboten[aan_stuur].boot->vaart() : std::hypot(vlet.u, vlet.v);
	s.schijn = meters.schijn_ms;
	const double op_groot = clampf(vlet.main_hoist, 0.0, 1.0), op_fok = clampf(vlet.jib_hoist, 0.0, 1.0);
	s.killen_groot = s.killen_fok = 0.0;
	if (aan_stuur < 0 && !s.droog) {
		s.killen_groot = clampf(vlet.flap, 0.0, 1.0) * op_groot;
		s.killen_fok = clampf(vlet.jflap, 0.0, 1.0) * op_fok;
	}
	s.giek = meters.giek;
	s.schoot = getal(invoer["sheet"]) + getal(invoer["jib_sheet"]);
	s.vast = aan_stuur >= 0 ? static_cast<int>(motorboten[aan_stuur].boot->vast) : vast;
	const double staat = vlet.main_hoist + vlet.jib_hoist + vlet.board;      // wat er te hijsen of te vieren is
	s.hijst = aan_stuur < 0 && dt > 0.0 ? minf(std::fabs(staat - klank_hijs) / dt, 2.0) : 0.0;
	klank_hijs = staat;
	s.wrikt = aan_stuur < 0 && !te_voet && ja(invoer["wrikstand"]) ? std::fabs(getal(invoer["wrik"])) : 0.0;
	s.roeit = aan_stuur < 0 && !te_voet && roeier.klaar() && getal(invoer["roei"]) != 0.0 ? vlet.roei_diep ? 1.0 : 0.15 : 0.0;
	if (const boten::Roeiboot* r = aan_stuur >= 0 ? motorboten[aan_stuur].boot->roeiboot() : nullptr; r && r->haalt()) s.roeit = maxf(0.15, maxf(r->diep(0), r->diep(1)));
	s.hoost = aan_stuur < 0 && meters.hoost;
	s.stootwillen = aan_stuur < 0 && meters.stootwillen;
	s.klap = meters.klap_ms;
	s.dieren.clear();
	for (const Zwaan& z : zwanen.lijst()) s.dieren.push_back({z.soort, {z.plek.x, 0.5, z.plek.y}, z.schrik > 0.0});
	s.vol = vlet.flooded;
	s.vliegt = aan_stuur >= 0 ? motorboten[aan_stuur].boot->vliegt_s() : 0.0;
	s.zwemt = te_voet && loper.zwemt;
	s.loop = te_voet ? loper.vaart : 0.0;
	luister_motoren(s);
	luister_anderen(s, dt);
	luister_anker(s, dt);
	frituur->luister(s);
	luister_wal(s);
	luister_hol(s);
	klanken.verder(s, [this](VogelPlek w, double x, double z) {
		const double oever = plas.land_sdf(x, z);
		if (w == V_RIET) return groei.riet(x, z);
		if (w == V_BOOM) return bomen.count(boomvak(x, z)) > 0;
		if (w == V_WATER) return oever > 1.0 && oever < 25.0;
		return oever > -60.0;      // meeuwen en ganzen blijven bij het water
	}, dt);
}

/// Welke motoren er om je heen draaien, en welke er net startten of afsloegen.
void VletSpel::Binnen::luister_motoren(KlankStand& s) {
	for (KlankStand::Motor& m : s.motor) m = {};
	s.gestart.clear();
	const bool nieuw = motor_liep.size() != motorboten.size();
	motor_liep.resize(motorboten.size(), false);
	for (int k = 0; k < static_cast<int>(motorboten.size()); k++) {
		const Motorplek& m = motorboten[k];
		const Punt p{motor_beeld[k].boot.plek.x, motor_beeld[k].boot.plek.y + 0.5, motor_beeld[k].boot.plek.z};
		const Klank klank = motorklank(m.sleutel);
		double toeren = m.weg || !motor_beeld[k].zichtbaar ? 0.0 : m.boot->toeren();
		if (toeren < LOOPT[static_cast<int>(klank)]) toeren = 0.0;      // uitgezet: het vliegwiel draait nog na, maar dat zit in de opname van het afslaan
		const double ver = std::hypot(p.x - s.oor.x, p.y - s.oor.y, p.z - s.oor.z);
		if (!nieuw && (toeren > 1.0) != motor_liep[k] && ver < 150.0 && !m.weg) s.gestart.push_back({klank, toeren > 1.0, k == aan_stuur, p});
		motor_liep[k] = toeren > 1.0;
		KlankStand::Motor& luidst = s.motor[static_cast<int>(klank)];
		if (k == aan_stuur || toeren < 1.0 || (luidst.toeren > 1.0 && ver >= luidst.ver)) continue;
		luidst = {toeren, std::fabs(m.boot->stand(1.0).w[boten::W_HENDEL]), ver, p};
	}
	sloepen->luister(s);
}

/// De zeilboten van anderen: hoe hard ze varen, en of ze met klapperende zeilen in de wind liggen.
void VletSpel::Binnen::luister_anderen(KlankStand& s, double dt) {
	s.ander_vaart = s.ander_klapper = {};
	ander_was.resize(anderen.size());
	const auto hoor = [&s](KlankStand::Ander& wie, double hard, double dicht, const Punt& p) {
		const double ver = std::hypot(p.x - s.oor.x, p.y - s.oor.y, p.z - s.oor.z), nu = hard * minf(1.0, 2.0 * afstand_deel(ver, dicht) - 0.06);
		if (nu > wie.hard) wie = {nu, ver, p};
	};
	for (size_t k = 0; k < anderen.size(); k++) {
		const AndereBoot& a = anderen[k];
		const Punt& p = a.boot.plek;
		AnderWas& was = ander_was[k];
		const double vx = dt > 0.0 ? (p.x - was.plek.x) / dt : 0.0, vz = dt > 0.0 ? (p.z - was.plek.z) / dt : 0.0;
		if (std::hypot(vx, vz) < 12.0) {      // anders is hij net verschenen of neergezet
			was.vx += (vx - was.vx) * minf(1.0, 2.0 * dt);
			was.vz += (vz - was.vz) * minf(1.0, 2.0 * dt);
		}
		was.plek = p;
		if (!a.boot.zichtbaar || a.kaal || a.stil || a.motor >= 0) continue;
		hoor(s.ander_vaart, smoothstep(0.6, 4.0, std::hypot(was.vx, was.vz)), 8.0, p);
		if (a.giek_lang <= 0.0) continue;
		const Vector2 w = env.wind_vec_at(p.x, p.z, beeld.tijd) * env.wind_speed, schijn(w.x - was.vx, w.y - was.vz);
		const double hard = schijn.length(), boeg = std::hypot(a.boot.x.x, a.boot.x.z);
		if (hard < 0.5 || boeg < 1e-3) continue;
		const double in_wind = -(schijn.x * a.boot.x.x + schijn.y * a.boot.x.z) / (hard * boeg);      // cos van de hoek tussen boeg en wind
		hoor(s.ander_klapper, smoothstep(std::cos(deg_to_rad(24.0)), std::cos(deg_to_rad(12.0)), in_wind) * smoothstep(1.0, 10.0, hard), 14.0, {p.x, p.y + 3.0, p.z});
	}
}

/// Met de wind mee draagt geluid verder dan ertegenin. Pas ver weg merk je dat.
double VletSpel::Binnen::draagt(const KlankStand& s, const Punt& van) {
	const double x = s.oor.x - van.x, z = s.oor.z - van.z, ver = std::hypot(x, z);
	if (ver < 1.0) return 1.0;
	const Vector2 w = env.wind_vec_at(s.oor.x, s.oor.z, beeld.tijd);
	return 1.0 + 0.5 * (w.x * x + w.y * z) / ver * smoothstep(1.0, 6.0, env.wind_speed) * smoothstep(50.0, 400.0, ver);
}

/// Strandjes, speelplekken en de kinderboerderij van OpenStreetMap (tools/kaart/bron/osm_land.json.gz), op hun echte plek aan de Kralingse Plas.
/// Op Harderhaven het terrein van de zeilschool, en de N302 over de Harderbrug en door het aquaduct.
void VletSpel::Binnen::luister_wal(KlankStand& s) {
	static constexpr double PLAS[][2] = {{-235.0, -601.0}, {-495.0, -265.0}, {-583.0, -286.0}, {-630.0, -470.0}, {646.0, -479.0}, {-516.0, 555.0}, {-726.0, 582.0}}, HAVEN[][2] = {{-392.0, -455.0}};
	static constexpr double DE_KRAAL[2] = {-630.0, -470.0};
	s.kinderen = s.weg = 0.0;
	if (plas.route && plas.op_route(s.oor.x)) return;
	const auto speelt = [&](const double (&p)[2]) {
		const Punt plek{p[0], 1.5, p[1]};
		const double hard = (1.0 - smoothstep(30.0, 320.0, std::hypot(p[0] - s.oor.x, p[1] - s.oor.z))) * draagt(s, plek);
		if (hard > s.kinderen) s.kinderen = hard, s.kinderen_plek = plek;
	};
	if (!s.stad) {
		for (const auto& p : HAVEN) speelt(p);
		for (size_t i = 0; i + 1 < std::size(N302); i++) {
			const Vector2 a(N302[i][0], N302[i][1]), b(N302[i + 1][0], N302[i + 1][1]), oor(s.oor.x, s.oor.z), ab = b - a;
			const Vector2 p = a + ab * clampf((oor - a).dot(ab) / ab.dot(ab), 0.0, 1.0);
			const Punt plek{p.x, i == 0 ? 8.0 : 1.0, p.y};
			const double hard = (i < 2 ? 1.0 : 0.45) * afstand_deel(std::hypot(p.x - oor.x, p.y - oor.y), 60.0) * draagt(s, plek);      // door het aquaduct ligt hij diep in een betonnen bak
			if (hard > s.weg) s.weg = hard, s.weg_plek = plek;
		}
		return;
	}
	for (const auto& p : PLAS) speelt(p);
	s.dieren.push_back({KERK, {-122.0, 45.0, 1742.0}, false});      // de Sint-Lambertuskerk, op de plek van Wikipedia (51 55 12 N, 4 30 50 O)
	s.dieren.push_back({BOERDERIJ, {DE_KRAAL[0], 1.0, DE_KRAAL[1]}, false});
}

/// Steen en beton om je heen: een brug boven je hoofd, of de muren van de kolk als het water laag staat.
void VletSpel::Binnen::luister_hol(KlankStand& s) {
	s.brug = s.hol = 0.0;
	if (!s.stad) {      // de Harderbrug: 27 m breed, 7,2 m hoog, met pijlers van beton
		const Vector2 a(N302[0][0], N302[0][1]), b(N302[1][0], N302[1][1]), oor(s.oor.x, s.oor.z), ab = b - a;
		const double langs = clampf((oor - a).dot(ab) / ab.dot(ab), 0.0, 1.0), naast = maxf(0.0, (oor - (a + ab * langs)).length() - 13.6);
		s.brug = 1.0 - smoothstep(0.0, 40.0, naast);
		s.brug_plek = {(a.x + b.x) * 0.5, 8.5, (a.y + b.y) * 0.5};
		s.hol = s.oor.y < 7.2 ? 1.0 - smoothstep(0.0, 4.0, naast) : 0.0;
		return;
	}
	if (!plas.route || !plas.op_route(s.oor.x)) return;
	const Vector2 hier(s.oor.x, s.oor.z);
	double ver = 0.0;
	if (const route::Brug* brug = plas.route->bruggen.bij(hier, 40.0, ver)) {
		double vlak = 0.0;      // m2; over een smal bruggetje rijden geen auto's
		for (int64_t i = 0, n = brug->vlak.size(); i < n; i++) {
			const Vector2 p = brug->vlak[i], q = brug->vlak[(i + 1) % n];
			vlak += (p.x * q.y - p.y * q.x) * 0.5;
		}
		const double breed = smoothstep(60.0, 300.0, std::fabs(vlak)), laag = s.oor.y < brug->boven ? 1.0 : 0.0;
		s.brug = breed * (1.0 - smoothstep(0.0, 40.0, ver));
		s.brug_plek = {brug->midden.x, brug->boven, brug->midden.y};
		s.hol = laag * (0.35 + 0.65 * breed) * (1.0 - smoothstep(0.0, 4.0, ver));
	}
	const int nr = plas.route->sluizen.kolk(hier);
	if (nr >= 0) s.hol = maxf(s.hol, 0.8 * smoothstep(1.0, 3.0, route::Sluizen::KADE[nr] - plas.route->sluizen.kolk_peil(nr, env.sim_time)) * (1.0 - smoothstep(-0.5, 2.5, s.oor.y - route::Sluizen::KADE[nr])));
}

const Klanken& VletSpel::klanken(const Punt& oor, int dag) {
	b->luister(oor, dag);
	return b->klanken;
}

}  // namespace vletspel
