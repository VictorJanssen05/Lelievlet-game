// Wat je ziet en hoort van een sluis die werkt: deuren, schuiven en lampen, water dat door de schuiven spuit, lekkende deuren en natte muren.
// Het schutten zelf staat in route/sluizen.cpp, de knop en de tekst in vlet_route.cpp.
#include "vlet_binnen.h"
#include "voorkeuren.h"

namespace vletspel {

namespace {
constexpr double STEIGER_R = 0.45, KADE_BREED[2] = {1.95, 2.85}, KOP = 7.6;      // m: een muur is smaller dan een steiger; de kades van de Bergsluis (gereedschap/sluis/maat.py) en de brede koppen bij de deuren (bergkade.py)
constexpr double OP_KADE = 0.4, PUNT = 0.12;              // m: zover telt de loopplank door op de kade, en voorbij de punt waar de deuren elkaar raken
constexpr double MAST_ZICHT = 250.0, MAST_ARM = 0.72, MAST_HOOG[2] = {5.42, 6.02};      // m: zover zie je ze branden; het kapje hangt zover naar de kolk en zo hoog boven de kade
constexpr double PLANK_HALF = 0.28, PLANK_HOOG = 0.10;    // m: halve breedte van de loopplank en zijn hoogte boven de deur (gereedschap/sluis/deuren.py)
constexpr double DEUR_BOVEN[2] = {2.15, 2.5};             // m boven de plas (gereedschap/sluis/maat.py)
// Per sluis (m): van het scharnier tot het vaste punt op de kade, langs en dwars, en hoe ver van het scharnier de stang aan het blad zit.
// Kralingseverlaat: het achterste punt van de cilinder (luchtfoto; CILINDER in gereedschap/sluis/kade.py). Bergsluis: waar de stang uit de witte kast komt (KAST in bergkade.py).
constexpr double KAST_LANGS[2] = {2.2, 1.05}, KAST_AF[2] = {2.0, 0.80}, STANG_UIT[2] = {1.0, 0.50};
constexpr double STANG_NAAST = 0.33, STANG_HOOG = 0.16;      // m: naast de loopplank, en boven de kade
constexpr double SEIN[2] = {2.6, 1.2};      // m van de deuren aan de Boezem tot het sein: bij het Kralingseverlaat staat de cilinder ervoor (lampen in kade.py)
constexpr double DROOGT = 0.012;                          // m/s: zo snel zakt de natte rand op de muur achter het water aan
constexpr double ZIE = 160.0, ZIE_LEK = 70.0, HOOR = 45.0; // m
constexpr int EERSTE = Schroefwater::BOEGEN - 2;          // twee banen van het schroefwater zijn van de schuiven
const SchroefSoort SCHUIFSTRAAL{"schuif", 0.55, 0.45, 0.6, 1000.0, 1.0, 5.0, 0.3};
}  // namespace

void VletSpel::peilen(double uit[4]) const {
	uit[0] = route::PEIL[route::BOEZEM];
	uit[1] = route::PEIL[route::SCHIE];
	for (int nr = 0; nr < 2; nr++) uit[2 + nr] = b->plas.route ? b->plas.route->sluizen.kolk_peil(nr, b->beeld.tijd) : 0.0;
}

/// Op elk deurblad ligt een loopplank: zijn de deuren dicht, dan loop je zo naar de overkant.
void VletSpel::Binnen::leg_planken(const Vector2& ik) {
	kaart.planken.clear();
	if (!plas.op_route(ik.x)) return;
	const route::Sluizen& s = plas.route->sluizen;
	const int nr = s.knop_bij(ik);
	if (nr < 0) return;
	for (int kant = 0; kant < 2; kant++) {
		const double open = s.deur_open(nr, kant, env.sim_time);
		route::Sluizen::Blad blad[2];
		s.bladen(nr, kant, open, blad);
		for (const route::Sluizen::Blad& b : blad) {
			const double lang = b.scharnier.distance_to(b.eind);
			const Vector2 r = (b.eind - b.scharnier) / lang, m = b.scharnier + r * ((lang - OP_KADE + PUNT) * 0.5);
			kaart.planken.push_back({{m.x, m.y, r.x, r.y, (lang + OP_KADE + PUNT) * 0.5, PLANK_HALF, DEUR_BOVEN[nr] + PLANK_HOOG}, open <= 0.0});
		}
	}
}

/// Waar je op loopt langs de route: hout op een steiger of de loopplank van een deur, steen op de kades, en verder gras.
Ondergrond VletSpel::Binnen::sluisvloer(double x, double z) const {
	const Vector2 p(x, z);
	if (kaart.plank_op(x, z)) return Ondergrond::HOUT;
	for (const Vorm& v : vormen) {
		const Vector2 ab = v.b - v.a;
		const double l2 = ab.dot(ab);
		if (!v.boot && v.r > STEIGER_R && l2 > 1.0 && p.distance_to(v.a + ab * clampf((p - v.a).dot(ab) / l2, 0.0, 1.0)) < v.r) return Ondergrond::HOUT;
	}
	const route::Sluizen& s = plas.route->sluizen;
	const route::Sluis& sl = s.lijst[1];
	const double langs = (p - sl.a).dot(sl.r), opzij = (p - sl.a).dot(sl.q);
	const bool kop = langs < (opzij < 0.0 ? 3.0 : 5.5) || langs > sl.lang - (opzij < 0.0 ? 1.0 : 3.0);
	return x < -Loopkaart::RAND && absf(opzij) > (kop ? KOP : sl.half + KADE_BREED[opzij > 0.0]) ? Ondergrond::GRAS : Ondergrond::STEEN;
}

/// Dezelfde plekken als masten() in gereedschap/sluis/kade.py en MASTEN in bergkade.py.
std::vector<SluisMast> VletSpel::sluismasten() const {
	std::vector<SluisMast> uit;
	const Vector2 ik = b->mijn_plek();
	if (!b->plas.op_route(ik.x)) return uit;
	const route::Sluizen& s = b->plas.route->sluizen;
	for (int nr = 0; nr < 2; nr++) {
		const route::Sluis& sl = s.lijst[nr];
		const double langs = (ik - sl.a).dot(sl.r);
		if (std::hypot(langs - clampf(langs, 0.0, sl.lang), (ik - sl.a).dot(sl.q)) > MAST_ZICHT) continue;
		const auto mast = [&](double l, double d) {      // de arm wijst naar de kolk
			const double kap = d - signf(d) * MAST_ARM;
			const Vector2 p = sl.a + sl.r * l + sl.q * kap;
			uit.push_back({{p.x, route::Sluizen::KADE[nr] + MAST_HOOG[nr], p.y}, -std::atan2(sl.q.y, zeil::getal(sl.q.x))});
		};
		if (nr == 0) {
			mast(1.5, -(sl.half + 1.5));
			mast(sl.lang - 1.6, -(sl.half + 1.5));
			mast(sl.lang * 0.55, sl.half + 4.3);
		} else {
			for (const Vector2& p : {Vector2(4.5, -4.6), Vector2(84.0, -4.6), Vector2(15.5, 5.55), Vector2(78.5, 5.55)}) mast(p.x, p.y);
		}
	}
	return uit;
}

/// Waar de vier paar sluisdeuren, hun schuiven en hun lampen nu staan; leeg waar geen sluis is.
const std::vector<SluisKant>& VletSpel::sluisdeuren() const {
	std::vector<SluisKant>& uit = b->deuren;
	if (!b->plas.route) return uit;
	const route::Sluizen& s = b->plas.route->sluizen;
	const double t = b->beeld.tijd;
	uit.resize(s.lijst.size() * 2);
	for (int i = 0; i < static_cast<int>(uit.size()); i++) {
		const int nr = i / 2, kant = i % 2, naar = s.stand[nr].kant;
		const double open = s.deur_open(nr, kant, t), buiten = route::PEIL[route::Sluizen::water_aan(nr, kant)];
		const double was = route::PEIL[route::Sluizen::water_aan(nr, 1 - naar)];
		route::Sluizen::Blad blad[2];
		s.bladen(nr, kant, open, blad);
		SluisKant& u = uit[i];
		u.sluis = nr;
		u.groen = open >= 1.0;
		u.klaar = !u.groen && kant == naar && open > 0.0;
		u.kolk = s.kolk_peil(nr, t);
		u.nat = maxf(u.kolk, was - DROOGT * (t - s.stand[nr].toen));
		u.schuif = s.schuif_open(nr, kant, t);
		u.verval = open > 0.0 ? 0.0 : s.verval(nr, kant, t);
		u.water = minf(u.kolk, buiten);
		const bool buiten_hoog = buiten >= route::PEIL[route::Sluizen::water_aan(nr, 1 - kant)];
		u.buiten = buiten;
		u.hoog = buiten_hoog ? buiten : u.kolk;
		u.laag = buiten_hoog ? u.kolk : buiten;
		for (int k = 0; k < 2; k++) {
			const Vector2 d = blad[k].eind - blad[k].scharnier;
			u.scharnier[k] = {blad[k].scharnier.x, 0.0, blad[k].scharnier.y};
			u.draai[k] = -std::atan2(d.y, d.x);
			route::Sluizen::Blad toe[2];      // de planken zitten in het model aan de kant van +z en horen aan het hoge water
			s.bladen(nr, kant, 0.0, toe);
			const Vector2 r = toe[k].eind - toe[k].scharnier, w = s.omlaag(nr);
			u.spiegel[k] = -r.y * w.x + r.x * w.y > 0.0;
			const Vector2 bl = d.normalized(), hoog = s.omlaag(nr) * -1.0, op = Vector2(-bl.y, bl.x) * (Vector2(-r.y, r.x).dot(hoog) < 0.0 ? -1.0 : 1.0);
			const Vector2 vast = blad[k].scharnier + bl * STANG_UIT[nr] + op * STANG_NAAST;
			const Vector2 kast = blad[k].scharnier + hoog * KAST_LANGS[nr] + s.lijst[nr].q * ((k == 0 ? -1.0 : 1.0) * KAST_AF[nr]), naar_kast = kast - vast;
			u.stangen = true;
			u.stang[k] = {vast.x, route::Sluizen::KADE[nr] + STANG_HOOG, vast.y};
			u.stang_draai[k] = -std::atan2(naar_kast.y, naar_kast.x);
			u.cilinders = nr == 0;
			u.cilinder[k] = {kast.x, route::Sluizen::KADE[nr] + STANG_HOOG, kast.y};
			const route::Sluis& sl = s.lijst[nr];      // de lampen staan aan de buitenkant van de deur
			const Vector2 p = (kant == 0 ? sl.a - sl.r * SEIN[nr] : sl.b + sl.r * 1.2) + sl.q * ((k == 0 ? -1.0 : 1.0) * (sl.half + 0.55));
			u.lamp[k] = {p.x, DEUR_BOVEN[nr] + 2.5, p.y};
		}
	}
	return uit;
}

/// Hoe hard je het water en de deuren hoort, 0..1.
void VletSpel::Binnen::hoor_sluis(int nr, const Vector2& ik) {
	const route::Sluizen& s = plas.route->sluizen;
	const route::Sluis& sl = s.lijst[nr];
	const double t = env.sim_time;
	const int naar = s.stand[nr].kant;
	const auto dichtbij = [&](int kant) { return 1.0 - smoothstep(4.0, HOOR, ik.distance_to(kant == 0 ? sl.a : sl.b)); };
	meters.sluis_water = std::sqrt(s.straal(nr, t)) * dichtbij(naar);
	SluisKlank& k = klankstand.sluis;
	const auto plek = [&](int kant) {
		const Vector2 p = kant == 0 ? sl.a : sl.b;
		return Punt{p.x, s.peil(p.x, p.y, t) + 0.5, p.y};
	};
	k.water = meters.sluis_water;
	k.water_plek = plek(naar);
	for (int kant = 0; kant < 2; kant++) {
		const double open = s.deur_open(nr, kant, t);
		const double lek = open > 0.0 ? 0.0 : std::sqrt(minf(s.verval(nr, kant, t) / 1.35, 1.0)) * dichtbij(kant);
		if (lek > k.lek) {
			k.lek = lek;
			k.lek_plek = plek(kant);
		}
		if (open > 0.0 && open < 1.0) meters.sluis_deur = maxf(meters.sluis_deur, dichtbij(kant) * smoothstep(0.0, 0.06, minf(open, 1.0 - open)));
		if (meters.sluis_deur > k.deur) {
			k.deur = meters.sluis_deur;
			k.deur_plek = plek(kant);
		}
	}
}

/// Elk beeld: het witte water achter de schuiven, en druppels uit de naden van dichte deuren.
void VletSpel::Binnen::woel_sluis(const Vector3& oog, bool spat, double dt) {
	if (!plas.route || dt <= 0.0) return;
	const route::Sluizen& s = plas.route->sluizen;
	const double t = beeld.tijd;
	const auto water = [&](double x, double z) { return plas.water_y(env, x, z, t); };
	for (int nr = 0; nr < static_cast<int>(s.lijst.size()); nr++) {
		const route::Sluis& sl = s.lijst[nr];
		if (Vector2(oog.x, oog.z).distance_to((sl.a + sl.b) * 0.5) > ZIE) continue;
		const Vector2 weg = s.omlaag(nr);
		route::Sluizen::Blad blad[2];
		const int naar = s.stand[nr].kant;
		s.bladen(nr, naar, 0.0, blad);
		const double hard = s.straal(nr, t), snel = 0.4 * std::sqrt(2.0 * 9.81 * s.verval(nr, naar, t));
		for (int k = 0; k < 2; k++) {
			const Vector2 p = (blad[k].scharnier + blad[k].eind) * 0.5 + weg * 0.5;
			Straal q;
			q.x = p.x;
			q.z = p.y;
			q.vx = weg.x * snel;
			q.vz = weg.y * snel;
			q.wit = q.glad = std::sqrt(hard);
			schroef.volg(EERSTE + k, SCHUIFSTRAAL, q, dt);
			if (spat && hard > 0.0 && Vector2(oog.x, oog.z).distance_to(p) < ZIE_LEK) spetters.borrel(k, Vector3(p.x, 0.0, p.y), weg, std::sqrt(hard), water, dt);
		}
		if (!spat) continue;
		for (int kant = 0; kant < 2; kant++) {
			const double val = s.verval(nr, kant, t);
			if (s.deur_open(nr, kant, t) > 0.0 || val < 0.05 || Vector2(oog.x, oog.z).distance_to(kant == 0 ? sl.a : sl.b) > ZIE_LEK) continue;
			s.bladen(nr, kant, 0.0, blad);
			const double laag = minf(s.kolk_peil(nr, t), route::PEIL[route::Sluizen::water_aan(nr, kant)]);
			// de naad in het midden lekt het meest, bij de muren een beetje
			spetters.lek(0, Vector3(blad[0].eind.x, laag, blad[0].eind.y), weg, val, 34.0, water, dt);
			for (int k = 0; k < 2; k++) spetters.lek(1 + k, Vector3(blad[k].scharnier.x, laag, blad[k].scharnier.y) + Vector3(weg.x, 0.0, weg.y) * 0.1, weg, val, 9.0, water, dt);
		}
	}
}

}  // namespace vletspel
