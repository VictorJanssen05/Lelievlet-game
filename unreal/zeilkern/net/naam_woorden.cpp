// De woordenlijsten van het naamfilter inlezen, en welke tekens voor welke letters staan.
#include "naam_filter.h"

#include <algorithm>
#include <iterator>
#include <sstream>

namespace net {

namespace {
const char* const BRON[] = {"ldnoobw_en", "ldnoobw_nl", "ldnoobw_de", "ldnoobw_fr", "ldnoobw_es", "ldnoobw_it", "ldnoobw_pt", "ldnoobw_da", "ldnoobw_no", "ldnoobw_sv", "ldnoobw_fi",
		"ldnoobw_pl", "ldnoobw_cs", "ldnoobw_tr", "ldnoobw_hu", "ldnoobw_fil", "profanities_en"};

struct Vervang { const char32_t* van; const char* naar; };
constexpr Vervang TEKENS[] = {
	// accenten
	{U"àáâãäåāăą", "a"}, {U"çćĉċč", "c"}, {U"ďđð", "d"}, {U"èéêëēĕėęě", "e"}, {U"ĝğġģ", "g"}, {U"ĥħ", "h"}, {U"ìíîïĩīĭįı", "i"}, {U"ĵ", "j"}, {U"ķ", "k"},
	{U"ĺļľŀł", "l"}, {U"ñńņňŉ", "n"}, {U"òóôõöøōŏő", "o"}, {U"ŕŗř", "r"}, {U"śŝşšș", "s"}, {U"ţťŧț", "t"}, {U"ùúûüũūŭůűų", "u"}, {U"ŵ", "w"}, {U"ýÿŷ", "y"},
	{U"źżž", "z"}, {U"æ", "ae"}, {U"œ", "oe"}, {U"ß", "ss"}, {U"þ", "th"}, {U"ĳ", "ij"},
	// Cyrillisch, Grieks en Armeens dat op onze letters lijkt
	{U"аαɑ", "a"}, {U"вβь", "b"}, {U"сϲ", "c"}, {U"ԁ", "d"}, {U"еёєε", "e"}, {U"ɡ", "g"}, {U"нһη", "h"}, {U"іїιӏ", "i"}, {U"јϳ", "j"}, {U"кκ", "k"}, {U"ⅼ", "l"},
	{U"мμ", "m"}, {U"пո", "n"}, {U"оοσөо", "o"}, {U"рρ", "p"}, {U"ԛ", "q"}, {U"гя", "r"}, {U"ѕ", "s"}, {U"тτ", "t"}, {U"υцս", "u"}, {U"ѵν", "v"}, {U"ԝωш", "w"},
	{U"хχ", "x"}, {U"уүγ", "y"}, {U"зᴢ", "z"},
};

std::string kaal(const std::string& s) {
	const size_t a = s.find_first_not_of(" \t\r"), z = s.find_last_not_of(" \t\r");
	return a == std::string::npos ? "" : s.substr(a, z - a + 1);
}

/// De regels zonder commentaar, elk in stukken bij de puntkomma's.
std::vector<std::vector<std::string>> regels(const std::string& tekst) {
	std::vector<std::vector<std::string>> uit;
	std::istringstream in(tekst);
	for (std::string r; std::getline(in, r);) {
		r = kaal(r);
		if (r.empty() || r[0] == '#') continue;
		for (char& c : r) if (c >= 'A' && c <= 'Z') c += 32;
		std::vector<std::string> delen;
		size_t van = 0;
		for (size_t p; (p = r.find(';', van)) != std::string::npos; van = p + 1) delen.push_back(kaal(r.substr(van, p - van)));
		delen.push_back(kaal(r.substr(van)));
		uit.push_back(delen);
	}
	return uit;
}

std::string zonder_spaties(std::string s) {
	std::erase(s, ' ');
	return s;
}
}

std::u32string van_utf8(const std::string& s) {
	std::u32string uit;
	for (size_t i = 0; i < s.size();) {
		const uint8_t c = static_cast<uint8_t>(s[i]);
		const int meer = c < 0x80 ? 0 : c >= 0xC2 && c < 0xE0 ? 1 : c >= 0xE0 && c < 0xF0 ? 2 : c >= 0xF0 && c < 0xF5 ? 3 : -1;
		char32_t u = meer == 0 ? c : meer == 1 ? c & 0x1F : meer == 2 ? c & 0x0F : c & 0x07;
		bool heel = meer >= 0 && i + static_cast<size_t>(meer) < s.size();
		for (int k = 1; heel && k <= meer; k++) {
			const uint8_t v = static_cast<uint8_t>(s[i + static_cast<size_t>(k)]);
			heel = (v & 0xC0) == 0x80;
			u = u << 6 | (v & 0x3F);
		}
		uit += heel ? u : U'\uFFFD';
		i += heel ? static_cast<size_t>(meer) + 1 : 1;
	}
	return uit;
}

char32_t kleine_letter(char32_t c) {
	const auto van = [c](char32_t a, char32_t b) { return c >= a && c <= b; };
	if (van('A', 'Z') || (van(0xC0, 0xDE) && c != 0xD7) || van(0x391, 0x3A9) || van(0x410, 0x42F)) return c + 32;
	if (c == 0x130) return 'i';
	if (c == 0x178) return 0xFF;
	if (van(0x139, 0x148) || van(0x179, 0x17E) || van(0x4C1, 0x4CE)) return c % 2 == 1 ? c + 1 : c;
	if (c == 0x4C0) return 0x4CF;
	if (van(0x100, 0x137) || van(0x14A, 0x177) || van(0x218, 0x21B) || van(0x460, 0x481) || van(0x48A, 0x4BF) || van(0x4D0, 0x52F)) return c % 2 == 0 ? c + 1 : c;
	if (van(0x400, 0x40F)) return c + 80;
	if (van(0x531, 0x556)) return c + 48;
	if (van(0x2160, 0x216F)) return c + 16;      // Romeinse cijfers
	return c;
}

const char* als_letter(char32_t c) {
	switch (c) {
		case U'0': return "o";
		case U'1': case U'!': return "il";
		case U'2': return "z";
		case U'3': case U'€': return "e";
		case U'4': case U'@': return "a";
		case U'5': case U'$': case U'§': return "s";
		case U'6': return "gb";
		case U'7': return "tl";
		case U'8': return "b";
		case U'9': return "gp";
		case U'|': return "li";
		case U'£': return "l";
		case U'+': return "t";
		case U'(': return "c";
		case U'¡': return "i";
		case U'µ': return "u";
		default: return nullptr;
	}
}

std::string op_klank(std::string w) {
	static constexpr const char* KLANK[][2] = {{"z", "s"}, {"ph", "f"}, {"sch", "sg"}, {"ck", "k"}, {"qu", "kw"}, {"q", "k"}, {"c", "k"}, {"sgh", "sg"}, {"x", "ks"}, {"v", "f"}, {"y", "i"},
			{"uh", "u"}, {"dt", "t"}};
	for (const auto& [van, naar] : KLANK)
		for (size_t p = 0; (p = w.find(van, p)) != std::string::npos; p += std::char_traits<char>::length(naar)) w.replace(p, std::char_traits<char>::length(van), naar);
	return w;
}

std::string zonder_dubbele(const std::string& s) {
	std::string uit = s;
	uit.erase(std::unique(uit.begin(), uit.end()), uit.end());
	return uit;
}

NaamFilter::Patroon NaamFilter::patroon(const std::string& w) {
	Patroon p;
	for (int k = 0; k < 2; k++) {
		const std::string q = k ? op_klank(w) : w;
		p.lang[k] = static_cast<int>(q.size());
		for (size_t i = 0; i < q.size() && i < 63; i++) if (q[i] >= 'a' && q[i] <= 'z') p.tabel[k][q[i] - 'a'] |= uint64_t{1} << i;
	}
	return p;
}

void NaamFilter::zet_ernstig(const std::string& w, bool met_tikfout) {
	if (w.size() < 3 || w.size() > 40) return;
	ernstig.push_back(patroon(w));
	heel[w] = 2;
	if (met_tikfout) tik.push_back(w);
	if (w.size() >= 5) heel.try_emplace(std::string(w.rbegin(), w.rend()), 1);      // achterstevoren
}

std::string NaamFilter::laad(const std::function<std::string(const char*)>& lees, const std::string& extra) {
	*this = NaamFilter();
	for (const Vervang& v : TEKENS) for (const char32_t* c = v.van; *c; c++) teken[*c] = v.naar;
	std::string mist;
	const auto haal = [&](const std::string& naam) {
		const std::string bestand = "naamfilter/" + naam + ".txt", tekst = lees(bestand.c_str());
		if (tekst.empty() && mist.empty()) mist = bestand;
		return regels(tekst);
	};
	for (const char* b : BRON) for (const auto& r : haal(std::string("bron_") + b)) heel[zonder_spaties(r[0])] = 1;
	for (const auto& r : haal("eigen_heel_woord")) heel[zonder_spaties(r[0])] = 2;
	for (const auto& r : haal("eigen_ernstig")) zet_ernstig(zonder_spaties(r[0]), r.size() > 2 && r[2] == "~");
	for (const auto& r : haal("eigen_samenstelling")) {
		samen.push_back(patroon(r[0]));
		heel[r[0]] = 2;
	}
	for (const auto& r : haal("eigen_combinaties")) {
		Woorden delen;
		std::istringstream in(r[0]);
		for (std::string d; std::getline(in, d, '+');) delen.push_back(kaal(d));
		combi.push_back(delen);
	}
	for (const auto& r : haal("toegestaan")) {
		if (r[0].back() == '*') goed_begin.push_back(r[0].substr(0, r[0].size() - 1));
		else goed.insert(r[0]);
	}
	for (const auto& r : regels(extra)) zet_ernstig(zonder_spaties(r[0]), false);
	for (const auto& [w, soort] : heel) if (soort == 2) plat.insert(zonder_dubbele(w));
	return mist;
}

}  // namespace net
