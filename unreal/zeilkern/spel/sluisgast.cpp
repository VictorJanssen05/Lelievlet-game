// De vlet die met je mee de sluis in gaat: waar hij wacht, langs welke lijn hij vaart en wanneer hij stopt.
#include "botser.h"
#include "sluisgast.h"

#include <algorithm>

#include "eigen.h"
#include "samen.h"
#include "sloepen.h"
#include "voorkeuren.h"
#include "vrij.h"

namespace vletspel {

static constexpr double HALF_LANG = 2.75, HALF_BREED = 0.90;      // m, een vlet als hindernis
static constexpr double ZIE = 200.0, WEG = 230.0;                 // m van de sluis: dan ligt hij klaar, en dan mag hij weg
static constexpr double SPRONG = 30.0, DICHTBIJ = 70.0, UIT_BEELD = 80.0;      // m: zo ver verspring je alleen als je ergens anders begint; dichterbij zou je hem zien verschijnen
static constexpr double HARD = 1.1, TREK = 0.25, REM = 0.45;      // m/s, en m/s2
static constexpr double DRAAI = 0.32, KIJK = 3.0;                 // rad/s, en zo ver vooruit stuurt hij (m)
static constexpr double RUIM = 2.0, STOP = 5.5;                   // m tot de hartlijn van een andere boot, en zo ver vooruit kijkt hij
static constexpr double DEUR = 6.5, DIEP = 30.0;                  // m van de deuren waar hij stilligt, en verder vaart hij de kolk niet in
static constexpr double WRIK = 3.4, WRIK_ROER = 0.55;             // rad/s, en hoe ver het roer uitslaat
static constexpr double KLAAR = 30.0;                              // m voorbij de deuren: dan haalt hij zijn stootwillen binnen
static constexpr double BRUG = 28.0;                               // m tot een lage brug: dan gaat de mast plat
static constexpr double GEDULD = 5.0, IN_DEUR = 6.4, ACHTERUIT = 0.55;      // s stil tussen de deuren, m van zijn midden tot voorbij de deuren, m/s
static constexpr double RUST = 3.0;                               // s nadat de deuren open zijn

/// Wachtplaats en vaarlijn aan een kant van een sluis, in m langs en dwars van de sluis (deur a is 0).
struct Kant {
	std::vector<Vector2> erin;       // van de wachtplaats naar de deur; van het eerste naar het tweede punt wijst de boeg als hij wacht
	std::vector<Vector2> eruit;      // van de deur naar buiten; daarna volgt hij de vaarweg
	double wal;                      // de steiger ligt aan stuurboord (1) of bakboord (-1)
};
static const Kant KANTEN[2][2] = {
	{{{{-19.0, 2.5}, {-16.0, 2.5}, {-10.0, 0.9}, {-5.0, 0.0}}, {{-4.0, -0.6}, {-9.0, -3.0}, {-20.0, -6.0}, {-45.0, -9.0}, {-70.0, -11.0}, {-88.0, -4.0}}, -1.0},
		{{{55.4, 5.9}, {52.5, 4.7}, {49.0, 2.2}, {42.5, 0.5}, {31.5, 0.0}}, {{31.5, 0.0}, {42.5, 0.4}, {49.0, 1.6}, {58.5, 3.8}, {73.5, 6.0}, {93.5, 10.0}, {123.5, 13.0}, {188.5, 16.0}}, 1.0}},
	{{{{-36.0, -10.85}, {-32.5, -10.0}, {-27.0, -7.6}, {-18.0, -3.0}, {-10.0, -0.5}, {-5.0, 0.0}}, {{-8.0, 0.0}, {-20.0, 2.0}, {-50.0, 0.0}, {-90.0, -9.0}}, 1.0},
		{{{133.0, 12.7}, {129.0, 12.5}, {121.0, 10.4}, {110.0, 5.2}, {102.0, 1.2}, {94.0, 0.0}}, {{97.0, 0.0}, {110.0, 2.0}, {140.0, 3.0}, {165.0, 4.5}, {180.0, 5.5}, {192.0, 5.0}}, 1.0}}};

Vector2 VletSpel::Binnen::SluisGast::plek(const Vector2& ld) const { return sluis().a + sluis().r * ld.x + sluis().q * ld.y; }

bool VletSpel::Binnen::SluisGast::open(int kant) const {
	const route::Sluizen& s = b.plas.route->sluizen;
	return s.stand[nr].kant == kant && s.bezig(nr, b.env.sim_time - RUST) <= 0.0;
}

/// Is er in het stuk van ver meter vanaf p in richting r geen andere boot?
bool VletSpel::Binnen::SluisGast::vrij_voor(const Vector2& p, const Vector2& r, double ver) const {
	const auto bezet = [&](const Vector2& a, const Vector2& c, double breed) {
		for (double l = 0.0; l <= ver; l += 0.5) {
			const Vector2 q = p + r * l, d = c - a;
			const double t = clampf((q - a).dot(d) / maxf(d.dot(d), 1e-6), 0.0, 1.0);
			if (q.distance_to(a + d * t) < RUIM + breed - HALF_BREED) return true;
		}
		return false;
	};
	const Vector3 x = b.vlet.get_boat_basis().kolom(0);
	const Vector2 m(b.vlet.pos.x, b.vlet.pos.z), half = Vector2(x.x, x.z) * (HALF_LANG - HALF_BREED);
	if (bezet(m - half, m + half, HALF_BREED)) return false;
	for (const Motorplek& boot : b.motorboten) {
		if (boot.weg) continue;
		const Vorm v = boot.vorm();
		if (bezet(v.a, v.b, v.r)) return false;
	}
	for (const Sloepen::Sloep& s : b.sloepen->lijst) {
		const double half = (Sloepen::LANG - Sloepen::BREED) * 0.5;
		if (bezet(s.nu.plek - s.boeg() * half, s.nu.plek + s.boeg() * half, Sloepen::BREED * 0.5)) return false;
	}
	return true;
}

void VletSpel::Binnen::SluisGast::erbij(int sluis_nr, int kant) {
	nr = sluis_nr;
	van = kant;
	const std::vector<Vector2>& erin = KANTEN[nr][van].erin;
	const Vector2 p = plek(erin[0]), r = plek(erin[1]) - p;
	const double yaw = std::atan2(-getal(r.y), getal(r.x));
	vloot = b.vrij->vrije_boot();
	doet = WACHT;
	muur = KANTEN[nr][van].wal;
	spullen = std::make_shared<Uiterlijk>(b.eigen->romp, b.eigen->huid);
	spullen->stoot = 1;
	vaart = wrik = plat = wacht_t = 0.0;
	nu = BootStand();
	nu.plek = p;
	nu.yaw = yaw;
	nu.hoogte = b.plas.peil(p.x, p.y, b.env.sim_time) + LIG_Y;
	vorig = nu;
}

void VletSpel::Binnen::SluisGast::verder() {
	const Vector2 ik = b.mijn_plek();
	const bool sprong = ik.distance_to(laatst) > SPRONG;
	laatst = ik;
	const bool vol = b.aan_stuur >= 0 && b.motorboten[b.aan_stuur].sleutel == "avontuur";      // naast dat schip past er niemand in de kolk
	if (vol || !b.vrij->mag || !b.plas.route || b.bezig() || b.samen->doet_mee() || b.film || wil(ANDERE_BOTEN) < 1.0) {
		vloot = -1;
		geweest = false;
		return;
	}
	if (vloot == b.boot_nr) {      // jij vaart nu in deze boot
		vloot = -1;
		vloot = b.vrij->vrije_boot();
	}
	const route::Sluizen& s = b.plas.route->sluizen;
	int bij = -1;
	double ver = 1e9;
	for (int i = 0; i < static_cast<int>(s.lijst.size()); i++) {
		const double d = ik.distance_to((s.lijst[i].a + s.lijst[i].b) * 0.5);
		if (d < ver) ver = d, bij = i;
	}
	if (er() && doet == ERUIT && nu.plek.distance_to((sluis().a + sluis().b) * 0.5) > ZIE && nu.plek.distance_to(ik) > UIT_BEELD) vloot = -1;      // hij is verder gevaren; geweest blijft staan
	if (sprong || (er() && nu.plek.distance_to(ik) > WEG && (ver > WEG || bij != nr)) || (!er() && ver > WEG)) {
		vloot = -1;
		geweest = false;
	}
	if (er() || geweest || bij < 0 || ver > ZIE || s.in_kolk(ik)) return;
	const route::Sluis& l = s.lijst[bij];
	const int kant = (ik - (l.a + l.b) * 0.5).dot(l.r) < 0.0 ? 0 : 1;
	const Vector2 e = KANTEN[bij][kant].erin[0], wacht = l.a + l.r * e.x + l.q * e.y;
	geweest = true;
	if (sprong ? wacht.distance_to(ik) > 9.0 : wacht.distance_to(ik) > DICHTBIJ) erbij(bij, kant);
}

/// Waar in de kolk hij gaat liggen: zo ver mogelijk naar voren, waar nog plek is. Is er geen plek, dan blijft hij wachten.
bool VletSpel::Binnen::SluisGast::kies_plek() {
	const route::Sluis& s = sluis();
	const double begin = van == 0 ? 0.0 : s.lang, op = van == 0 ? 1.0 : -1.0, naast = s.half - 0.98;
	for (double ver = minf(s.lang - DEUR, DIEP); ver >= DEUR; ver -= 3.0) {
		for (const double zij : {-1.0, 1.0}) {
			const Vector2 bij = plek({begin + op * (ver - HALF_LANG - 1.0), zij * naast});
			if (!vrij_voor(bij, s.r * op, 2.0 * HALF_LANG + 2.0)) continue;
			// en is de weg erheen vrij?
			if (!vrij_voor(plek({begin - op * 2.0, zij * naast * 0.6}), s.r * op, ver)) continue;
			muur = -zij * op;      // q wijst naar bakboord als hij langs r vaart
			pad = {nu.plek};
			const std::vector<Vector2>& erin = KANTEN[nr][van].erin;
			for (size_t i = 1; i < erin.size(); i++) pad.push_back(plek(erin[i]));
			const double schuin = minf(9.0, ver - 4.0);
			pad.push_back(plek({begin + op * 2.0, 0.0}));
			pad.push_back(plek({begin + op * schuin, zij * naast}));
			pad.push_back(plek({begin + op * ver, zij * naast}));
			deel = 1;
			return true;
		}
	}
	return false;
}

/// De lijn naar buiten, en dan de vaarweg op, van de sluis af.
void VletSpel::Binnen::SluisGast::vaar_uit() {
	const std::vector<Vector2>& eruit = KANTEN[nr][1 - van].eruit;
	const route::Sluis& s = sluis();
	const double naar = van == 0 ? s.lang : 0.0, op = van == 0 ? 1.0 : -1.0;
	const double zij = signf((nu.plek - s.a).dot(s.q));      // schuin van de muur af: anders zwaait zijn hek ertegenaan
	pad = {nu.plek, plek({naar + op * 0.5, zij * minf(0.45, s.half - 1.8)})};
	for (const Vector2& p : eruit) pad.push_back(plek(p));
	const Vector2 midden = (s.a + s.b) * 0.5;
	const double al = pad.back().distance_to(midden);
	std::vector<Vector2> verder;
	for (const Vector2& p : b.plas.route->lijn) if ((p - midden).dot(s.r) * op > al && p.distance_to(midden) < 1500.0) verder.push_back(p);
	std::sort(verder.begin(), verder.end(), [&](const Vector2& p, const Vector2& q) { return p.distance_to(midden) < q.distance_to(midden); });
	pad.insert(pad.end(), verder.begin(), verder.end());
	deel = 1;
}

void VletSpel::Binnen::SluisGast::volg_pad() {
	double doel = 0.0;
	if (deel < pad.size()) {
		const Vector2 van_hier = pad[deel - 1], d = pad[deel] - van_hier;
		const double lang = maxf(d.length(), 0.01), t = clampf((nu.plek - van_hier).dot(d / lang), 0.0, lang);
		Vector2 naar = van_hier + d / lang * (t + KIJK);      // op het laatste stuk recht vooruit, langs de muur
		if (t + KIJK > lang && deel + 1 < pad.size()) {
			const Vector2 n = pad[deel + 1] - pad[deel];
			naar = pad[deel] + n / maxf(n.length(), 0.01) * (t + KIJK - lang);
		}
		const double rest = lang - t, moet = std::atan2(-getal(naar.y - nu.plek.y), getal(naar.x - nu.plek.x)), mis = wrapf(moet - nu.yaw, -GD_PI, GD_PI);
		const bool laatst_ = deel + 1 == pad.size();
		nu.yaw += clampf(mis * 1.5, -DRAAI, DRAAI) * minf(1.0, vaart / 0.35) * STAP;
		doel = HARD * clampf(1.2 - absf(mis), 0.3, 1.0);
		if (laatst_) doel = minf(doel, std::sqrt(2.0 * TREK * maxf(rest - 0.05, 0.0)));
		if (!vrij_voor(nu.plek + boeg() * HALF_LANG, boeg(), STOP)) doel = 0.0;
		if (rest < (laatst_ ? 0.12 : 0.3)) deel++;
	}
	vaart = move_toward(vaart, doel, (doel < vaart ? REM : TREK) * STAP);
	nu.plek = nu.plek + boeg() * (vaart * STAP);
}

/// Achteruit langs dezelfde lijn terug naar de wachtplaats: tussen de deuren kan de sluis niet dicht.
void VletSpel::Binnen::SluisGast::ga_terug() {
	const Vector2 d = nu.plek - pad[deel - 1];
	const double rest = d.length(), mis = rest > 0.3 ? wrapf(std::atan2(-getal(d.y), getal(d.x)) - nu.yaw, -GD_PI, GD_PI) : 0.0;
	nu.yaw += clampf(mis * 1.5, -DRAAI, DRAAI) * minf(1.0, vaart / 0.35) * STAP;
	double doel = ACHTERUIT * clampf(1.2 - absf(mis), 0.3, 1.0);
	if (deel == 1) doel = minf(doel, std::sqrt(2.0 * TREK * maxf(rest - 0.05, 0.0)));
	if (!vrij_voor(nu.plek - boeg() * HALF_LANG, boeg() * -1.0, STOP)) doel = 0.0;
	vaart = move_toward(vaart, doel, (doel < vaart ? REM : TREK) * STAP);
	nu.plek = nu.plek - boeg() * (vaart * STAP);
	if (rest > (deel == 1 ? 0.12 : 0.4)) return;
	if (deel > 1) deel--;
	else doet = WACHT;
}

void VletSpel::Binnen::SluisGast::stap() {
	if (!er()) return;
	vorig = nu;
	const double t = b.env.sim_time;
	if (doet == WACHT) {
		wacht_t -= STAP;
		if (wacht_t <= 0.0) {
			wacht_t = 0.5;
			if (open(van) && kies_plek()) doet = ERIN;
		}
	} else if (doet == LIGT && open(1 - van)) {
		vaar_uit();
		doet = ERUIT;
	}
	// iemand drukte op de knop voor hij door de deuren was: ervoor blijven tot ze weer open zijn
	const int kant = doet == ERIN ? van : 1 - van;
	const double tot = ((kant == 0 ? sluis().a : sluis().b) - nu.plek).dot(sluis().r) * (van == 0 ? 1.0 : -1.0);
	if ((doet == ERIN || doet == ERUIT) && tot > DEUR - 0.8 && tot < DEUR + 1.2 && !open(kant)) vaart = move_toward(vaart, 0.0, 2.0 * REM * STAP);
	else if (doet == ERIN || doet == ERUIT) volg_pad();
	else if (doet == TERUG) ga_terug();
	klem_t = doet == ERIN && vaart < 0.05 && absf(tot) < IN_DEUR ? klem_t + STAP : 0.0;
	if (klem_t > GEDULD) doet = TERUG, deel = maxi(deel, 1);
	if (doet == ERIN && deel >= pad.size()) doet = LIGT;
	if (doet == ERUIT && tot < -KLAAR) spullen->stoot = 2;
	if (doet == WACHT || doet == LIGT) vaart = 0.0;
	double brug = 0.0;
	plat = move_toward(plat, b.plas.route->bruggen.bij(nu.plek, BRUG, brug) ? 1.0 : 0.0, STAP / 3.0);      // onder een lage brug gaat de mast plat
	wrik = std::fmod(wrik + WRIK * STAP, GD_TAU);
	nu.roer = lerpf(nu.roer, vaart > 0.05 ? std::sin(wrik) * WRIK_ROER : 0.0, 0.1);
	nu.helling = 0.02 * std::sin(t * 1.3) + (vaart > 0.05 ? 0.012 * std::sin(wrik) : 0.0);
	nu.duik = 0.006 * std::sin(t * 1.7 + 1.0);
	nu.wind = 1.0;
	nu.hoogte = b.plas.peil(nu.plek.x, nu.plek.y, t) + LIG_Y + 0.012 * std::sin(t * 1.1);
}

void VletSpel::Binnen::SluisGast::punten(std::vector<Vector2>& uit) const {
	if (!er()) return;
	for (const double l : {-HALF_LANG, 0.0, HALF_LANG}) uit.push_back(nu.plek + boeg() * l);
}

void VletSpel::Binnen::SluisGast::hinder(Botser& bij) const {
	if (!er()) return;
	boten::Lichaam l;
	l.rand = &bij.zeilromp(false);
	l.van = vorig.plek;
	l.naar = nu.plek;
	l.koers_van = -vorig.yaw;
	l.koers = -nu.yaw;
	l.vaart = boeg() * vaart;
	bij.erbij(std::move(l));
}

void VletSpel::Binnen::SluisGast::maak(AndereBoot& uit, double t, double dt) const {
	const Tuig& tuig = b.tuigen[0];
	uit.vloot = vloot;
	uit.naam.clear();
	uit.bemand = true;
	uit.uiterlijk = spullen;
	uit.scouts = 3;
	BootStand s = meng(vorig, nu, t);
	s.giek = -(uit.wrikker ? uit.wrikker->giek_opzij() : 0.0);
	b.maak_ander(uit, s, tuig, {{0.0, 0.0}, plat});
	uit.wrikt = doet == ERIN || doet == ERUIT;
	uit.wrik = vaart > 0.05 ? 0.6 : 0.0;
	b.stuur_ander(uit, s.roer, dt);
	uit.sleeplijn.clear();
	if (doet == LIGT) b.kolk_lijnen(uit.sleeplijn, stand(uit.boot), tuig);
	if (doet != WACHT) return;
	const Vector2 v(std::cos(s.yaw), -std::sin(s.yaw)), dwars = Vector2(-v.y, v.x) * muur;      // naar de wal toe
	const Basis om = draai_y(s.yaw).inverse();
	const Vector3 hier(s.plek.x, s.hoogte, s.plek.y);
	for (const Vector3& oog : {tuig.boeg, tuig.hek_oog}) {
		const Vector2 rand = s.plek + v * (oog.x + (oog.x > 0.0 ? -1.2 : 1.2)) + dwars * 1.15;
		const Vector3 wal(rand.x, s.hoogte + 0.45, rand.y);
		maak_lijn(uit.sleeplijn, oog, om * (wal - hier), 0.008);
	}
}

}  // namespace vletspel
