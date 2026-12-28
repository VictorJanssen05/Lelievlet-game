// Waar romp, giek, gaffel, roer en zeilen van de computerboten en van andere spelers staan. Hun zeilen zijn een vaste bolling, geen berekend doek.
#include "doekrand.h"
#include "opdoek.h"
#include "samen.h"
#include "sluisgast.h"
#include "uiterlijk.h"
#include "vrij.h"

namespace vletspel {

static constexpr double BOL_GROOT = 0.11, BOL_FOK = 0.13;      // diepte van het zeil, deel van de breedte

static constexpr double NAAM_HOOG = 6.3, NAAM_BOVEN_OOG = 1.4;      // m boven het water, net boven de mast; en boven de ogen van wie een motorboot stuurt

/// Naar lij gebold: niets aan de randen, het meest op een derde van voren.
static double bol(double u, double v) { return 4.0 * u * (1.0 - u) * (1.25 - 0.5 * u) * std::sin(GD_PI * clampf(0.12 + 0.80 * v, 0.0, 1.0)); }

/// Onthoudt de maten van de zeilen uit het doek van een boot die net gehesen heeft.
void VletSpel::Binnen::meet_doek(Tuig& t, BoatPhysics& boot) {
	const SailCloth& f = boot.jib_cloth;
	const Vector3 hals = f.pos[0], schoothoek = f.pos[f.nu], top = f.pos[f.nv * (f.nu + 1)];
	t.maat.groot = boot.main_cloth;
	t.maat.roer_max = boot.rudder_max_angle_rad;
	t.maat.fok_hals = hals;
	t.maat.fok[0] = t.maat.fok[1] = {top, std::hypot(schoothoek.x - hals.x, schoothoek.z - hals.z), schoothoek.y - hals.y};
	if (!boot.heeft_stormfok()) return;
	const Vector3 sh = boot._fokken[1][0], st = boot._fokken[1][1], ss = boot._fokken[1][2];      // hals, top en schoothoek
	t.maat.fok[1] = {st, std::hypot(ss.x - sh.x, ss.z - sh.z), ss.y - sh.y};
}

/// Ook van de soort boot waar je zelf niet in vaart: een ander kan er wel in varen.
void VletSpel::Binnen::meet_tuigen() {
	for (Tuig& t : tuigen) {
		if (t.maat.fok[0].voet > 0.0) continue;
		BoatPhysics boot;
		boot.load_config(t.maten);
		boot.init_geometry(t.model);
		const Vector3 p = vec(start["plek"]);
		boot.reset_state(p.x, p.z, deg_to_rad(getal(start["koers"])));
		const Variant hoog = Variant::boek({{"rudder", 0.0}, {"sheet", 0.25}, {"jib_sheet", 0.28}, {"jib_mode", "normal"}, {"board", 1.0}, {"piekeval", 0.45}, {"main_hoist", 1.0},
				{"jib_hoist", 1.0}, {"outhaul", 0.3}, {"jib_lead", 0.35}});
		for (int i = 0; i < 180; i++) boot.step(hoog, env, &plas, STAP);
		meet_doek(t, boot);
	}
}

void VletSpel::Binnen::maak_ander(AndereBoot& uit, const BootStand& s, const Tuig& t, const ZeilStand& z) {
	SailCloth g = t.maat.groot;
	const double heel = g.boom_len - g.luff_off;
	g.rif_m = z.rif;
	const auto& hijs = z.hijs;
	uit.rif = z.rif;
	uit.hijs[0] = hijs[0];
	uit.hijs[1] = hijs[1];
	const Tuig::Doekmaat::Fok& f = t.maat.fok[z.stormfok ? 1 : 0];
	const int nu = t.nu, nv = t.nv;
	const Basis stand = draai_y(s.yaw) * draai_z(s.duik) * Basis(Vector3(1.0, 0.0, 0.0), s.helling);
	uit.boot = houding({stand, Vector3(s.plek.x, s.hoogte, s.plek.y)});
	const double kant = s.giek < 0.0 ? -1.0 : 1.0, twist = kant * deg_to_rad(6.0 + 14.0 * absf(s.giek) / boten::GIEK_MAX);
	const double elev = t.gaffel_hoek + lerpf(-0.18, 0.14, 0.45), helling = lerpf(0.04, elev, hijs[0]), klauw = lerpf(0.12, t.gaffel_y - z.rif, hijs[0]);
	const Stand3 st_giek{draai_y(s.giek), t.giek}, st_gaffel = st_giek * Stand3{draai_y(twist * hijs[0]), Vector3(0.0, klauw, 0.0)} * Stand3{draai_z(GD_PI * 0.5 - helling), Vector3()};
	uit.giek = houding(st_giek);
	uit.gaffel = houding(st_gaffel);
	uit.giek_lang = hijs[0] > 0.5 ? g.boom_len : 0.0;
	uit.rijglijn = doekrand::rijglijn(&t == &tuigen[1], t.giek, s.giek + twist * hijs[0] * 0.5, maxf(0.03, klauw / t.gaffel_y));
	uit.roer = houding({Basis(t.roer_as, s.roer * t.maat.roer_max), t.roer});
	uit.mast = houding(mast_stand(z.plat, g.mast_x));
	uit.stagen = z.plat <= 0.0;
	uit.plat = z.plat;
	uit.riem = houding(Wrikker::rust(&t == &tuigen[1]));
	for (int k = 0; k < 2; k++) uit.roeiriem[k] = houding(Roeier::rust(k));
	uit.zeil[0].gereefd = z.rif > 0.001 ? z.rif / g._heel_zeil().y : 0.0;
	uit.schouw = &t == &tuigen[1];
	if (z.rif > 0.001 && !uit.rol) uit.rol = std::make_shared<RifRol>();
	if (uit.rol) maak_rif(*uit.rol, g, t.vorm[0], uit.schouw);
	uit.aan_stuurboord = s.wind > 0.0;      // de bemanning zit aan loef

	std::vector<Vector3> groot, fok;
	const double h0 = g.luff_off / std::cos(elev) - g.head_dy * std::tan(elev), voet = g.pos[0].distance_to(g.pos[g.nu]) * (g.schoothoek_x() - g.luff_off) / heel;
	const Vector3 lij = st_giek.basis * Vector3(0.0, 0.0, kant);
	const double fk = s.fok < 0.0 ? -1.0 : 1.0;
	const double naar = s.fok * s.wind > 0.0 && absf(s.fok) < 0.7 ? -fk : fk;      // een bakke fok staat aan loef en bolt naar lij
	for (int j = 0; j <= nv; j++) {
		const double v = static_cast<double>(j) / nv;
		for (int i = 0; i <= nu; i++) {
			const double u = static_cast<double>(i) / nu;
			const Vector3 onder = st_giek * Vector3(-g.luff_off - u * voet, g.foot_dy, 0.0), boven = st_gaffel * Vector3(doekrand::onder_gaffel(uit.schouw, h0 + u * g.gaff_len), h0 + u * g.gaff_len, 0.0);
			groot.push_back(onder.lerp(boven, v) + lij * (BOL_GROOT * voet * bol(u, v) * hijs[0]));      // gestreken ligt de gaffel op de giek, met het doek ertussen
			const double h = s.fok + naar * deg_to_rad(10.0) * v, breed = f.voet * (1.0 - v);
			const Vector3 langs(-std::cos(h), 0.0, std::sin(h)), dwars(std::sin(h) * naar, 0.0, std::cos(h) * naar);
			fok.push_back(t.maat.fok_hals.lerp(f.top, v) + langs * (u * breed) + Vector3(0.0, f.op * u * (1.0 - v), 0.0) + dwars * (BOL_FOK * breed * bol(u, 0.5)));
		}
	}
	const size_t rij = static_cast<size_t>(nu) + 1;
	uit.fokpak = fokpak_stand(t.maat.fok_hals, hijs[1], z.plat, uit.schouw);
	if (hijs[1] < 0.999) for (size_t i = fok.size(); i-- > 0;) fok[i] = fok[i % rij].lerp(fok[i], maxf(hijs[1], 0.03));      // de fok zakt op zijn onderlijk
	for (size_t k = 0; k < fok.size(); k++) {      // gestreken: opgedoekt
		const size_t i = k % rij;
		const double u = static_cast<double>(i) / nu, v = static_cast<double>(k / rij) / nv;
		if (hijs[1] < 0.17) fok[k] = fok[k].lerp(opdoek::fok(vec(uit.fokpak.plek), u, v), opdoek::dicht(hijs[1]));
		if (hijs[0] >= 0.17) continue;
		const double deel = u * voet / g.gaff_len, y = h0 + minf(deel, 1.0) * g.gaff_len;
		const Vector3 op_giek = st_giek * Vector3(-g.luff_off - u * voet, opdoek::op_giek(g.losse_broek, g.foot_dy), 0.0), top = opdoek::bovenkant(op_giek, st_gaffel * Vector3(doekrand::onder_gaffel(uit.schouw, y), y, 0.0), deel);
		groot[k] = groot[k].lerp(opdoek::groot(op_giek, top, u, v), opdoek::dicht(hijs[0]));
	}
	langs_stag(fok, uit.schouw, 1.0 - opdoek::dicht(hijs[1]));
	if (hijs[1] >= 0.999) langs_mast(fok, g.mast_x);
	zeil_af(uit.zeil[0], groot, t.vorm[0]);
	zeil_af(uit.zeil[1], fok, t.vorm[0]);
}

/// Wie er in zit: de stuurman beweegt mee met zijn helmstok.
void VletSpel::Binnen::stuur_ander(AndereBoot& uit, double roer, double dt) {
	if (uit.kaal || (!uit.bemand && uit.scouts < 2)) {
		uit.mensen.reset();
		return;
	}
	if (!uit.mensen) uit.mensen = std::make_shared<Bemanning>();
	Bemanning& m = *uit.mensen;
	const Houding& h = uit.boot;
	Gevoel g = m.voel(dt, h.x.x, h.x.y, h.x.z, h.z.y);
	const Tuig& t = tuigen[uit.schouw ? 1 : 0];
	const double giek = std::atan2(-uit.giek.x.z, uit.giek.x.x);
	g.om = {0.0, {uit.giek.plek.x, uit.giek.plek.y, giek, uit.giek_lang}, {absf(giek) / boten::GIEK_MAX, absf(giek) / boten::GIEK_MAX}, {t.roer.x, t.roer.y, t.roer.z}, {t.roer_as.x, t.roer_as.y, t.roer_as.z}, roer * t.maat.roer_max, {uit.hijs[0], uit.hijs[1]}, true, {uit.rif, rif::dikte(uit.rif, 0.25)}};      // hoe hun schoten staan zie je alleen aan de giek
	zoek_buur(g, h);
	m.volg(dt, houdingen, lijf, uit.schouw, roer, uit.aan_stuurboord ? 1 : 0, uit.scouts, g, uit.vloot);
	m.wie[0].zichtbaar = uit.bemand;
	if (uit.uiterlijk) m.kleed(uit.uiterlijk->zeiler);
	wrik_ander(uit, dt);
	roei_ander(uit, dt);
}

void VletSpel::Binnen::maak_anderen(double t, double dt) {
	if (samen->aan()) return samen->maak_boten(anderen, dt);
	for (AndereBoot& a : anderen) a.uiterlijk.reset();
	if (film) {
		anderen.resize(film->zeilers.size());
		for (size_t i = 0; i < anderen.size(); i++) {
			const Film::Zeiler& z = film->zeilers[i];
			const bool is_schouw = boten::VLOOT[z.vloot].schouw;
			const BootStand s = meng(z.vorig, z.nieuw, t);
			anderen[i].vloot = z.vloot;
			anderen[i].bemand = true;
			anderen[i].scouts = 3;
			maak_ander(anderen[i], s, tuigen[is_schouw ? 1 : 0], {});
			stuur_ander(anderen[i], s.roer, dt);
		}
		return;
	}
	if (!bezig() && (!vrij->boten.empty() || gast->er())) {
		anderen.resize(vrij->boten.size() + (gast->er() ? 1 : 0));
		vrij->maak(anderen, t, dt);
		if (gast->er()) gast->maak(anderen.back(), t, dt);
		return;
	}
	const RaceSpel* r = baan.wedstrijd();
	anderen.resize(r ? r->nieuw.size() : 0);
	for (size_t i = 0; i < anderen.size(); i++) {
		anderen[i].vloot = r->race.boten[i].boot;
		anderen[i].naam = r->race.boten[i].naam;
		anderen[i].bemand = true;
		anderen[i].scouts = 3;
		const BootStand s = meng(r->vorig[i], r->nieuw[i], t);
		maak_ander(anderen[i], s, tuigen[0], {});
		stuur_ander(anderen[i], s.roer, dt);
	}
}

const std::vector<AndereBoot>& VletSpel::anderen() const { return b->anderen; }

Punt VletSpel::naam_plek(const AndereBoot& a) const {
	const std::vector<MotorBeeld>& m = b->motor_beeld;
	const bool motor = a.motor >= 0 && a.motor < static_cast<int>(m.size()) && m[a.motor].zichtbaar;
	Punt p = motor ? m[a.motor].boot.plek : a.boot.plek;
	p.y += motor ? m[a.motor].oog.y + NAAM_BOVEN_OOG : NAAM_HOOG;
	return p;
}

}  // namespace vletspel
