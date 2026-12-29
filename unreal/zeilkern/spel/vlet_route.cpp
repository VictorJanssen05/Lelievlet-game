// Onderweg naar de Coolhaven (scripts/world/route/route_gids.gd): de sluis bedienen, zeggen wat er aankomt, en de mast plat onder een lage brug.
#include <cstdio>

#include "samen.h"
#include "sluisgast.h"

namespace vletspel {

namespace {
constexpr double HAVEN = 140.0;         // m van het eind van de vaarweg: dan ben je in de Coolhaven
constexpr double BRUG_ZEG = 45.0, MAST_PLAT = 28.0, HUT_HOOG = 3.6;      // m tot de brug: dan zeggen we het, en dan gaat een kale mast omlaag; en zo hoog is de stuurhut van de Avontuur
constexpr double STRIJKTIJD = 3.0, HOEK = 1.42;          // s, en rad achterover
constexpr double SCHARNIER = 0.75;                       // m boven de waterlijn, bij de mastvoet
constexpr double HOOG = 2.5;                             // m: een lijn die hoger vastzit, zit aan de mast

constexpr double GELIJK = 0.05;      // m
std::string meter(double m) {
	char t[16];
	std::snprintf(t, sizeof t, "%.1f m", m);
	for (char& c : t) if (c == '.') c = ',';
	return t;
}
}

/// Waar je nu bent: te voet, in een motorboot of in je eigen boot.
Vector2 VletSpel::Binnen::mijn_plek() const {
	if (te_voet) return Vector2(loper.x, loper.z);
	const Vector3 p = aan_stuur >= 0 ? motorboten[aan_stuur].boot->plek() : vlet.pos;
	return Vector2(p.x, p.z);
}

/// Een beeld onderweg. knop: er is op de knop van de sluis gedrukt.
void VletSpel::Binnen::gids(double dt, bool knop) {
	meters.sluis.clear();
	meters.brug.clear();
	meters.sluis_knop = false;
	meters.wil_tip = 0;
	meters.sluis_water = meters.sluis_deur = 0.0;
	klankstand.sluis.water = klankstand.sluis.deur = klankstand.sluis.lek = 0.0;
	bool dicht = false;
	if (plas.op_route(vlet.pos.x)) {
		double ver = 0.0;
		const route::Brug* brug = plas.route->bruggen.bij(Vector2(vlet.pos.x, vlet.pos.z), BRUG_ZEG, ver);
		dicht = brug && ver < MAST_PLAT;
		brug_door = brug && (brug_door || dicht);
		if (brug && aan_stuur < 0 && !te_voet && vast == 0) {
			if (maxf(vlet.main_hoist, vlet.jib_hoist) > 0.05) meters.brug = "Lage brug, " + meter(brug->onder) + " hoog. Strijk je zeilen";
			else if (dicht) meters.brug = "Mast plat. Wrik onder de brug door";
			else if (!brug_door) meters.brug = "Lage brug. De mast gaat zo plat";
		}
	}
	plat = move_toward(plat, dicht && maxf(vlet.main_hoist, vlet.jib_hoist) < 0.05 ? 1.0 : 0.0, dt / STRIJKTIJD);
	const Vector2 ik = mijn_plek();
	const boten::Wachtschip* schip = aan_stuur >= 0 ? motorboten[aan_stuur].boot->wachtschip() : nullptr;
	if (schip && !te_voet && plas.op_route(ik.x)) {      // zijn mast gaat vanzelf plat, bij een brug en met de stuurhut; de stuurhut doe je zelf
		double ver = 0.0;
		const route::Brug* brug = plas.route->bruggen.bij(ik, BRUG_ZEG + 12.0, ver);
		if (brug && brug->onder < HUT_HOOG && schip->hut < 0.5) meters.brug = "Lage brug, " + meter(brug->onder) + " hoog. Stuurhut omlaag";
	}
	const int nr = plas.op_route(ik.x) ? plas.route->sluizen.knop_bij(ik) : -1;
	volg_tocht(ik);
	leg_planken(ik);
	volg_sluis(nr, ik);
	if (nr < 0) {
		if (knop) meters.bericht = "Ga eerst naar een sluis";
		return;
	}
	if (knop && te_voet && kaart.plank_op(loper.x, loper.z)) meters.bericht = "Loop eerst van de sluisdeur af";
	else if (const std::string wie = knop ? samen->op_plank() : ""; !wie.empty()) meters.bericht = wie + " staat nog op de sluisdeur";
	else if (knop) {
		std::vector<Vector2> boten{Vector2(vlet.pos.x, vlet.pos.z)}, romp;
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
		if (samen->aan()) for (const wedstrijd::Vaartuig& v : samen->vaartuigen()) boten.push_back(v.plek);
		meters.bericht = plas.route->sluizen.schut(ik, env.sim_time, boten, romp);
		if (meters.bericht.empty()) samen->druk_sluis();
	}
	zeg_sluis(nr, ik);
	hoor_sluis(nr, ik);
}

/// Zegt dat je in de Coolhaven bent, en daarna dat je weer terug bent op de plas.
void VletSpel::Binnen::volg_tocht(const Vector2& ik) {
	if (!plas.route || plas.route->lijn.empty()) return;
	const bool sprong = ik.distance_to(tocht.was) > 30.0, haven = ik.distance_to(plas.route->lijn.back()) < HAVEN;
	tocht.was = ik;
	if (sprong) tocht.coolhaven = haven ? Tocht::BEGONNEN : Tocht::ELDERS;
	else if (haven && tocht.coolhaven == Tocht::ELDERS) {
		tocht.coolhaven = Tocht::GEWEEST;
		meters.bericht = "Je bent in de Coolhaven. Goed gevaren!";
	} else if (!haven && tocht.coolhaven == Tocht::BEGONNEN) tocht.coolhaven = Tocht::ELDERS;
	else if (tocht.coolhaven == Tocht::GEWEEST && !plas.op_route(ik.x)) {
		tocht.coolhaven = Tocht::ELDERS;
		meters.bericht = "Terug op de Kralingse Plas. Je bent heen en weer naar de Coolhaven geweest!";
	}
}

/// Onthoudt door welke deuren je de kolk in kwam: zo weten we of je nog moet schutten of er al uit mag.
void VletSpel::Binnen::volg_sluis(int nr, const Vector2& ik) {
	using namespace route;
	if (nr < 0) {
		schutting = Schutting();
		return;
	}
	const Sluizen& s = plas.route->sluizen;
	if (s.gebied(ik.x, ik.y) >= KOLK) {
		if (schutting.nr == nr) return;
		schutting.van = s.bezig(nr, env.sim_time) > 0.0 ? 1 - s.stand[nr].kant : s.stand[nr].kant;
		schutting.nr = nr;
		schutting.erdoor = false;
	} else if (schutting.nr >= 0) {
		schutting.erdoor = Sluizen::water_aan(nr, 1 - schutting.van) == s.gebied(ik.x, ik.y);
		schutting.nr = -1;
	}
}

void VletSpel::Binnen::zeg_sluis(int nr, const Vector2& ik) {
	using namespace route;
	const Sluizen& s = plas.route->sluizen;
	const int g = s.gebied(ik.x, ik.y), naar = s.stand[nr].kant;
	const double wacht = s.bezig(nr, env.sim_time);
	const bool in_kolk = g >= KOLK, mijn_vlet = aan_stuur < 0 && !te_voet;
	std::string& zeg = meters.sluis;
	const boten::Wachtschip* schip_nu = aan_stuur >= 0 ? motorboten[aan_stuur].boot->wachtschip() : nullptr;      // de Avontuur gaat net als je vlet om de bolders
	const bool ligt_vast = schip_nu ? schip_nu->vast || schip_nu->trossen.aantal_vast() > 0 : vast != 0;
	const bool los = in_kolk && (mijn_vlet || schip_nu) && !ligt_vast;
	if (schip_nu) meters.kan_vast = los ? 1 : 0;
	if (mijn_vlet && !schouw && !in_kolk) {      // voor je de sluis in gaat hangen de stootwillen buiten, erna haal je ze weer binnen
		if (schutting.erdoor) meters.wil_tip = stoot == 1 ? -1 : 0;
		else if (stoot != 1 && maxf(vlet.main_hoist, vlet.jib_hoist) < 0.05) meters.wil_tip = 1;
	}
	if (wacht <= 0.0) {
		meters.sluis_knop = true;
		if (in_kolk) {
			if (naar != schutting.van) {
				zeg = te_voet ? "De deuren zijn open" : ligt_vast ? "Groen licht. Maak los en vaar eruit" : "Groen licht. Vaar eruit";
				meters.sluis_knop = te_voet;
			} else zeg = los ? "Maak je boot eerst vast. Dan de sluis laten werken" : "Laat de sluis werken";
		}
		else if (Sluizen::water_aan(nr, naar) == g) {
			const bool zeil = maxf(vlet.main_hoist, vlet.jib_hoist) > 0.05;
			zeg = schutting.erdoor ? "Goed zo, je bent door de sluis" : te_voet ? "De sluis is open" : mijn_vlet && zeil ? "De sluis is open. Strijk je zeilen" : mijn_vlet ? "De sluis is open. Wrik naar binnen" : "De sluis is open. Vaar naar binnen";
			meters.sluis_knop = false;
		} else zeg = "De sluis is dicht. Openen";
	} else if (wacht > Sluizen::VUL + Sluizen::OPEN) zeg = "De deuren gaan dicht. Blijf er weg";
	else if (wacht > Sluizen::OPEN) {
		const double om = PEIL[Sluizen::water_aan(nr, naar)] - PEIL[Sluizen::water_aan(nr, 1 - naar)];
		const double nog = absf(PEIL[Sluizen::water_aan(nr, naar)] - s.kolk_peil(nr, env.sim_time));
		zeg = !in_kolk ? "Wacht op het groene licht" : los ? "Het water woelt. Maak je boot vast" : nog < GELIJK ? "Het water staat gelijk. Zo gaan de deuren open" : "Het water gaat nog " + meter(nog) + (om > 0.0 ? " omhoog" : " omlaag");
	} else zeg = in_kolk && mijn_vlet ? "Rood en groen: maak je klaar. De deuren gaan open" : "Rood en groen: maak je klaar";
}

Stand3 VletSpel::Binnen::mast_stand(double plat_, double mast_x) const {
	const Vector3 s(mast_x, SCHARNIER, 0.0);
	return Stand3{draai_z(smoothstep(0.0, 1.0, plat_) * HOEK), s} * Stand3{Basis(), s * -1.0};
}

/// De mast met zijn vaantje aan het scharnier bij de mastvoet. Lijnen naar boven in de mast zijn weg zolang hij ligt.
void VletSpel::Binnen::maak_mast(Beeld& uit) const {
	const Stand3 mast = mast_stand(plat, vlet.mast_x_local);
	uit.deel[MAST] = houding(mast);
	uit.deel[VAAN] = houding(mast * Stand3{draai_y(vaan_hoek), vaan});
	uit.deel[STAGEN] = houding(Stand3());
	uit.deel[STAGEN].zichtbaar = plat <= 0.0;
	if (plat <= 0.0) return;
	for (Houding& l : uit.leuvers) l.zichtbaar = false;
	for (size_t i = 0; i < lijnen.size(); i++) {
		const Lijn& l = lijnen[i];
		if ((l.van == 0 && l.a.y > HOOG) || (l.naar == 0 && l.b.y > HOOG)) uit.lijnen[i].zichtbaar = false;
	}
}

OeverPlaat VletSpel::oeverplaat() const {
	OeverPlaat uit;
	if (!b->plas.route) return uit;
	const route::Vaarroute& r = *b->plas.route;
	uit.x0 = r.x0;
	uit.z0 = r.z0;
	uit.breed = static_cast<int>((route::BRUG_OOST - r.x0) / uit.cel);
	uit.hoog = static_cast<int>(r.nz * r.cel / uit.cel);
	uit.punten.reserve(static_cast<size_t>(uit.breed) * static_cast<size_t>(uit.hoog));
	for (int j = 0; j < uit.hoog; j++)
		for (int i = 0; i < uit.breed; i++) uit.punten.push_back(static_cast<uint8_t>(clampf(b->plas.land_sdf(uit.x0 + (i + 0.5) * uit.cel, uit.z0 + (j + 0.5) * uit.cel) / 64.0 + 0.5, 0.0, 1.0) * 255.0));
	return uit;
}

}  // namespace vletspel
