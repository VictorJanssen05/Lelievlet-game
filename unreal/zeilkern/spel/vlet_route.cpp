// Onderweg naar de Coolhaven (scripts/world/route/route_gids.gd): de sluis bedienen, zeggen wat er aankomt, en de mast plat onder een lage brug.
#include <cstdio>

#include "samen.h"

namespace vletspel {

namespace {
constexpr double BRUG_ZEG = 45.0, MAST_PLAT = 28.0;      // m tot de brug: dan zeggen we het, en dan gaat een kale mast omlaag
constexpr double STRIJKTIJD = 3.0, HOEK = 1.42;          // s, en rad achterover
constexpr double SCHARNIER = 0.75;                       // m boven de waterlijn, bij de mastvoet
constexpr double DEUR_BOVEN[2] = {2.15, 2.5};             // m boven de plas (route_sluizen.gd)
constexpr double HOOG = 2.5;                             // m: een lijn die hoger vastzit, zit aan de mast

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
	bool dicht = false;
	if (plas.op_route(vlet.pos.x)) {
		double ver = 0.0;
		const route::Brug* brug = plas.route->bruggen.bij(Vector2(vlet.pos.x, vlet.pos.z), BRUG_ZEG, ver);
		dicht = brug && ver < MAST_PLAT;
		if (brug && aan_stuur < 0 && !te_voet) {
			if (maxf(vlet.main_hoist, vlet.jib_hoist) > 0.05) meters.brug = "Lage brug, " + meter(brug->onder) + " hoog. Strijk je zeilen";
			else meters.brug = dicht ? "Mast plat. Wrik onder de brug door" : "Lage brug. De mast gaat zo plat";
		}
	}
	plat = move_toward(plat, dicht && maxf(vlet.main_hoist, vlet.jib_hoist) < 0.05 ? 1.0 : 0.0, dt / STRIJKTIJD);
	const Vector2 ik = mijn_plek();
	const int nr = plas.op_route(ik.x) ? plas.route->sluizen.knop_bij(ik) : -1;
	if (nr < 0) {
		if (knop) meters.bericht = "Ga eerst naar een sluis";
		return;
	}
	if (knop) {
		std::vector<Vector2> boten{Vector2(vlet.pos.x, vlet.pos.z)};
		for (const Motorplek& m : motorboten) if (!m.weg) boten.push_back(Vector2(m.boot->plek().x, m.boot->plek().z));
		meters.bericht = plas.route->sluizen.schut(ik, env.sim_time, boten);
		if (meters.bericht.empty()) samen->druk_sluis();
	}
	zeg_sluis(nr, ik);
}

void VletSpel::Binnen::zeg_sluis(int nr, const Vector2& ik) {
	using namespace route;
	const Sluizen& s = plas.route->sluizen;
	const int g = s.gebied(ik.x, ik.y), naar = s.stand[nr].kant;
	const double wacht = s.bezig(nr, env.sim_time);
	const bool in_kolk = g >= KOLK;
	std::string& zeg = meters.sluis;
	if (wacht <= 0.0) {
		meters.sluis_knop = true;
		if (in_kolk) zeg = "Maak je boot vast. Dan de sluis laten werken";
		else if (Sluizen::water_aan(nr, naar) == g) {
			zeg = "De sluis is open. Strijk je zeilen en vaar erin";
			meters.sluis_knop = false;
		} else zeg = "De sluis is dicht. Openen";
	} else if (wacht > Sluizen::VUL + Sluizen::OPEN) zeg = "De deuren gaan dicht. Blijf er weg";
	else if (wacht > Sluizen::OPEN) {
		const double om = PEIL[Sluizen::water_aan(nr, naar)] - PEIL[Sluizen::water_aan(nr, 1 - naar)];
		zeg = in_kolk ? "Het water gaat " + meter(absf(om)) + (om > 0.0 ? " omhoog" : " omlaag") : "Wacht op het groene licht";
	} else zeg = "De deuren gaan open";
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

void VletSpel::peilen(double uit[4]) const {
	uit[0] = route::PEIL[route::BOEZEM];
	uit[1] = route::PEIL[route::SCHIE];
	for (int nr = 0; nr < 2; nr++) uit[2 + nr] = b->plas.route ? b->plas.route->sluizen.kolk_peil(nr, b->beeld.tijd) : 0.0;
}

/// Waar de vier paar sluisdeuren en hun lampen nu staan; leeg waar geen sluis is.
const std::vector<SluisKant>& VletSpel::sluisdeuren() const {
	std::vector<SluisKant>& uit = b->deuren;
	if (!b->plas.route) return uit;
	const route::Sluizen& s = b->plas.route->sluizen;
	uit.resize(s.lijst.size() * 2);
	for (int i = 0; i < static_cast<int>(uit.size()); i++) {
		const int nr = i / 2, kant = i % 2;
		const double open = s.deur_open(nr, kant, b->beeld.tijd);
		route::Sluizen::Blad blad[2];
		s.bladen(nr, kant, open, blad);
		uit[i].sluis = nr;
		uit[i].groen = open >= 1.0;
		for (int k = 0; k < 2; k++) {
			const Vector2 d = blad[k].eind - blad[k].scharnier;
			uit[i].scharnier[k] = {blad[k].scharnier.x, 0.0, blad[k].scharnier.y};
			uit[i].draai[k] = -std::atan2(d.y, d.x);
			const route::Sluis& sl = s.lijst[nr];      // de lampen staan aan de buitenkant van de deur
			const Vector2 p = (kant == 0 ? sl.a - sl.r * 1.2 : sl.b + sl.r * 1.2) + sl.q * ((k == 0 ? -1.0 : 1.0) * (sl.half + 0.55));
			uit[i].lamp[k] = {p.x, DEUR_BOVEN[nr] + 2.5, p.y};
		}
	}
	return uit;
}

}  // namespace vletspel
