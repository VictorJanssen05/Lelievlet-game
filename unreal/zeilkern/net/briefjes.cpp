// Briefjes schrijven en lezen. Wat niet klopt wordt overgeslagen.
#include "briefjes.h"

#include <cstdlib>

namespace net {

namespace {
const std::string MERK = "LELIEVLET-U", KOP = MERK + std::to_string(VERSIE);
constexpr size_t VRAAG_LANG = 600;      // een vraag is net zo lang als een antwoord; dan kan niemand onze server gebruiken om anderen te bestoken

std::vector<std::string> knip(const std::string& t, char teken) {
	std::vector<std::string> uit(1);
	for (char c : t) {
		if (c == teken) uit.emplace_back();
		else uit.back() += c;
	}
	return uit;
}
std::string schoon(std::string t, size_t hooguit = 80) {
	for (char& c : t) if (static_cast<unsigned char>(c) < 32) c = ' ';
	return t.substr(0, hooguit);
}
int getal(const std::string& t) { return std::clamp(std::atoi(t.c_str()), -1000000, 1000000); }
double komma(const std::string& t) {
	const double v = getal(t) / 10.0;      // tienden, dan maakt de taal van Windows niet uit
	return v;
}
std::string tienden(double v) { return std::to_string(std::lround(v * 10.0)); }
std::string rij(const std::vector<std::string>& d) {
	std::string t;
	for (const std::string& s : d) t += (t.empty() ? "" : "\t") + s;
	return t;
}
}

int briefje_versie(const std::string& t) { return t.rfind(MERK, 0) == 0 ? getal(t.substr(MERK.size(), 6)) : 0; }

std::string vraag_briefje(int nr) {
	std::string t = KOP + "\t?\t" + std::to_string(nr) + "\t";
	t.resize(VRAAG_LANG, '.');
	return t;
}
bool is_vraag(const std::string& t, int& nr) {
	const std::vector<std::string> d = knip(t, '\t');
	if (t.size() < VRAAG_LANG || d.size() < 4 || briefje_versie(t) <= 0 || d[1] != "?") return false;
	nr = getal(d[2]);
	return true;
}

std::string antwoord_briefje(int nr, const std::string& huis, bool mag_openen, const std::vector<Gevonden>& spellen) {
	std::string t = rij({KOP, "!", std::to_string(nr), mag_openen ? "1" : "0", huis});
	for (const Gevonden& g : spellen) {
		t += "\n" + rij({std::to_string(g.poort), schoon(g.naam, 40), std::to_string(g.spelers), std::to_string(g.hooguit), std::to_string(g.gebied),
			g.race ? g.bezig ? "2" : "1" : "0", g.vast ? "1" : "0", tienden(g.wind.bft), tienden(g.wind.van), schoon(g.spelversie, 20)});
	}
	return t;
}
bool lees_antwoord(const std::string& t, int& nr, std::string& huis, bool& mag_openen, std::vector<Gevonden>& spellen) {
	const std::vector<std::string> regels = knip(t, '\n'), kop = knip(regels[0], '\t');
	if (kop.size() != 5 || kop[0] != KOP || kop[1] != "!") return false;
	nr = getal(kop[2]);
	mag_openen = kop[3] == "1";
	huis = kop[4];
	spellen.clear();
	for (size_t i = 1; i < regels.size() && i <= KAMERS + 1; i++) {
		const std::vector<std::string> d = knip(regels[i], '\t');
		if (d.size() != 10) continue;
		Gevonden g;
		g.poort = getal(d[0]);
		g.naam = d[1];
		g.spelers = getal(d[2]);
		g.hooguit = getal(d[3]);
		g.gebied = getal(d[4]);
		g.bezig = d[5] == "2";
		g.race = d[5] == "1" || g.bezig;
		g.vast = d[6] == "1";
		g.wind = {komma(d[7]), komma(d[8])};
		g.spelversie = d[9];
		if (g.poort > 0 && g.poort < 65536) spellen.push_back(g);
	}
	return true;
}

std::string open_briefje(const Instellingen& i) {
	return rij({KOP, "+", schoon(i.sleutel), schoon(i.naam, 40), std::to_string(i.gebied), i.race ? "1" : "0", tienden(i.wind.bft), tienden(i.wind.van),
		std::to_string(i.keus.soort), std::to_string(i.keus.aftellen), i.keus.zelf_start ? "1" : "0", schoon(i.spelversie, 20)});
}
bool lees_open(const std::string& t, Instellingen& i) {
	const std::vector<std::string> d = knip(t, '\t');
	if (d.size() != 12 || d[0] != KOP || d[1] != "+" || d[2].size() < 16) return false;
	i.sleutel = d[2];
	i.naam = schoon(d[3], 40);
	i.gebied = std::clamp(getal(d[4]), 0, 15);
	i.race = d[5] == "1";
	i.wind = {std::clamp(komma(d[6]), 0.0, HARDSTE_WIND), std::clamp(komma(d[7]), 0.0, 360.0)};
	i.keus.soort = getal(d[8]);
	i.keus.aftellen = std::clamp(getal(d[9]), 10, 600);
	i.keus.zelf_start = d[10] == "1";
	i.spelversie = d[11];
	return true;
}

std::string geopend_briefje(const std::string& sleutel, int poort, const std::string& reden) {
	return rij({KOP, "=", sleutel, std::to_string(poort), schoon(reden, 200)});
}
bool lees_geopend(const std::string& t, const std::string& sleutel, int& poort, std::string& reden) {
	const std::vector<std::string> d = knip(t, '\t');
	if (d.size() != 5 || d[0] != KOP || d[1] != "=" || d[2] != sleutel) return false;
	poort = getal(d[3]);
	reden = d[4];
	return true;
}

}  // namespace net
