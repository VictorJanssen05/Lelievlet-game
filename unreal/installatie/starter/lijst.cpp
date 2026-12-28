// Lijst en versie.txt lezen en schrijven.
#include "lijst.h"

#include <fstream>
#include <iterator>
#include <sstream>

namespace fs = std::filesystem;

namespace {
bool is_som(const std::string& s) { return s.size() == 64 && s.find_first_not_of("0123456789abcdef") == std::string::npos; }
bool losse_naam(const std::string& s) { return veilig_pad(s) && s.find('/') == std::string::npos; }
}  // namespace

const Bestand* Lijst::zoek(const std::string& pad) const {
	for (const Bestand& b : bestanden) if (b.pad == pad) return &b;
	return nullptr;
}

bool veilig_pad(const std::string& pad) {
	if (pad.empty() || pad.front() == '/' || pad.back() == '/' || pad.find_first_of("\\:*?\"<>|") != std::string::npos) return false;
	std::stringstream delen(pad);
	for (std::string deel; std::getline(delen, deel, '/');) if (deel.empty() || deel.back() == '.' || deel.back() == ' ') return false;      // ook "." en ".."
	return true;
}

bool lees_lijst(const std::string& tekst, Lijst& uit) {
	uit = Lijst();
	std::istringstream in(tekst);
	std::string regel;
	if (!std::getline(in, regel) || regel != "LELIEVLET 1") return false;
	bool einde = false;
	uint64_t gehad = 0;
	const auto vol = [&] { return uit.bestanden.empty() || gehad == uit.bestanden.back().maat; };
	while (std::getline(in, regel)) {
		std::istringstream r(regel);
		std::string soort;
		r >> soort;
		if (soort == "versie") r >> uit.versie;
		else if (soort == "tijd") r >> uit.tijd;
		else if (soort == "gegevens") r >> uit.gegevens;
		else if (soort == "deel") r >> uit.deel;
		else if (soort == "start") std::getline(r >> std::ws, uit.start);
		else if (soort == "b") {
			if (!vol()) return false;
			Bestand b;
			r >> b.maat >> b.som;
			std::getline(r >> std::ws, b.pad);
			if (!is_som(b.som) || !veilig_pad(b.pad)) return false;
			uit.bestanden.push_back(b);
			gehad = 0;
		} else if (soort == "s") {
			Stuk s;
			r >> s.plek >> s.maat >> s.som;
			if (uit.bestanden.empty() || s.maat == 0 || s.maat > GROOTSTE_STUK || !is_som(s.som)) return false;
			uit.bestanden.back().stukken.push_back(s);
			gehad += s.maat;
		} else if (soort == "einde") einde = true;
		if (r.fail()) return false;
	}
	return einde && vol() && uit.tijd > 0 && losse_naam(uit.gegevens) && uit.zoek(uit.start) != nullptr;
}

std::string schrijf_lijst(const Lijst& l) {
	std::ostringstream o;
	o << "LELIEVLET 1\nversie " << l.versie << "\ntijd " << l.tijd << "\nstart " << l.start << "\ngegevens " << l.gegevens << "\ndeel " << l.deel << "\n";
	for (const Bestand& b : l.bestanden) {
		o << "b " << b.maat << " " << b.som << " " << b.pad << "\n";
		for (const Stuk& s : b.stukken) o << "s " << s.plek << " " << s.maat << " " << s.som << "\n";
	}
	o << "einde\n";
	return o.str();
}

bool lees_uitgave(const std::string& tekst, Uitgave& uit) {
	std::istringstream in(tekst);
	in >> uit.tijd >> uit.nummer >> uit.lijst >> uit.som;
	return !in.fail() && uit.tijd > 0 && losse_naam(uit.lijst) && is_som(uit.som);
}

fs::path als_pad(const std::string& utf8) { return fs::path(std::u8string(utf8.begin(), utf8.end())); }

bool lees_tekst(const fs::path& pad, std::string& uit) {
	std::ifstream f(pad, std::ios::binary);
	if (!f) return false;
	uit.assign(std::istreambuf_iterator<char>(f), {});
	return true;
}

bool schrijf_tekst(const fs::path& pad, const std::string& tekst) {
	fs::path naast = pad;
	naast += ".tmp";
	std::ofstream f(naast, std::ios::binary | std::ios::trunc);
	f << tekst;
	f.close();
	std::error_code fout;
	if (f) fs::rename(naast, pad, fout);
	return f && !fout;
}
