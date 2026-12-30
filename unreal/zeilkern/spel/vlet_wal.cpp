// Uitstappen, aan wal lopen en weer instappen (scripts/player/walker.gd). Het lopen zelf staat in wal/loper.cpp.
#include "frituur.h"
#include "helling.h"
#include "klus.h"
#include "ligplaatsen.h"
#include "meevaren.h"
#include "samen.h"
#include "slepen.h"
#include "voordek.h"

namespace vletspel {

namespace {
constexpr double INSTAP = 3.0, INSTAP_ZWEM = 4.5, HOOG = 2.6;      // m tot de hartlijn van de boot, en hoogteverschil
constexpr double UIT_V = 0.8, UIT_HARD = 2.5;                      // m/s: zo rustig stap je over het boord; tot zo hard haal je de kant met een sprong, daarboven wordt het water
constexpr double VRIJ = 0.7, RAND_HOOG = 0.5;                      // m naast het boord waar je in het water springt, en hoe hoog je dan begint
constexpr double HALF_LANG = 2.3;                                  // m, de hartlijn waar je dichtbij moet staan
constexpr double DICHTBIJ = 9.0;                                   // m, zo ver kijken we naar rompen
}

/// Afstand tot de hartlijn van de eigen boot.
double VletSpel::Binnen::tot_boot() {
	const Vector3 f = vlet.get_boat_basis() * Vector3(1.0, 0.0, 0.0);
	const double l = maxf(1e-6, std::hypot(f.x, f.z)), fx = f.x / l, fz = f.z / l, rx = loper.x - vlet.pos.x, rz = loper.z - vlet.pos.z;
	const double t = clampf(rx * fx + rz * fz, -HALF_LANG, HALF_LANG);
	return std::hypot(rx - fx * t, rz - fz * t);
}

/// De droge plek naast de boot die het dichtst bij je zitplaats is.
bool VletSpel::Binnen::uitstap(double& x, double& z, double hoogstens) const {
	if (std::hypot(vlet.u, vlet.v) > hoogstens) return false;
	const Vector2 ik = mijn_zitplek();
	const Vector3 f = stand(beeld.boot).basis * Vector3(half_lang - half_breed, 0.0, 0.0);
	const Vector2 m(vlet.pos.x, vlet.pos.z), as(f.x, f.z);
	double beste = 1e9;
	bool naast = false;
	for (const double r : {1.6, 2.4, 3.2, 4.0}) {
		if (r > 3.5 && vast != 1) break;      // van een schouw die met de spiegel naar de steiger ligt
		for (int a = 0; a < 24; a++) {
			const Vector2 d(std::cos(a * GD_TAU / 24.0) * r, std::sin(a * GD_TAU / 24.0) * r), p = m + d;
			if (!kaart.droog(p.x, p.y)) continue;
			const bool vrij = d.distance_to(as * clampf(d.dot(as) / as.dot(as), -1.0, 1.0)) > half_breed + 0.2;      // niet op de boot zelf
			const double ver = p.distance_to(ik);
			if (naast ? !vrij || ver >= beste : !vrij && ver >= beste) continue;
			naast = vrij;
			beste = ver;
			x = p.x;
			z = p.y;
		}
		if (naast) return true;
	}
	return beste < 1e9;
}

/// Overboord springen, ook als de boot vaart. motor: de motorboot waar je in zit, -1 je eigen boot. Nee als er nergens open water naast ligt.
bool VletSpel::Binnen::spring_af(int motor) {
	if (motor < 0 && helling->droog()) return false;
	const Vector3 f = stand(beeld.boot).basis * Vector3(half_lang - half_breed, 0.0, 0.0);
	const Vorm romp = motor >= 0 ? motorboten[static_cast<size_t>(motor)].vorm() : Vorm{Vector2(vlet.pos.x - f.x, vlet.pos.z - f.z), Vector2(vlet.pos.x + f.x, vlet.pos.z + f.z), half_breed, true};
	const Vector2 ik = mijn_zitplek(), as = (romp.b - romp.a).normalized(), opzij(-as.y, as.x);
	const double lang = romp.a.distance_to(romp.b), hier_langs = clampf((ik - romp.a).dot(as), 0.0, lang), zij = (ik - romp.a).dot(opzij) < 0.0 ? -1.0 : 1.0;
	const auto vrij = [&](const Vector2& p) {
		if (!kaart.op(p.x, p.y).water || kaart.houdt_tegen(p.x, p.y)) return false;
		for (const Vorm& v : vormen) if (wedstrijd::afstand_lijnstuk(p, v.a, v.b) < v.r + 0.3) return false;
		for (int i = 0; i < static_cast<int>(motorboten.size()); i++) if (i != motor && motorboten[static_cast<size_t>(i)].tot(p.x, p.y) < 0.3) return false;
		return true;
	};
	for (const double langs : {0.0, -1.0, 1.0, -2.0, 2.0, 3.0}) {
		for (const double kant : {zij, -zij}) {
			const Vector2 rand = romp.a + as * clampf(hier_langs + langs, 0.0, lang), p = rand + opzij * (kant * (romp.r + VRIJ));
			if (!vrij(p)) continue;
			te_voet = true;
			aan_stuur = -1;
			overboord.stop();
			loper.spring_af(p.x, plas.water_y(env, p.x, p.y, env.sim_time) + RAND_HOOG, p.y, std::atan2(opzij.x * kant, -opzij.y * kant));
			lijf.volg(0.0, loper.stand());
			return true;
		}
	}
	return false;
}

bool VletSpel::Binnen::kan_in() {
	return te_voet && !mee->zit() && !helling->droog() && absf(loper.y - vlet.pos.y) < HOOG && tot_boot() < (loper.zwemt ? INSTAP_ZWEM : INSTAP);
}

void VletSpel::Binnen::in_uit() {
	if (aan_stuur >= 0) return uit_motorboot_stappen();
	if (mee->zit()) return mee->enter();
	if (helling->enter()) return;
	const int motor = kan_motorboot();
	if (const int nr = ligplaatsen->bij_boot(); nr >= 0) return ligplaatsen->stap_in(nr);
	if (loods->bij_boot()) return loods->stap_in();
	if (motor >= 0 && (!kan_in() || ligplaatsen->liever_motor(motor, tot_boot(), Vector2(vlet.pos.x, vlet.pos.z)))) return in_motorboot_stappen(motor);
	if (te_voet) {
		if (!kan_in() && mee->ga_zitten()) return;
		if (schip() && schip()->dek->aan_boord && !kan_in()) {
			meters.bericht = "Loop door de deur naar het stuurwiel";
			return;
		}
		if (!kan_in()) {
			meters.bericht = helling->droog() ? "Je boot staat op het droge" : "Hier is geen boot";
			return;
		}
		te_voet = false;
		begin_overboord(false, -1);
		invoer["sheet"] = 0.55;
		invoer["jib_sheet"] = 0.5;
		meters.bericht = "Aan boord";
		return;
	}
	double x = 0.0, z = 0.0;
	if (uitstap(x, z, UIT_HARD)) {
		const bool rustig = std::hypot(vlet.u, vlet.v) <= UIT_V;
		te_voet = true;
		loper.zet(kaart, x, z, std::atan2(x - vlet.pos.x, -(z - vlet.pos.z)), 0.0);
		lijf.volg(0.0, loper.stand());
		if (rustig) begin_overboord(true, -1);
		else overboord.stop();
		meters.bericht = vast != 0 ? "Je staat aan wal" : "Je boot ligt nog los!";
	} else if (spring_af(-1)) meters.bericht = vast != 0 ? "Je ligt in het water" : "Overboord! Je boot vaart zonder jou verder";
	else meters.bericht = "Hier kun je niet uitstappen";
}

/// Niemand aan boord van de vlet: roer los, schoten los.
void VletSpel::Binnen::laat_vlet_los() {
	for (const char* k : {"rudder", "player", "wrik", "roei", "crew_hike_z"}) invoer[k] = 0.0;
	invoer["sheet"] = invoer["jib_sheet"] = 1.0;
	invoer["free_helm"] = invoer["wrikstand"] = invoer["roeistand"] = false;
	vast_roer = NAN;
}

/// Een beeld te voet: de toetsen zijn voor de schipper.
void VletSpel::Binnen::loop(double dt, const Invoer& in) {
	meters.bericht.clear();
	laat_vlet_los();
	if (mee->zit()) return;
	if (helling->bezig()) return helling->bedien(in);
	if (Motorplek* const voor = in.gebruiken ? bij_lier() : nullptr) return samen->bij_lier(static_cast<int>(voor - motorboten.data()));
	const bool bami = frituur->bedien(dt, in);
	if (in.gebruiken && !bami && (voordek->anders() || klus->pak_op() || klus->raak_radio() || helling->gebruik())) return;      // de verfhoek eerst: de boot staat er vlak achter
	std::vector<Loper::Romp> rompen;
	const Vector3 f = vlet.get_boat_basis() * Vector3(half_lang - half_breed, 0.0, 0.0);
	rompen.push_back({vlet.pos.x - f.x, vlet.pos.z - f.z, vlet.pos.x + f.x, vlet.pos.z + f.z, half_breed});
	loods->romp(rompen);
	ligplaatsen->romp(rompen);
	for (const Motorplek& m : motorboten) {
		const Vorm v = m.vorm();
		if (!m.dek && !m.weg && m.tot(loper.x, loper.z) < DICHTBIJ) rompen.push_back({v.a.x, v.a.y, v.b.x, v.b.y, v.r});
	}
	for (const Vorm& v : vormen) {
		if (v.boot && std::hypot(v.a.x - loper.x, v.a.y - loper.z) < DICHTBIJ + v.r + v.a.distance_to(v.b)) rompen.push_back({v.a.x, v.a.y, v.b.x, v.b.y, v.r});
	}
	const auto water = [&](double x, double z) { return plas.water_y(env, x, z, env.sim_time); };
	Motorplek* const m = schip();
	const LoopInvoer stil{0.0, 0.0, in.lopen.kijk};      // eerst helemaal van boord
	const Dek* dek = m ? m->dek.get() : nullptr;
	const bool balkon = frituur->er && !(m && m->dek->aan_boord) && frituur->balkon.bij(loper.x, loper.z);
	if (balkon) dek = &frituur->balkon;
	helling->t.boven = balkon && frituur->boven();
	if (helling->t.boven) rompen.clear();      // die liggen beneden
	loper.stap(minf(dt, 0.05), overboord.bezig() && overboord.gaat_uit() ? stil : balkon ? frituur->balkon.langs(in.lopen, loper.x, loper.y, loper.z) : in.lopen, kaart, water, rompen, dek);
	helling->t.boven = false;
	if (m) m->dek->onthoud(loper.x, loper.y, loper.z, loper.zwemt);
	lijf.volg(dt, loper.stand());
	voordek->stap(dt, in.lopen.kijk, in.kies, in.vastmaken);
	voordek->verstel(in.strak, dt);
	voordek->handen(dt);
	const bool sluis = plas.op_route(loper.x);
	voeten.stap(loper, lijf, kaart, helling->er && helling->t.kade(helling->t.naar_terrein(loper.x, loper.z)));
	if (sluis && voeten.waarop != Ondergrond::GRAS && !loper.op_dek) voeten.waarop = sluisvloer(loper.x, loper.z);
	meters.stap = voeten.sterkte;
	meters.stap_op = static_cast<int>(voeten.waarop);
	if (in.vastmaken) {
		if (m && m->hut && m->dek->aan_boord) voordek->vastmaken() ? void() : wissel_bolder();
		else if (m && m->dek->aan_boord && !meters.dek_sleep.empty()) meters.bericht = slepen->wissel(static_cast<int>(m - motorboten.data()), false);
		else if (samen->wissel_ander()) return;
		else if (helling->droog()) meters.bericht = "Je boot staat op het droge";
		else if (tot_boot() < INSTAP + 1.0) wissel_vast();
		else meters.bericht = "Je boot is te ver weg";
	}
}

bool VletSpel::te_voet() const { return b->te_voet; }
Punt VletSpel::loper() const { return {b->loper.x, b->loper.y, b->loper.z}; }
double VletSpel::loper_koers() const { return b->loper.koers; }
double VletSpel::loper_vaart() const { return b->mee->zit() ? b->motorboten[static_cast<size_t>(b->mee->motor)].boot->vaart() : b->loper.vaart; }
double VletSpel::loper_oog() const { return b->mee->zit() ? b->mee->oog() : 1.15 - 0.6 * b->loper.zak(); }
const Lijf& VletSpel::lijf() const { return b->lijf; }
double VletSpel::vrij_zicht(const Punt& a, const Punt& b_) const {
	constexpr double STUK = 0.2, RUIM = 0.35;      // m
	const double dx = b_.x - a.x, dz = b_.z - a.z, ver = std::hypot(dx, dz);
	if (ver < 0.01) return 1.0;
	for (double d = STUK; d < ver + RUIM; d += STUK)
		if (b->frituur->muur(a.x + dx / ver * d, a.y + (b_.y - a.y) * minf(d / ver, 1.0), a.z + dz / ver * d)) return clampf((d - RUIM) / ver, 0.0, 1.0);
	return 1.0;
}
double VletSpel::grondhoogte(double x, double z) const {
	const Grond g = b->kaart.op(x, z);
	return g.water ? b->kaart.land(x, z) : g.hoogte;
}

}  // namespace vletspel
