// Het profiel van de speler nakijken, als tekst bewaren en weer inlezen.
#include "eigen_staat.h"

#include <algorithm>
#include <cmath>
#include <cstdio>
#include <random>
#include <sstream>

namespace eigen {

const Kleur KLEUREN[KLEUR_AANTAL] = {{"Groen", 0x1D7A3A}, {"Zwart", 0x141414}, {"Bruin", 0x6B3E1F}, {"Rood", 0xC8102E}, {"Geel", 0xF0BE00}, {"Blauw", 0x1F4FA8},
		{"Wit", 0xE8E8E4}, {"Grijs", 0x7D8286}, {"Oranje", 0xE8700A}, {"Paars", 0x7A2A8C}, {"Roze", 0xE2679C}, {"Turkoois", 0x1A9AA0}};

namespace {
constexpr size_t MAX_PLEKKEN = 40, MAX_DEUKEN = 14;
constexpr double DIEP_MAX = 0.05;
const char* const KOP = "vletprofiel 1";

uint32_t controle(const std::string& t) {      // FNV-1a: vindt een beschadigd bestand, geen valsspeler
	uint32_t h = 2166136261u;
	for (const unsigned char c : t) h = (h ^ c) * 16777619u;
	return h;
}

std::string plat(std::string t) {      // een naam past altijd op een regel
	for (char& c : t) if (c == '\n' || c == '\r') c = ' ';
	return t;
}

bool punt_goed(const Plaats& p) { return std::fabs(p.x) < 3.2 && std::fabs(p.y) < 1.2 && std::fabs(p.z) < 1.2; }
bool richting_goed(const Plaats& n) {
	const double l = std::sqrt(n.x * n.x + n.y * n.y + n.z * n.z);
	return l > 0.5 && l < 1.5;
}
double grens(double v, double a, double b, double anders) { return std::isfinite(v) ? std::clamp(v, a, b) : anders; }

bool sleutel(const std::string& s, size_t lang) { return s.size() == lang && s.find_first_not_of("0123456789abcdef") == std::string::npos; }
std::string nieuwe_sleutel(size_t lang) {
	std::random_device bron;
	std::string s;
	while (s.size() < lang) s += "0123456789abcdef"[bron() % 16];
	return s;
}

void schrijf(std::ostream& uit, const Plaats& p) { uit << ' ' << p.x << ' ' << p.y << ' ' << p.z; }
std::istream& lees(std::istream& in, Plaats& p) { return in >> p.x >> p.y >> p.z; }

/// Een regel per plek en per deuk, met voor aan het begin.
void schrijf(std::ostream& uit, const Schade& s, const std::string& voor) {
	for (const SchadePlek& q : s.plekken) {
		uit << voor << "plek " << q.id << ' ' << q.zone << ' ' << q.soort << ' ' << q.stap << ' ' << q.gaaf << ' ' << q.r << ' ' << q.ernst << ' ' << q.hoek << ' ' << q.zaad << ' ' << q.tijd;
		schrijf(uit, q.p);
		schrijf(uit, q.n);
		uit << '\n';
	}
	for (const Deuk& q : s.deuken) {
		uit << voor << "deuk " << q.id << ' ' << q.r << ' ' << q.diep << ' ' << q.zaad << ' ' << q.tijd;
		schrijf(uit, q.p);
		schrijf(uit, q.n);
		uit << '\n';
	}
}

/// De rest van zo'n regel; wat = "plek" of "deuk".
void lees(std::istream& in, const std::string& wat, Schade& s) {
	if (wat == "plek") {
		SchadePlek q;
		int zone = 0, soort = 0, stap = 0;
		in >> q.id >> zone >> soort >> stap >> q.gaaf >> q.r >> q.ernst >> q.hoek >> q.zaad >> q.tijd;
		lees(lees(in, q.p), q.n);
		if (!in || zone < 0 || zone > LAK || soort < 0 || soort > SCHUUR || stap < 0 || stap > GRONDEN) return;
		q.zone = static_cast<Zone>(zone);
		q.soort = static_cast<Soort>(soort);
		q.stap = static_cast<Stap>(stap);
		s.plekken.push_back(q);
	} else if (wat == "deuk") {
		Deuk q;
		in >> q.id >> q.r >> q.diep >> q.zaad >> q.tijd;
		lees(lees(in, q.p), q.n);
		if (in) s.deuken.push_back(q);
	}
}
}

void keur(Schade& s) {
	const auto weg = [](const auto& q) { return !punt_goed(q.p) || !richting_goed(q.n); };
	s.plekken.erase(std::remove_if(s.plekken.begin(), s.plekken.end(), weg), s.plekken.end());
	s.deuken.erase(std::remove_if(s.deuken.begin(), s.deuken.end(), weg), s.deuken.end());
	if (s.plekken.size() > MAX_PLEKKEN) s.plekken.resize(MAX_PLEKKEN);
	if (s.deuken.size() > MAX_DEUKEN) s.deuken.resize(MAX_DEUKEN);
	for (SchadePlek& p : s.plekken) {
		p.r = grens(p.r, 0.08, 0.26, 0.2);
		p.ernst = grens(p.ernst, 0.0, 1.0, 0.5);
		p.hoek = grens(p.hoek, -1.6, 1.6, 0.0);
		s.teller = std::max(s.teller, p.id);
	}
	for (Deuk& d : s.deuken) {
		d.r = grens(d.r, 0.1, 0.33, 0.2);
		d.diep = grens(d.diep, 0.0, DIEP_MAX, 0.01);
		s.teller = std::max(s.teller, d.id);
	}
}

std::string profiel_tekst(const Profiel& p) {
	std::ostringstream uit;
	uit.precision(9);
	const Zeiler& z = p.zeiler;
	uit << KOP << "\nzeiler " << z.gekozen << ' ' << z.huid << ' ' << z.haar << ' ' << z.jas << ' ' << z.broek << "\nzeilerwie " << z.wie << "\nzeilernaam " << plat(z.naam) << '\n';
	if (!p.geheim.empty()) uit << "geheim " << p.geheim << '\n';
	const EigenVlet& v = p.vlet;
	if (v.er) {
		uit << "vlet " << v.beslag << ' ' << v.plek << ' ' << v.versie << ' ' << v.vuil << ' ' << v.uren << ' ' << v.meters << ' ' << v.botsingen << ' ' << v.reparaties << ' ' << v.teller << "\nnaam "
			<< plat(v.naam) << "\nnummer " << plat(v.nummer) << "\ngemaakt " << v.gemaakt << '\n';
		if (!v.id.empty()) uit << "id " << v.id << '\n';
		schrijf(uit, v, "");
	}
	for (int i = 0; i < LOODS_STUKKEN; i++) schrijf(uit, p.loods[i], "loods " + std::to_string(i) + ' ');
	const std::string t = uit.str();
	char som[16];
	std::snprintf(som, sizeof som, "%08x\n", controle(t));
	return som + t;
}

bool lees_profiel(const std::string& tekst, Profiel& p) {
	if (tekst.size() < 10 || tekst[8] != '\n') return false;
	const std::string t = tekst.substr(9);
	char som[16];
	std::snprintf(som, sizeof som, "%08x", controle(t));
	if (tekst.compare(0, 8, som) != 0) return false;
	std::istringstream alles(t);
	std::string regel;
	if (!std::getline(alles, regel) || regel != KOP) return false;
	Profiel uit;
	while (std::getline(alles, regel)) {
		std::istringstream in(regel);
		std::string wat;
		in >> wat;
		const std::string rest = regel.size() > wat.size() ? regel.substr(wat.size() + 1) : "";
		EigenVlet& v = uit.vlet;
		if (wat == "zeiler") in >> uit.zeiler.gekozen >> uit.zeiler.huid >> uit.zeiler.haar >> uit.zeiler.jas >> uit.zeiler.broek;
		else if (wat == "zeilerwie") in >> uit.zeiler.wie;
		else if (wat == "zeilernaam") uit.zeiler.naam = rest;
		else if (wat == "vlet") v.er = static_cast<bool>(in >> v.beslag >> v.plek >> v.versie >> v.vuil >> v.uren >> v.meters >> v.botsingen >> v.reparaties >> v.teller);
		else if (wat == "naam") v.naam = rest;
		else if (wat == "nummer") v.nummer = rest;
		else if (wat == "gemaakt") in >> v.gemaakt;
		else if (wat == "id" && sleutel(rest, 32)) v.id = rest;
		else if (wat == "geheim" && sleutel(rest, 64)) uit.geheim = rest;
		else if (wat == "loods") {
			int i = -1;
			if (in >> i >> wat && i >= 0 && i < LOODS_STUKKEN) lees(in, wat, uit.loods[i]);
		} else lees(in, wat, v);
	}
	EigenVlet& v = uit.vlet;
	std::erase_if(v.plekken, [](const SchadePlek& q) { return q.zone == LAK; });      // dat zit alleen op hout
	keur(v);
	for (Schade& s : uit.loods) keur(s);
	v.beslag = std::clamp(v.beslag, 0, KLEUR_AANTAL - 1);
	v.plek = std::clamp(v.plek, 0, 5);
	v.versie = std::max(1, v.versie);
	v.vuil = grens(v.vuil, 0.0, 1.0, 0.0);
	v.uren = grens(v.uren, 0.0, 1e6, 0.0);
	v.meters = grens(v.meters, 0.0, 1e10, 0.0);
	p = uit;
	return true;
}

bool geef_id(Profiel& p) {
	if (!p.vlet.er || (!p.vlet.id.empty() && !p.geheim.empty())) return false;
	if (p.vlet.id.empty()) p.vlet.id = nieuwe_sleutel(32);
	if (p.geheim.empty()) p.geheim = nieuwe_sleutel(64);
	return true;
}

std::string staat_tekst(const EigenVlet& v) {
	if (!v.er) return "";
	if (v.deuken.empty() && v.plekken.empty()) return v.vuil < 0.35 ? "Als nieuw" : "Gaaf, wel toe aan een sopje";
	double erg = 0.0;
	for (const SchadePlek& p : v.plekken) erg += p.ernst * p.r;
	for (const Deuk& d : v.deuken) erg += d.diep * 40.0;
	return erg < 0.5 ? "Netjes, met wat gebruikssporen" : erg < 2.0 ? "Toe aan een klusdag" : "Heeft veel te verduren gehad";
}

}  // namespace eigen
