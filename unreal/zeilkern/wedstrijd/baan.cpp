// Een parkoers uit data/courses/*.json lezen en nakijken.
#include "baan.h"

#include <cstdio>

namespace wedstrijd {

static constexpr double STEIGER_BREED = 1.8;

double afstand_lijnstuk(const Vector2& p, const Vector2& a, const Vector2& b) {
	const Vector2 ab = b - a;
	const double l2 = ab.length_squared();
	if (l2 < 1e-9) return p.distance_to(a);
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / l2, 0.0, 1.0));
}

std::string komma(double v, int cijfers) {
	char t[32];
	std::snprintf(t, sizeof t, "%.*f", cijfers, v);
	for (char* c = t; *c; c++)
		if (*c == '.') *c = ',';
	return t;
}

std::string tijd_tekst(double s) {
	const long d = std::lround(maxf(0.0, s) * 10.0);
	char t[32];
	std::snprintf(t, sizeof t, "%ld:%02ld,%ld", d / 600, d / 10 % 60, d % 10);
	return t;
}

static Vector2 lees_punt(const Variant& d, const Vector2& anker) {
	if (d.has("brg")) return anker + richting_van(deg_to_rad(getal(d["brg"]))) * getal(d.get("dist", 0.0));
	return anker + Vector2(getal(d.get("x", 0.0)), getal(d.get("z", 0.0)));
}

static Poort::Soort soort_van(const std::string& s) {
	return s == "start" ? Poort::START : s == "mark" ? Poort::BOEI : s == "finish" ? Poort::FINISH : s == "dock" ? Poort::AANLEG : s == "mob" ? Poort::DRENKELING : Poort::POORT;
}

static void lees_aanleg(Poort& p, const Variant& g, double wind_van) {
	const Vector2 rechts = rechts_van(p.richting);
	if (p.soort == Poort::DRENKELING) {
		p.straal = getal(g.get("radius", 2.0));
		p.breed = p.straal * 2.0;
		p.links = p.midden - rechts * p.straal;
		p.rechts = p.midden + rechts * p.straal;
		return;
	}
	p.aan_bakboord = tekst(g.get("side", "port")) != "starboard";
	p.normaal = p.aan_bakboord ? rechts : -rechts;
	p.breed = p.lengte = getal(g.get("length", 8.0));
	p.diepte = getal(g.get("depth", 3.0));
	p.links = p.midden - p.richting * p.lengte * 0.5;
	p.rechts = p.midden + p.richting * p.lengte * 0.5;
	p.max_hoek = getal(g.get("max_angle_deg", 25.0));
	p.beide_kanten = ja(g.get("bow_either_way", false));
	p.wacht = getal(g.get("hold_s", 3.0));
	p.wal = tekst(g.get("wal", ""));
	if (p.wal.empty()) {
		const double k = (-richting_van(wind_van)).dot(p.normaal);
		p.wal = k > 0.35 ? "hoger" : k < -0.35 ? "lager" : "langs";
	}
	p.heeft_steiger = ja(g.get("jetty", true));
	if (!p.heeft_steiger) return;
	const double l = getal(g.get("jetty_length", p.lengte + 10.0));
	const Vector2 m = p.midden - p.normaal * STEIGER_BREED * 0.5;
	p.steiger = {m - p.richting * l * 0.5, m + p.richting * l * 0.5, STEIGER_BREED * 0.5};
}

void Baan::mis(const std::string& wat) {
	fout = wat;
	fouten.push_back(wat);
}

double Baan::lengte() const {
	double som = 0.0;
	Vector2 van = start;
	for (const Poort& p : poorten) {
		som += van.distance_to(p.midden);
		van = p.midden;
	}
	return som;
}

Baan Baan::lees(const Variant& d, const Vector2& thuis, const LakeData* plas) {
	Baan b;
	b.id = tekst(d.get("id", ""));
	b.naam = tekst(d.get("name", ""));
	b.uitleg = tekst(d.get("description", ""));
	b.groep = static_cast<int>(geheel(d.get("tier", 0)));
	b.volgorde = static_cast<int>(geheel(d.get("order", 0)));
	b.limiet = getal(d.get("time_limit_s", 900.0));
	const Variant a = d.get("anchor", "start");
	const Vector2 anker = a.soort == Variant::BOEK ? Vector2(getal(a.get("x", 0.0)), getal(a.get("z", 0.0))) : tekst(a) == "start" ? thuis : Vector2();
	const Variant leeg = Variant::boek({});
	const Variant w = d.get("wind", leeg);
	static constexpr double BFT[] = {1.5, 2.5, 4.5, 6.2, 10.5, 12.3};
	b.wind_van = deg_to_rad(getal(w.get("from_deg", 225.0)));
	if (w.has("speed_ms")) b.wind = getal(w["speed_ms"]);
	else if (w.has("bft")) b.wind = BFT[clampi(geheel(w["bft"]), 1, 6) - 1];
	b.toeval = geheel(w.get("seed", 1337));
	const Variant st = d.get("start", leeg);
	b.start = lees_punt(st, anker);
	b.koers = deg_to_rad(getal(st.get("heading_deg", rad_to_deg(b.wind_van) + 90.0)));

	const Variant poorten = d.get("gates", Variant::lijst({}));
	Vector2 vorig = b.start;
	int geteld = 0;
	for (int64_t i = 0; i < poorten.size(); i++) {
		const Variant& g = poorten[i];
		Poort p;
		p.soort = soort_van(tekst(g.get("type", "gate")));
		if ((p.soort == Poort::START && i != 0) || (p.soort == Poort::FINISH && i != poorten.size() - 1)) b.mis("De start of de finish staat op de verkeerde plek");
		p.midden = lees_punt(g, anker);
		if (g.has("heading_deg")) {
			p.richting = richting_van(deg_to_rad(getal(g["heading_deg"])));
		} else {
			p.richting = p.midden - vorig;
			if (p.richting.length() < 0.5) p.richting = richting_van(b.koers);
			p.richting = p.richting.normalized();
		}
		p.breed = getal(g.get("width", p.soort == Poort::START ? 28.0 : 18.0));
		p.naam = tekst(g.get("label", ""));
		if (p.naam.empty()) {
			static const char* const namen[] = {"Startlijn", "", "Boei", "Finish", "Aanlegplek", "Drenkeling"};
			p.naam = p.soort == Poort::POORT ? "Poortje " + std::to_string(++geteld) : namen[p.soort];
		}
		if (p.soort == Poort::AANLEG || p.soort == Poort::DRENKELING) {
			lees_aanleg(p, g, b.wind_van);
			if (p.heeft_steiger) b.steigers.push_back(p.steiger);
		} else if (p.soort == Poort::BOEI) {
			p.bakboord = tekst(g.get("rounding", "port")) != "starboard";
			p.straal = getal(g.get("radius", 45.0));
			p.draai = getal(g.get("sweep_deg", 200.0));
		} else {
			p.links = p.midden - rechts_van(p.richting) * p.breed * 0.5;
			p.rechts = p.midden + rechts_van(p.richting) * p.breed * 0.5;
		}
		vorig = p.midden;
		b.poorten.push_back(p);
	}
	if (b.poorten.empty()) b.mis("Er staan nog geen boeien");
	for (const Variant& s : d.get("jetties", Variant::lijst({}))) {
		const Vector2 m = lees_punt(s, anker), r = richting_van(deg_to_rad(getal(s.get("heading_deg", 0.0))));
		const double l = getal(s.get("length", 20.0));
		b.steigers.push_back({m - r * l * 0.5, m + r * l * 0.5, getal(s.get("width", STEIGER_BREED)) * 0.5});
	}
	b.boei_straf = getal(d.get("penalties", leeg).get("buoy_hit_s", 5.0));
	const Variant ster = d.get("stars", leeg);
	b.drie = getal(ster.get("3", 0.0));
	b.twee = getal(ster.get("2", 0.0));
	b.een = getal(ster.get("1", b.limiet));
	if (b.drie <= 0.0 || b.drie > b.twee || b.twee > b.een) b.mis("De sterrentijden kloppen niet");
	if (plas) {
		if (plas->land_sdf(b.start.x, b.start.y) > -6.0) b.mis("De boot ligt op het land, of er vlak bij");
		for (const Poort& p : b.poorten) if (p.heeft_steiger && afstand_lijnstuk(b.start, p.steiger.a, p.steiger.b) < p.steiger.r + 4.0) b.mis("De boot ligt tegen een steiger");
		for (const Poort& p : b.poorten) {
			std::vector<Vector2> punten{p.links, p.rechts};
			if (p.soort == Poort::BOEI || p.soort == Poort::DRENKELING) punten = {p.midden};
			else if (p.soort == Poort::AANLEG) punten = {p.links + p.normaal * p.diepte, p.rechts + p.normaal * p.diepte, p.links, p.rechts};
			for (const Vector2& q : punten)
				if (const double s = plas->land_sdf(q.x, q.y); s > (p.soort == Poort::AANLEG ? -0.5 : 0.0)) b.mis(p.naam + " ligt op het land");
				else if (p.soort != Poort::AANLEG && s > -6.0) b.let_op.push_back(p.naam + " ligt erg dicht bij de kant");
		}
	}
	return b;
}

}  // namespace wedstrijd
