// Verboden woorden zoeken in een bijnaam, ook als ze vermomd zijn.
#include "naam_filter.h"

#include <algorithm>
#include <cstdlib>

namespace net {

namespace {
constexpr size_t KORTST = 2, LANGST = 24;
const char* const AFGEKEURD = "Deze bijnaam is niet toegestaan. Kies een andere, bijvoorbeeld je voornaam.";
const char* const ONZIN = "Dit lijkt geen echte naam. Kies een naam die je hardop kunt zeggen.";
/// Toetsen naast elkaar, en stukjes die kinderen intikken als ze geen naam willen kiezen.
const char* const GETIK[] = {"asdf", "sdfg", "dfgh", "fghj", "ghjk", "hjkl", "lkjh", "kjhg", "jhgf", "hgfd", "gfds", "fdsa", "qwer", "zxcv", "xcvb", "cvbn", "vbnm", "wertyu", "rtyu", "tyui",
		"yuiop", "poiuy", "trewq", "azerty", "asdasd", "sdasda", "dsadsa", "qweqwe", "jkljkl", "fgfgf", "abcabc"};

bool cijfer(char32_t c) { return c >= '0' && c <= '9'; }
bool gewone_letter(char32_t u) { return (u >= 'A' && u <= 'Z') || (u >= 'a' && u <= 'z') || (u >= 0xC0 && u <= 0x17F && u != 0xD7 && u != 0xF7); }
bool heeft(const std::string& s, const char* stuk) { return s.find(stuk) != std::string::npos; }
bool klinker(char c) { return std::string("aeiou").find(c) != std::string::npos; }

/// Onzichtbaar, of een los accent: hoort bij het woord.
bool onzichtbaar(char32_t u) {
	return u < 32 || u == 0xAD || u == 0x34F || u == 0x61C || (u >= 0x115F && u <= 0x1160) || (u >= 0x300 && u <= 0x36F) || (u >= 0x180B && u <= 0x180E) || (u >= 0x200B && u <= 0x200F) ||
			(u >= 0x202A && u <= 0x202E) || (u >= 0x2060 && u <= 0x206F) || (u >= 0xFE00 && u <= 0xFE0F) || u == 0xFEFF || u >= 0xE0000;
}

/// Eén letter fout, te veel, te weinig of omgedraaid.
bool bijna(const std::string& a, const std::string& b) {
	size_t i = 0;
	while (i < a.size() && i < b.size() && a[i] == b[i]) i++;
	const auto rest = [](const std::string& s, size_t van) { return van < s.size() ? s.substr(van) : std::string(); };
	if (a.size() == b.size()) return rest(a, i + 1) == rest(b, i + 1) || (i + 1 < a.size() && a[i] == b[i + 1] && a[i + 1] == b[i] && rest(a, i + 2) == rest(b, i + 2));
	return a.size() > b.size() ? rest(a, i + 1) == rest(b, i) : rest(a, i) == rest(b, i + 1);
}
}

bool NaamFilter::ongepast(const std::string& naam) const { return ongepast(van_utf8(naam)); }
bool NaamFilter::onzin(const std::string& naam) const { return onzin(van_utf8(naam)); }

std::string NaamFilter::oordeel(const std::string& naam) const {
	Tekst s;
	for (char32_t c : van_utf8(naam)) {      // overbodige spaties weg
		if (c == U'’' || c == U'‘' || c == U'`') c = U'\'';
		if (c != U' ' || (!s.empty() && s.back() != U' ')) s += c;
	}
	while (!s.empty() && s.back() <= 32) s.pop_back();
	while (!s.empty() && s.front() <= 32) s.erase(0, 1);
	if (s.size() < KORTST) return "Een naam heeft minstens " + std::to_string(KORTST) + " letters.";
	if (s.size() > LANGST) return "Een naam heeft hoogstens " + std::to_string(LANGST) + " letters.";
	int letters = 0;
	for (const char32_t c : s) {
		if (gewone_letter(c)) letters++;
		// een vermomd woord krijgt de gewone afwijzing, een vergissing krijgt uitleg
		else if (!cijfer(c) && Tekst(U" '-._").find(c) == Tekst::npos) return ongepast(s) ? AFGEKEURD : "Gebruik alleen gewone letters, cijfers en spaties.";
	}
	if (letters == 0) return "Er moet minstens één letter in de naam staan.";
	if (ongepast(s)) return AFGEKEURD;
	return onzin(s) ? ONZIN : "";
}

/// Eén letter herhaald, toetsen naast elkaar, of een woord zonder één klinker.
bool NaamFilter::onzin(const Tekst& naam) const {
	for (const std::string& w : stukken(naam, false)) {
		if (goed.count(w)) continue;
		const std::string enkel = zonder_dubbele(w);
		if (enkel.size() == 1 && w.size() >= 3 && !cijfer(enkel[0])) return true;
		for (const char* g : GETIK) if (heeft(w, g)) return true;
		size_t zonder = 0;      // medeklinkers op rij
		for (const char c : enkel) {
			zonder = klinker(c) || c == 'y' || cijfer(c) ? 0 : zonder + 1;
			if ((zonder >= 7 && !heeft(w, "sch")) || (zonder == enkel.size() && (zonder >= 5 || w.size() >= 7))) return true;
		}
	}
	return false;
}

bool NaamFilter::ongepast(const Tekst& naam) const {
	std::string plat_heel;
	for (const std::string& w : stukken(naam, false)) plat_heel += (plat_heel.empty() ? "" : " ") + w;
	if (goed.count(plat_heel)) return false;
	for (const Woorden& woorden : lezingen(naam)) {
		if (lees_woorden(woorden)) return true;
		for (const bool als_i : {false, true}) {      // j en l zijn te gewoon om ze ook in de korte woorden als i te lezen
			const Woorden v = vermomd(woorden, als_i);
			if (v != woorden && zoek_overal(v, !als_i)) return true;
		}
	}
	return false;
}

/// Letters die voor een andere staan: q voor g, v voor u, en op de plek van een i een j of l.
NaamFilter::Woorden NaamFilter::vermomd(const Woorden& woorden, bool als_i) const {
	Woorden uit = woorden;
	for (std::string& w : uit) {
		if (toegestaan(w)) continue;
		std::string u = w;
		for (size_t i = 0; i < w.size(); i++) {
			const bool naast_i = (i > 0 && w[i - 1] == 'i') || (i + 1 < w.size() && w[i + 1] == 'i');      // ij, li: gewoon Nederlands
			if (als_i && (w[i] == 'j' || w[i] == 'l') && !naast_i) u[i] = 'i';
			else if (w[i] == 'q') u[i] = 'g';
			else if (w[i] == 'v') u[i] = 'u';
		}
		w = u;
	}
	return uit;
}

/// De naam in woorden. letters: cijfers en tekens die een letter kunnen zijn als letter lezen; keus: welke, een bit per teken dat er twee kan zijn.
NaamFilter::Woorden NaamFilter::stukken(const Tekst& naam, bool letters, int keus) const {
	Woorden uit;
	std::string w;
	for (const char32_t ruw : naam) {
		char32_t c = kleine_letter(ruw);
		if (c >= 0xFF01 && c <= 0xFF5E) c = kleine_letter(c - 0xFEE0);      // brede letters
		const char* kan = als_letter(c);
		if (c >= 'a' && c <= 'z') w += static_cast<char>(c);
		else if (kan && (letters || !cijfer(c))) {
			w += kan[1] ? kan[keus & 1] : kan[0];
			if (kan[1]) keus >>= 1;
		} else if (cijfer(c)) w += static_cast<char>(c);
		else if (const auto t = teken.find(c); t != teken.end()) w += t->second;
		else if (!onzichtbaar(c) && !w.empty()) {
			uit.push_back(w);
			w.clear();
		}
	}
	if (!w.empty()) uit.push_back(w);
	return uit;
}

std::vector<NaamFilter::Woorden> NaamFilter::lezingen(const Tekst& naam) const {
	std::vector<Woorden> uit{stukken(naam, false)};
	int dubbel = 0;
	bool iets = false;
	for (const char32_t c : naam) {
		if (const char* kan = als_letter(c)) {
			iets = true;
			dubbel += kan[1] != 0;
		}
	}
	if (iets) for (int k = 0; k < 1 << std::min(dubbel, 5); k++) uit.push_back(stukken(naam, true, k));
	return uit;
}

bool NaamFilter::toegestaan(const std::string& w) const {
	return goed.count(w) || std::any_of(goed_begin.begin(), goed_begin.end(), [&](const std::string& b) { return w.starts_with(b); });
}

/// Losse woorden, en stukken die samen precies een woord zijn.
bool NaamFilter::lees_woorden(const Woorden& w) const {
	if (w.empty()) return false;
	for (size_t i = 0; i < w.size(); i++) {
		std::string s;
		bool kort = false;
		for (size_t j = i; j < w.size(); j++) {
			s += w[j];
			kort = kort || w[j].size() <= 2;
			if (s.size() > 40) break;
			if (j == i) {
				if (!toegestaan(s) && (heel_woord(s) || tikfout(s))) return true;
				continue;
			}
			const auto h = heel.find(s);
			if ((kort || j - i == w.size() - 1 || (h != heel.end() && h->second == 2)) && heel_woord(s)) return true;
		}
	}
	return zoek_overal(w, true) || combinatie(w);
}

/// De ernstige woorden en de samenstellingen, waar ze ook in de naam staan.
bool NaamFilter::zoek_overal(const Woorden& w, bool ook_samen) const {
	for (int klank = 0; klank < 2; klank++) {
		Rij r;
		for (const std::string& woord : w) {
			const std::string q = klank ? op_klank(woord) : woord;
			const bool mag = toegestaan(woord);
			for (size_t i = 0; i < q.size(); i++) {
				r.letter.push_back(q[i] >= 'a' && q[i] <= 'z' ? q[i] - 'a' : 26);
				r.nog.push_back(static_cast<int>(q.size() - i));
				r.begin.push_back(i == 0);
				r.goed.push_back(mag);
			}
		}
		if (zoek(r, ernstig, klank, true) || (ook_samen && !klank && zoek(r, samen, 0, false))) return true;
	}
	return false;
}

/// Elke letter van een woord mag in de naam vaker achter elkaar staan (kuuut): d heeft een bit voor elke plaats in het woord waar we kunnen zijn.
bool NaamFilter::zoek(const Rij& r, const std::vector<Patroon>& lijst, int klank, bool overal) {
	const int n = static_cast<int>(r.letter.size());
	for (const Patroon& e : lijst) {
		const auto& tabel = e.tabel[klank];
		const int m = e.lang[klank];
		for (int s = 0; s <= n - m; s++) {
			if (!(tabel[r.letter[s]] & 1)) continue;
			uint64_t d = 1;
			for (int i = s; i < n; i++) {
				const uint64_t p = tabel[r.letter[i]];
				d = ((d & p) << 1) | (d & (p << 1));
				if (d == 0) break;
				if (d >> m & 1 && telt(r, s, i, m, overal)) return true;
			}
		}
	}
	return false;
}

/// Telt een vondst van letter a tot en met b mee?
bool NaamFilter::telt(const Rij& r, int a, int b, int lang, bool overal) {
	const bool aan_begin = r.begin[a], aan_eind = r.nog[b] == 1;
	if (b < a + r.nog[a]) return !r.goed[a] && (overal || aan_begin || aan_eind);      // binnen één woord
	if (aan_begin && aan_eind) return true;
	for (int i = a; i <= b; i += r.nog[i])      // een los letterstukje ertussen wijst op opzet
		if (r.begin[i] && r.nog[i] <= (overal ? 2 : 1) && i + r.nog[i] - 1 <= b) return overal || aan_begin || aan_eind;
	return overal && lang >= 6 && (aan_begin || aan_eind);
}

bool NaamFilter::heel_woord(const std::string& s) const {
	if (heel.count(s)) return true;
	const std::string enkel = zonder_dubbele(s);      // te veel dezelfde letters; een gewone dubbele klinker betekent iets anders (kaak)
	std::string dubbel;
	bool met_klinker = false, rek = false;            // rek: drie of meer keer dezelfde letter, dat doe je niet per ongeluk
	for (size_t i = 0; i < s.size(); i++) {
		if (i == 0 || s[i] != s[i - 1]) dubbel += s[i];
		else if (i < 2 || s[i] != s[i - 2]) {
			dubbel += s[i];
			met_klinker = met_klinker || klinker(s[i]);
		} else rek = true;
	}
	if (dubbel != s && (heel.count(dubbel) || heel.count(enkel))) return true;
	const auto h = heel.find(enkel);
	return (rek && plat.count(enkel)) || (!met_klinker && enkel.size() >= 3 && h != heel.end() && h->second == 2);
}

/// Alleen voor de ergste woorden, en alleen als woord op zichzelf.
bool NaamFilter::tikfout(const std::string& s) const {
	return std::any_of(tik.begin(), tik.end(), [&](const std::string& w) { return std::abs(static_cast<int>(w.size()) - static_cast<int>(s.size())) <= 1 && w[0] == s[0] && bijna(s, w); });
}

/// Gewone woorden die samen niet kunnen.
bool NaamFilter::combinatie(const Woorden& w) const {
	std::string alles;
	for (const std::string& s : w) alles += s;
	for (const Woorden& c : combi) {
		std::string aaneen;
		for (const std::string& s : c) aaneen += s;
		if (aaneen == alles) return true;
		size_t k = 0;
		for (const std::string& s : w) {
			if (s != c[k] && !(c[k].size() >= 4 && s.starts_with(c[k]))) continue;
			if (++k == c.size()) return true;
		}
	}
	return false;
}

}  // namespace net
