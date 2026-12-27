// Zoeken waar een wedstrijdbaan past en de boeien neerleggen (scripts/gameplay/wedstrijd_baan.gd).
#include "race_baan.h"

namespace wedstrijd {

static constexpr double LIJN = 50.0, VRIJ = 25.0, KRUISRUIMTE = 40.0;      // m
static constexpr int HOEKEN = 6;
using Punten = std::vector<Vector2>;

static bool vrij(const LakeData& plas, const Bezet& bezet, const Punten& punten) {
	for (const Vector2& p : punten)
		if (plas.land_sdf(p.x, p.y) > -VRIJ || bezet(p)) return false;
	return true;
}

static Poort lijn(Poort::Soort soort, const Vector2& p, const Vector2& op, const std::string& naam, double breed = LIJN) {
	Poort g;
	g.soort = soort;
	g.naam = naam;
	g.midden = p;
	g.richting = op;
	g.breed = breed;
	g.links = p - rechts_van(op) * breed * 0.5;
	g.rechts = p + rechts_van(op) * breed * 0.5;
	return g;
}
static Poort boei(const Vector2& p, const std::string& naam, double straal = 20.0, double draai = 70.0) {
	Poort g;
	g.soort = Poort::BOEI;
	g.naam = naam;
	g.midden = g.links = g.rechts = p;
	g.straal = straal;
	g.draai = draai;
	return g;
}
/// Na de loefboei eerst even opzij, dan kom je de boten die nog kruisen niet tegen.
static Vector2 ontwijk(const Vector2& loef, const Vector2& op, double rak) { return loef - rechts_van(op) * clampf(rak * 0.25, 30.0, 60.0) - op * 6.0; }
static Vector2 gijp(const Vector2& s, const Vector2& op, double rak) { return s + op * rak * 0.5 - rechts_van(op) * rak * 0.5; }

/// Overal waar water nodig is.
static Punten plekken(RaceSoort soort, const Vector2& s, const Vector2& op, double rak) {
	const Vector2 dwars = rechts_van(op), onder = s - op * (ACHTER_LIJN + 30.0);
	Punten uit{s + dwars * LIJN * 0.5, s - dwars * LIJN * 0.5, onder, onder + dwars * 20.0, onder - dwars * 20.0};
	for (int i = 0; i <= 10; i++) uit.push_back(s + op * rak * (i / 10.0));
	if (soort == DRIEHOEK) {
		const Vector2 g = gijp(s, op, rak);
		for (const Vector2& p : {g, (g + s) * 0.5, (g + s + op * rak) * 0.5, s + op * rak + dwars * 40.0}) uit.push_back(p);
	} else {
		uit.push_back(ontwijk(s + op * rak, op, rak));
	}
	return uit;
}

static std::vector<Poort> poorten(RaceSoort soort, const Vector2& s, const Vector2& op, double rak) {
	const Vector2 loef = s + op * rak;
	std::vector<Poort> uit{lijn(Poort::START, s, op, "Startlijn")};
	if (soort == DRIEHOEK) {
		uit.push_back(boei(loef, "Loefboei"));
		uit.push_back(boei(gijp(s, op, rak), "Gijpboei"));
		uit.push_back(boei(s + op * 25.0, "Lijboei"));
		uit.push_back(lijn(Poort::FINISH, loef + rechts_van(op) * 20.0, op, "Finish", 40.0));
		return uit;
	}
	for (const char* ronde : {"ronde 1", "ronde 2"}) {
		uit.push_back(boei(loef, std::string("Loefboei, ") + ronde));
		uit.push_back(boei(ontwijk(loef, op, rak), std::string("Ontwijkboei, ") + ronde));
		uit.push_back(uit.size() < 4 ? lijn(Poort::POORT, s, -op, "Lijpoort") : lijn(Poort::FINISH, s, -op, "Finish"));
	}
	return uit;
}

/// Zes hoeken rond m, met overal vrij water ertussen; leeg als het hier te krap is.
static Punten zeshoek(const LakeData& plas, const Bezet& bezet, const Vector2& m, const Vector2& op_wind, double ver) {
	Punten uit;
	for (int i = 0; i < HOEKEN; i++) {
		const double a = -GD_TAU * i / HOEKEN;
		const Vector2 d(std::cos(a), std::sin(a));
		double r = 0.0;
		while (r < ver && vrij(plas, bezet, {m + d * (r + 20.0)})) r += 20.0;
		if (r < 80.0) return {};
		uit.push_back(m + d * (r - 10.0));
	}
	for (size_t i = 0; i < uit.size(); i++) {
		const Vector2 p = uit[i], q = uit[(i + 1) % uit.size()], langs = (q - p).normalized(), opzij = rechts_van(langs) * KRUISRUIMTE;
		const bool kruisen = langs.dot(op_wind) > std::cos(deg_to_rad(50.0));
		for (int k = 1; k < 20; k++) {
			const Vector2 c = p + (q - p) * (k / 20.0);
			if (!vrij(plas, bezet, kruisen ? Punten{c, c + opzij, c - opzij} : Punten{c})) return {};
		}
	}
	return uit;
}

static double lengte(const Punten& p) {
	double l = 0.0;
	for (size_t i = 0; i < p.size(); i++) l += p[i].distance_to(p[(i + 1) % p.size()]);
	return l;
}

/// Het rondje over de plas: start op het rak waar de wind het meest van opzij komt.
static bool rondje(Baan& b, const LakeData& plas, const Bezet& bezet) {
	const Vector2 op_wind = richting_van(b.wind_van);
	Punten beste;
	for (const double ver : {300.0, 220.0, 160.0}) {
		for (int mx = -300; mx <= 300; mx += 100)
			for (int mz = -300; mz <= 300; mz += 100) {
				const Punten h = zeshoek(plas, bezet, Vector2(mx, mz), op_wind, ver);
				if (lengte(h) > lengte(beste)) beste = h;
			}
		if (!beste.empty()) break;
	}
	if (beste.empty()) return false;
	const size_t n = beste.size();
	size_t rak = 0;
	double dwarst = 1e9;
	for (size_t i = 0; i < n; i++) {
		const Vector2 d = beste[(i + 1) % n] - beste[i];
		const double s = absf(d.normalized().dot(op_wind));
		if (s < dwarst && d.length() > 110.0) {
			dwarst = s;
			rak = i;
		}
	}
	const Vector2 a = beste[rak], c = beste[(rak + 1) % n], op = (c - a).normalized(), midden = (a + c) * 0.5;
	b.poorten = {lijn(Poort::START, midden, op, "Startlijn", 36.0)};
	for (size_t i = 0; i < n; i++) b.poorten.push_back(boei(beste[(rak + 1 + i) % n], "Boei " + std::to_string(i + 1), 35.0, 40.0));
	b.poorten.push_back(lijn(Poort::FINISH, midden, op, "Finish", 36.0));
	return true;
}

/// De langste baan die past, zo dicht mogelijk bij huis: de lijn dwars op de wind, de loefboei recht bovenwinds.
static bool kruisbaan(Baan& b, RaceSoort soort, const LakeData& plas, const Bezet& bezet, const Vector2& thuis) {
	const Vector2 op = richting_van(b.wind_van);
	for (const double rak : {160.0, 120.0, 80.0})
		for (int r = 0; r < 1300; r += 60) {
			const int stukken = std::max(1, r / 30);
			for (int k = 0; k < stukken; k++) {
				const double a = GD_TAU * k / stukken;
				const Vector2 s = thuis + Vector2(std::cos(a), std::sin(a)) * r;
				if (!vrij(plas, bezet, plekken(soort, s, op, rak))) continue;
				b.poorten = poorten(soort, s, op, rak);
				return true;
			}
		}
	return false;
}

Baan race_baan(RaceSoort soort, const LakeData& plas, const Bezet& bezet, const Vector2& thuis, double wind_van) {
	static const struct { const char *id, *naam, *uitleg; } NAMEN[RACES] = {
			{"R-UPDOWN", "Up-and-down", "Kruis naar de loefboei en vaar voor de wind terug naar de lijn. Twee rondes."},
			{"R-DRIEHOEK", "Olympische driehoek", "Kruis naar de loefboei. Vaar langs de gijpboei naar de lijboei, en kruis dan naar de finish."},
			{"R-PLAS", "Rondje Kralingse Plas", "Een lange baan langs zes boeien, de hele plas rond."}};
	Baan b;
	b.id = NAMEN[soort].id;
	b.naam = NAMEN[soort].naam;
	b.uitleg = std::string(NAMEN[soort].uitleg) + "\n\nBlijf achter de startlijn tot de toeter. Houd alle boeien links van je.";
	b.wind_van = wind_van;
	b.groep = 3;
	b.limiet = 3600.0;
	if (!(soort == RONDJE ? rondje(b, plas, bezet) : kruisbaan(b, soort, plas, bezet, thuis))) {
		b.fout = "Bij deze wind past de baan niet op de plas.";
		return b;
	}
	const Poort& s = b.poorten.front();
	b.start = s.midden - s.richting * ACHTER_LIJN;
	b.koers = wind_van + GD_PI * 0.5;
	return b;
}

}  // namespace wedstrijd
