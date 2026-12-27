// Punten van een eigen parkoers neerzetten en verplaatsen, en er een parkoersbestand van maken.
#include "ontwerp.h"

#include <cstdio>

namespace wedstrijd {

static constexpr double GEMIDDELD = 1.6;      // m/s, zo snel rekenen we voor de sterrentijden
static constexpr double AANLEG_S = 40.0, DRENKELING_S = 60.0;      // s erbij: vaart eruit, stil liggen en weer op gang komen
static const char* const SOORT[] = {"start", "gate", "mark", "finish", "dock", "mob"};      // Poort::Soort

int Ontwerp::zet(Poort::Soort soort, const Vector2& plek, int na) {
	Bouwpunt p;
	p.soort = soort;
	p.plek = plek;
	p.breed = soort == Poort::START ? 28.0 : soort == Poort::FINISH ? 24.0 : soort == Poort::AANLEG ? STEIGER_MIN : 18.0;
	if (soort == Poort::AANLEG) p.richting = fposmod(std::round(wind_van + 30.0), 360.0);      // hoger wal: hoog aan de wind kom je er zacht langszij
	const bool begint = !punten.empty() && punten.front().soort == Poort::START, eindigt = !punten.empty() && punten.back().soort == Poort::FINISH;
	const int n = static_cast<int>(punten.size());
	if (soort == Poort::START) {
		if (begint) punten.front().plek = plek;
		else punten.insert(punten.begin(), p);
		return 0;
	}
	if (soort == Poort::FINISH) {
		if (eindigt) punten.back().plek = plek;
		else punten.push_back(p);
		return static_cast<int>(punten.size()) - 1;
	}
	int i = is(na) ? na + 1 : n;
	if (eindigt) i = std::min(i, n - 1);
	if (begint) i = std::max(i, 1);
	punten.insert(punten.begin() + i, p);
	return i;
}

void Ontwerp::weg(int i) { if (is(i)) punten.erase(punten.begin() + i); }

void Ontwerp::breder(int i, double m) {
	if (!is(i)) return;
	Bouwpunt& p = punten[static_cast<size_t>(i)];
	if (p.soort == Poort::BOEI || p.soort == Poort::DRENKELING) return;
	const bool steiger = p.soort == Poort::AANLEG;
	p.breed = clampf(p.breed + m, steiger ? STEIGER_MIN : SMALST, steiger ? STEIGER_MAX : BREEDST);
	p.steiger_lang = 0.0;
}

void Ontwerp::draai(int i, double graden) {
	if (!is(i) || punten[static_cast<size_t>(i)].soort == Poort::BOEI || punten[static_cast<size_t>(i)].soort == Poort::DRENKELING) return;
	Bouwpunt& p = punten[static_cast<size_t>(i)];
	const double nu = p.richting ? *p.richting : rad_to_deg(kompas_van(vorm().poorten[static_cast<size_t>(i)].richting));
	p.richting = fposmod(std::round(nu + graden), 360.0);
}

void Ontwerp::vanzelf_recht(int i) { if (is(i)) punten[static_cast<size_t>(i)].richting.reset(); }
void Ontwerp::andersom(int i) { if (is(i)) punten[static_cast<size_t>(i)].bakboord = !punten[static_cast<size_t>(i)].bakboord; }

int Ontwerp::pak(const Vector2& p, double ver) const {
	const Baan b = vorm();
	int beste = -1;
	for (size_t i = 0; i < b.poorten.size(); i++) {
		const Poort& q = b.poorten[i];
		double d = p.distance_to(q.midden);
		if (q.is_lijn() || q.soort == Poort::AANLEG) d = minf(d, minf(p.distance_to(q.links), p.distance_to(q.rechts)));
		if (d >= ver) continue;
		ver = d;
		beste = static_cast<int>(i);
	}
	return beste;
}

Ontwerp::Tijden Ontwerp::tijden() const {
	if (!ster_vanzelf) return {drie, twee, een};
	const Baan b = vorm();
	double lang = b.lengte();
	if (!b.poorten.empty() && b.poorten[0].soort == Poort::START) lang -= start.distance_to(b.poorten[0].midden);      // de klok begint bij de startlijn
	double extra = 0.0;
	for (const Bouwpunt& p : punten) extra += p.soort == Poort::BOEI ? 8.0 : p.soort == Poort::AANLEG ? AANLEG_S : p.soort == Poort::DRENKELING ? DRENKELING_S : 0.0;
	const auto vijf = [](double s) { return std::ceil(s / 5.0) * 5.0; };
	const double s = vijf(maxf(lang / GEMIDDELD + extra, 20.0));
	return {s, vijf(s * 1.3), vijf(s * 2.2)};
}

void Ontwerp::zet_tijd(int sterren, double s) {
	s = clampf(s, 10.0, 3600.0);
	if (sterren == 3) {
		drie = s;
		twee = maxf(twee, drie);
		een = maxf(een, twee);
	} else if (sterren == 2) {
		twee = s;
		drie = minf(drie, twee);
		een = maxf(een, twee);
	} else {
		een = s;
		twee = minf(twee, een);
		drie = minf(drie, twee);
	}
}

static std::string citaat(const std::string& t) {
	std::string uit = "\"";
	for (const char c : t) {
		if (c == '"' || c == '\\') uit += '\\';
		uit += static_cast<unsigned char>(c) < 32 ? ' ' : c;
	}
	return uit + "\"";
}

/// Zonder nullen achteraan: 12.5, 40
static std::string getal_tekst(double v) {
	char t[32];
	std::snprintf(t, sizeof t, "%.1f", v);
	std::string s = t;
	if (s.size() > 2 && s.compare(s.size() - 2, 2, ".0") == 0) s.resize(s.size() - 2);
	return s == "-0" ? "0" : s;
}

static std::string plek_tekst(const Vector2& p) { return "\"x\": " + getal_tekst(p.x) + ", \"z\": " + getal_tekst(p.y); }

std::string Ontwerp::schrijf(const Vector2& anker, const Tijden& t) const {
	std::string s = "{\n\t\"id\": " + citaat(id) + ",\n\t\"name\": " + citaat(naam) + ",\n\t\"tier\": 9,\n\t\"order\": 0,\n\t\"description\": " + citaat(uitleg);
	s += ",\n\t\"anchor\": {" + plek_tekst(anker) + "},\n\t\"wind\": {\"from_deg\": " + getal_tekst(fposmod(std::round(wind_van), 360.0)) + ", \"bft\": 5, \"seed\": 1337},\n";
	s += "\t\"start\": {" + plek_tekst(start - anker) + ", \"heading_deg\": " + getal_tekst(fposmod(std::round(koers), 360.0)) + "},\n\t\"gates\": [";
	for (size_t i = 0; i < punten.size(); i++) {
		const Bouwpunt& p = punten[i];
		s += std::string(i ? ",\n\t\t" : "\n\t\t") + "{\"type\": \"" + SOORT[p.soort] + "\", " + plek_tekst(p.plek - anker);
		const std::string kant = p.bakboord ? "\"port\"" : "\"starboard\"", lang = getal_tekst(std::round(p.breed * 2.0) / 2.0);
		if (p.soort == Poort::BOEI) s += ", \"rounding\": " + kant;
		else if (p.soort == Poort::AANLEG) {
			s += ", \"side\": " + kant + ", \"length\": " + lang + ", \"max_angle_deg\": " + getal_tekst(p.max_hoek) + ", \"bow_either_way\": " + (p.beide_kanten ? "true" : "false");
			if (p.steiger_lang > 0.0) s += ", \"jetty_length\": " + getal_tekst(p.steiger_lang);
		} else if (p.soort != Poort::DRENKELING) s += ", \"width\": " + lang;
		if (p.richting) s += ", \"heading_deg\": " + getal_tekst(*p.richting);
		if (!p.naam.empty()) s += ", \"label\": " + citaat(p.naam);
		s += "}";
	}
	s += "\n\t],\n\t\"penalties\": {\"buoy_hit_s\": 5},\n\t\"stars\": {\"3\": " + getal_tekst(t.drie) + ", \"2\": " + getal_tekst(t.twee) + ", \"1\": " + getal_tekst(t.een) + "},\n";
	return s + "\t\"time_limit_s\": " + getal_tekst(maxf(600.0, t.een)) + ",\n\t\"made_with\": \"editor\"\n}\n";
}

std::string Ontwerp::json(const Vector2& anker) const { return schrijf(anker, tijden()); }
Baan Ontwerp::vorm() const { return Baan::lees(Variant::lees_json(schrijf(start, {1.0, 2.0, 3.0})), start, nullptr); }
Baan Ontwerp::baan(const Vector2& anker, const LakeData* plas) const { return Baan::lees(Variant::lees_json(json(anker)), anker, plas); }

bool Ontwerp::neem(const Baan& b) {
	size_t steigers = 0;
	for (const Poort& p : b.poorten) {
		if (p.soort == Poort::AANLEG && !p.heeft_steiger) return false;
		steigers += p.heeft_steiger;
	}
	if (steigers != b.steigers.size()) return false;
	id = b.id;
	naam = b.naam;
	uitleg = b.uitleg;
	wind_van = rad_to_deg(b.wind_van);
	koers = rad_to_deg(b.koers);
	start = b.start;
	ster_vanzelf = false;
	drie = b.drie;
	twee = b.twee;
	een = b.een;
	punten.clear();
	Vector2 vorig = start;
	for (const Poort& p : b.poorten) {
		Bouwpunt q;
		q.soort = p.soort;
		q.plek = p.midden;
		q.breed = p.breed;
		q.bakboord = p.soort == Poort::AANLEG ? p.aan_bakboord : p.bakboord;
		if (p.soort == Poort::AANLEG) {
			const double lang = p.steiger.a.distance_to(p.steiger.b);
			q.steiger_lang = absf(lang - p.lengte - 10.0) < 0.05 ? 0.0 : lang;
			q.max_hoek = p.max_hoek;
			q.beide_kanten = p.beide_kanten;
			q.richting = std::round(rad_to_deg(kompas_van(p.richting)) * 2.0) / 2.0;
		}
		// een vaste richting alleen als die afwijkt van die vanaf het vorige punt
		if (p.is_lijn() && (p.midden - vorig).normalized().dot(p.richting) < 0.9995) q.richting = std::round(rad_to_deg(kompas_van(p.richting)) * 2.0) / 2.0;
		const char* const vanzelf = p.soort == Poort::START ? "Startlijn" : p.soort == Poort::FINISH ? "Finish" : p.soort == Poort::BOEI ? "Boei" : p.soort == Poort::AANLEG ? "Aanlegplek" : p.soort == Poort::DRENKELING ? "Drenkeling" : "";
		if (p.naam.rfind("Poortje ", 0) != 0 && p.naam != vanzelf) q.naam = p.naam;
		punten.push_back(q);
		vorig = p.midden;
	}
	return true;
}

}  // namespace wedstrijd
