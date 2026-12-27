// Waar de oefenpontons liggen, en hoe een oefening daar een les wordt (scripts/world/harderhaven/pontons.gd en ponton_oefening.gd).
#include "pontons.h"

namespace lessen {

static constexpr double RAND = 0.3;      // m, straal van de stootrand
static constexpr double VRIJ = 13.0;     // m water om elke boei heen

const Ponton Pontons::LIJST[AANTAL] = {
	{"ponton_groot", "het grote ponton", -131.7, -422.4, 17.4, 5.8, 0.62, {-0.6, 5.47, 0.0}},
	{"ponton_banden", "het bandenponton", -406.9, -304.6, 11.8, 5.7, 0.56, {-2.7, 5.31, 0.9}},
	{"ponton_klein", "het kleine ponton", -26.7, -134.4, 8.6, 2.9, 0.5, {-1.075, 5.85, 0.0}},
};

/// Een plek uit de oefening, met de boeien in spiegelbeeld of dichterbij.
static Vector2 boei(const Variant& t, const Vector2& pas) { return Vector2(getal(t["naar"][0]) * pas.x, getal(t["naar"][1]) * pas.y); }
static Vector2 de_wind_in(double van) { return Vector2(std::sin(van), -std::cos(van)); }

Vector2 Pontons::langs(double van) {
	const Vector2 op = de_wind_in(van);
	return Vector2(-op.y, op.x);
}

double Pontons::yaw(double van) {
	const Vector2 l = langs(van);
	return std::atan2(-l.y, getal(l.x));
}

bool Pontons::zet_wind(double van) {
	if (van == wind) return false;
	wind = van;
	vormen.clear();
	const Vector2 l = langs(van), op = de_wind_in(van);
	for (const Ponton& d : LIJST) {
		const Vector2 p = d.plek(), x = l * (d.lang * 0.5 - RAND), y = op * (d.breed * 0.5 - RAND), hart = l * ((d.lang - d.breed) * 0.5);
		vormen.push_back({p - hart, p + hart, d.breed * 0.5});
		for (const double s : {-1.0, 1.0}) {      // rechte randen, anders is hij aan de hoeken rond
			vormen.push_back({p - x + y * s, p + x + y * s, RAND});
			vormen.push_back({p - y + x * s, p + y + x * s, RAND});
		}
	}
	return true;
}

int Pontons::welke(const Vector2& p, double bereik) {
	int uit = -1;
	for (int i = 0; i < AANTAL; i++) {
		const double ver = p.distance_to(LIJST[i].plek());
		if (ver >= bereik) continue;
		bereik = ver;
		uit = i;
	}
	return uit;
}

Variant als_les(const Variant& o, const Leerlijn& lijn, int n, int nr, const Vector2& pas) {
	const Variant& w = lijn.niveau(n);
	Variant h = Variant::boek({}), taken = Variant::lijst({});
	for (const Variant& bron : {w["hulp"], o.get("hulp", Variant::boek({})).get(std::to_string(n).c_str())})
		if (bron.soort == Variant::BOEK)
			for (const auto& [k, v] : *bron.bk) h[k.c_str()] = v;
	const Ponton& p = Pontons::LIJST[nr];
	for (const Variant& bron : o["opdrachten"]) {
		Variant t = bron.duplicate();
		if (tekst(t["soort"]) == "aanleg") {      // langs de hele lange kant
			t["bij"] = Variant::lijst({0.0, p.breed * (tekst(t["wal"]) == "hoger" ? -0.5 : 0.5)});
			t["lengte"] = p.lang;
		} else if (t.has("naar")) {
			const Vector2 q = boei(t, pas);
			t["naar"] = Variant::lijst({getal(q.x), getal(q.y)});
		}
		taken.append(t);
	}
	return Variant::boek({{"id", "ponton-" + tekst(o["id"])}, {"titel", tekst(o["naam"]) + " bij " + p.naam}, {"niveau", n}, {"tips", w["tips"]}, {"hulp", h}, {"opdrachten", taken}});
}

double ruimte(const Variant& o, const Oefenveld& veld, const std::function<double(const Vector2&)>& vrij, const Vector2& pas) {
	double uit = GD_INF;
	for (const Variant& t : o["opdrachten"])
		if (t.has("naar")) uit = minf(uit, vrij(veld.naar_wereld(boei(t, pas))));
	return uit;
}

Vector2 passend(const Variant& o, const Oefenveld& veld, const std::function<double(const Vector2&)>& vrij) {
	Vector2 beste(1.0, 1.0);
	double ruimst = -GD_INF;
	for (const double f : {1.0, 0.85, 0.7}) {
		for (const double s : {1.0, -1.0}) {
			const Vector2 pas(f * s, f);
			const double nu = ruimte(o, veld, vrij, pas);
			if (nu >= getal(o.get("ruim", VRIJ))) return pas;
			if (nu <= ruimst) continue;
			ruimst = nu;
			beste = pas;
		}
	}
	return beste;
}

}  // namespace lessen
