// Sloepen: wanneer er een komt en weer gaat, wie er om ze heen vaart, en wat de rest van het spel van ze merkt. Zie sloepen.h.
#include "sloepen.h"

#include "botser.h"
#include "helling.h"
#include "meevaren.h"
#include "samen.h"
#include "slepen.h"
#include "sluisgast.h"
#include "voorkeuren.h"
#include "vrij.h"

namespace vletspel {

using wedstrijd::Vaartuig;

namespace {
constexpr double EERSTE[2] = {60.0, 180.0}, DAARNA[2] = {540.0, 1080.0};      // s tot de eerste komt, en tussen twee sloepen in
constexpr double BUITEN_BEELD = 220.0;                           // m van elke speler: dichterbij komt of gaat er geen
constexpr double KIJK = 0.1;                                     // s
constexpr double VAST = 240.0;                                   // s dat hij niet verder kan
constexpr double HALF_LANG = 2.75, HALF_BREED = 0.90;            // m, een vlet
constexpr double ROEPT = 30.0, HOORT = 45.0;                     // m: zo dichtbij roepen ze iets naar een boot met scouts, en zo ver versta je het
constexpr double ZWEMMER = 1.5;                                  // m ruimte om iemand in het water
}

bool VletSpel::Binnen::Sloepen::mag() const {
	if (!b.vrij->mag || !b.plas.route || b.film) return false;
	if (b.samen->doet_mee()) return !b.samen->race() && (!reken_ik() || wil(ANDERE_BOTEN) >= 1.0);
	return !b.bezig() && wil(ANDERE_BOTEN) >= 1.0;
}

std::shared_ptr<const SloepWeg> VletSpel::Binnen::Sloepen::weg(int rondje) {
	std::shared_ptr<const SloepWeg>& w = wegen[rondje];
	if (w) return w;
	std::vector<Vorm> bij;      // alleen wat langs de Rotte ligt; de rest van de lijn ligt vast
	for (const Vorm& v : b.vormen) if (b.plas.op_route(v.a.x)) bij.push_back(v);
	w = std::make_shared<SloepWeg>(sloep_weg(b.plas, rondje, [&](const Vector2& p) {
		double d = water(p);
		for (size_t i = 0; i < bij.size() && d > 0.0; i++) d = minf(d, wedstrijd::afstand_lijnstuk(p, bij[i].a, bij[i].b) - bij[i].r);
		return d;
	}));
	return w;
}

std::vector<Vector2> VletSpel::Binnen::Sloepen::spelers() const {
	std::vector<Vector2> uit{b.mijn_plek()};
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen) if (const auto p = b.samen->waar(a.id)) uit.push_back(*p);
	return uit;
}

double VletSpel::Binnen::Sloepen::tot_speler(const Vector2& p) const {
	double ver = 1e9;
	for (const Vector2& q : spelers()) ver = minf(ver, q.distance_to(p));
	return ver;
}

VletSpel::Binnen::Sloepen::Sloep& VletSpel::Binnen::Sloepen::zet(int rondje, double m) {
	Sloep s;
	s.nr = geweest = geweest % 255 + 1;
	s.weg = weg(rondje);
	s.rondje = rondje;
	s.m = m;
	while (s.sluis < 2 && m > s.weg->sluis[s.sluis].wacht - 10.0) s.sluis++;
	const Vector2 v = s.weg->langs(m);
	s.nu.plek = s.weg->op(m);
	s.nu.yaw = std::atan2(-getal(v.y), getal(v.x));
	s.nu.hoogte = b.plas.water_y(b.env, s.nu.plek.x, s.nu.plek.y, b.env.sim_time);
	s.vaart = vaart_hier(s);
	s.vorig = s.nu;
	s.praat.begin(static_cast<uint32_t>(s.nr) + zaad);
	lijst.push_back(std::move(s));
	return lijst.back();
}

void VletSpel::Binnen::Sloepen::verder(double dt) {
	if (!mag()) {
		lijst.clear();
		volgende = -1.0;
		return;
	}
	if (!reken_ik()) return neem();
	if (!geschud) {
		lot.seed(zaad ? zaad : std::random_device{}());
		geschud = true;
	}
	if (volgende < 0.0) volgende = lerpf(EERSTE[0], EERSTE[1], kans());
	std::erase_if(lijst, [&](const Sloep& s) {
		const double ver = tot_speler(s.nu.plek);
		return ver > BUITEN_BEELD && ((s.sluis >= 2 && s.m > s.weg->sluis[1].eruit + 150.0) || s.stil_t > VAST);
	});
	volgende = maxf(0.0, volgende - dt);
	if (volgende > 0.0 || lijst.size() >= MEEST) return;
	const std::shared_ptr<const SloepWeg> w = weg(mini(SLOEP_RONDJES - 1, static_cast<int>(kans() * SLOEP_RONDJES)));
	const int rondje = static_cast<int>(std::find(std::begin(wegen), std::end(wegen), w) - std::begin(wegen));
	// hij komt van de Rotte, of vaart al op de plas; nooit waar je hem ziet verschijnen
	const double rotte = w->sluis[0].wacht - lerpf(100.0, 400.0, kans()), plas = lerpf(w->sluis[0].eruit + 150.0, w->sluis[1].wacht - 200.0, kans());
	const bool van_plas = geweest == 0 && kans() < 0.6;
	for (const double m : {van_plas ? plas : rotte, van_plas ? rotte : plas, w->sluis[0].wacht - 700.0}) {
		const Vector2 p = w->op(m);
		if (tot_speler(p) < BUITEN_BEELD || in_de_weg(p, 60.0)) continue;
		zet(rondje, m);
		break;
	}
	volgende = lerpf(DAARNA[0], DAARNA[1], kans());
}

void VletSpel::Binnen::Sloepen::zoek_buren() {
	buren.clear();
	const auto boot = [&](const std::string& naam, const Vector2& p, const Vector2& v, double yaw, Vaartuig::Soort soort, bool voorrang) {
		Buur q{{naam, p, v, yaw, soort}, {}, {}, HALF_BREED, voorrang};
		q.a = p - q.v.boeg() * (HALF_LANG - HALF_BREED);
		q.b = p + q.v.boeg() * (HALF_LANG - HALF_BREED);
		buren.push_back(q);
	};
	if (!b.helling->droog()) {
		const Vector3 v = b.vlet.get_world_velocity();
		const bool erin = !b.te_voet && b.aan_stuur < 0, zeilt = getal(b.invoer["main_hoist"]) > 0.5 || getal(b.invoer["jib_hoist"]) > 0.5;
		boot("Jij", Vector2(b.vlet.pos.x, b.vlet.pos.z), Vector2(v.x, v.z), b.vlet.yaw, zeilt ? Vaartuig::ZEIL : Vaartuig::SPIER, erin && b.vast == 0);
	}
	for (size_t i = 0; i < b.motorboten.size(); i++) {
		const Motorplek& m = b.motorboten[i];
		if (m.weg) continue;
		const Vorm w = m.vorm();
		const Vector3 p = m.boot->plek(), v = m.boot->snelheid();
		const bool vaart = static_cast<int>(i) == b.aan_stuur || m.volgt || m.door || b.slepen->stuurt(static_cast<int>(i));
		buren.push_back({{m.naam, Vector2(p.x, p.z), Vector2(v.x, v.z), GD_PI * 0.5 - m.boot->koers(), Vaartuig::MOTOR, m.voor - m.achter + 2.0 * m.breed}, w.a, w.b, w.r, vaart});
	}
	for (const Vrij::Boot& a : b.vrij->boten) boot("rond", a.schipper.boot.plek(), a.schipper.boot.snelheid(), a.schipper.boot.yaw(), Vaartuig::ZEIL, true);
	if (b.gast->er()) {
		std::vector<Vector2> p;
		b.gast->punten(p);
		const Vector2 v = p[2] - p[0];
		boot("gast", p[1], b.gast->snelheid(), std::atan2(-getal(v.y), getal(v.x)), Vaartuig::SPIER, true);
	}
	if (b.samen->aan()) for (const Vaartuig& v : b.samen->vaartuigen()) boot(v.naam, v.plek, v.vaart, v.yaw, v.soort, true);
	const auto zwemmer = [&](const Vector2& p) { buren.push_back({{"zwemmer", p, Vector2(), 0.0, Vaartuig::SPIER, 1.0}, p, p, ZWEMMER, false}); };
	if (b.te_voet && b.loper.zwemt) zwemmer(Vector2(b.loper.x, b.loper.z));
	if (b.samen->aan()) for (const Samen::Ander& a : b.samen->anderen) if (a.er && a.nu.te_voet && (a.nu.loper.soort == LijfStand::ZWEM || a.nu.loper.soort == LijfStand::CRAWL_NR)) zwemmer(Vector2(a.nu.loper.x, a.nu.loper.z));
	for (const Sloep& s : lijst) {
		const Vector2 half = s.boeg() * ((LANG - BREED) * 0.5);
		buren.push_back({{"Sloep", s.nu.plek, s.boeg() * s.vaart, s.nu.yaw, Vaartuig::MOTOR, LANG}, s.nu.plek - half, s.nu.plek + half, BREED * 0.5, true, &s});
	}
}

void VletSpel::Binnen::Sloepen::stap() {
	if (lijst.empty()) return;
	kijk_t -= STAP;
	if (!reken_ik()) {
		for (Sloep& s : lijst) s.vorig = s.nu, volg(s);
		return;
	}
	const bool kijkt = kijk_t <= 0.0;
	if (kijkt) {
		kijk_t += KIJK;
		zoek_buren();
	}
	for (Sloep& s : lijst) {
		s.vorig = s.nu;
		if (kijkt) {
			schutten(s, KIJK);
			kijk(s);
		}
		vaar(s);
	}
}

/// Stoten hem opzij, dan drijft hij uit en stuurt hij terug naar zijn lijn. Tegen de wal of de deuren aan houdt het op.
void VletSpel::Binnen::Sloepen::hinder(Botser& bij) {
	static const boten::Romprand ROMP = boten::bolle_rand({{-3.20, -0.95}, {-3.25, 0.95}, {-1.0, 1.17}, {1.2, 1.12}, {2.5, 0.70}, {3.25, 0.12}, {3.25, -0.12}, {2.5, -0.70}, {1.2, -1.12}, {-1.0, -1.17}});
	for (Sloep& s : lijst) {
		boten::Lichaam l;
		l.rand = &ROMP;
		l.van = s.vorig.plek;
		l.naar = s.nu.plek;
		l.koers_van = -s.vorig.yaw;
		l.koers = -s.nu.yaw;
		l.vaart = s.boeg() * s.vaart + s.duw;
		l.draait = -s.draait;
		l.massa = {KG * 1.05, KG * 1.6, KG * LANG * LANG / 12.0 * 1.4};
		if (s.duw.length() > 0.03) bij.kant_bij(l);
		if (!reken_ik()) {      // zijn kant van de stoot rekent een ander uit
			bij.erbij(std::move(l));
			continue;
		}
		const int nr = s.nr;
		bij.erbij(std::move(l), [this, nr](const boten::Lichaam& q) {
			for (Sloep& a : lijst) {
				if (a.nr != nr) continue;
				a.nu.plek = a.nu.plek + q.d_plek;
				a.nu.yaw -= q.d_koers;
				a.draait -= q.d_draait;
				const double langs = q.d_vaart.dot(a.boeg());
				a.vaart += langs;
				a.duw = a.duw + q.d_vaart - a.boeg() * langs;
			}
		});
	}
}

void VletSpel::Binnen::Sloepen::punten(std::vector<Vector2>& uit) const {
	for (const Sloep& s : lijst) for (const double l : {-LANG * 0.5, 0.0, LANG * 0.5}) uit.push_back(s.nu.plek + s.boeg() * l);
}

void VletSpel::Binnen::Sloepen::vaartuigen(std::vector<Vaartuig>& uit) const {
	for (const Sloep& s : lijst) uit.push_back({"Sloep " + std::to_string(s.nr), s.nu.plek, s.boeg() * s.vaart, s.nu.yaw, Vaartuig::MOTOR, LANG});
}

bool VletSpel::Binnen::Sloepen::in_de_weg(const Vector2& p, double ver) const {
	return std::any_of(lijst.begin(), lijst.end(), [&](const Sloep& s) { return s.nu.plek.distance_to(p) < ver; });
}

/// Is er een boot met scouts vlakbij, dan roepen ze iets over zwemvesten. Alleen als een speler het kan horen.
void VletSpel::Binnen::Sloepen::praten(double dt) {
	if (reken_ik()) for (Sloep& s : lijst) {
		SloepPraat::Ziet z;
		if (tot_speler(s.nu.plek) < HOORT) {
			for (const Buur& q : buren) {
				if (q.zelf || q.v.plek.distance_to(s.nu.plek) > ROEPT) continue;
				if (q.v.lengte <= 1.0) z.zwemt = true;
				else z.scouts = z.scouts || q.voorrang || (q.v.naam == "Jij" && !b.te_voet && b.aan_stuur < 0);      // ook als je vlet vastligt, met jullie erin
			}
			z.sluis = s.fase != VAART;
		}
		s.praat.stap(dt, z, SloepBeeld::MENSEN);
	}
	for (size_t k = 0; k < lijst.size() && k < beeld.size(); k++) if (!lijst[k].praat.zegt().empty()) b.wolken.zeg(&beeld[k].mensen->wie[static_cast<size_t>(lijst[k].praat.wie())], beeld[k].mond(lijst[k].praat.wie()), lijst[k].praat.zegt(), HOORT);
}

/// Alle boten die de deuren van een sluis in de weg kunnen liggen.
void VletSpel::Binnen::sluis_boten(std::vector<Vector2>& boten, std::vector<Vector2>& romp) const {
	boten.push_back(Vector2(vlet.pos.x, vlet.pos.z));
	for (const Motorplek& m : motorboten) {
		if (m.weg) continue;
		boten.push_back(Vector2(m.boot->plek().x, m.boot->plek().z));
		if (boten::Wachtschip* w = m.boot->wachtschip()) romp = w->romprand();
		else if (m.hut) {      // een ander vaart hem
			const Vorm v = m.vorm();
			const Vector2 f = (v.b - v.a).normalized() * v.r;
			romp = {v.a - f, v.a, v.b, v.b + f};
		}
	}
	gast->punten(boten);
	sloepen->punten(boten);
	if (samen->aan()) for (const Vaartuig& v : samen->vaartuigen()) boten.push_back(v.plek);
}

}  // namespace vletspel
