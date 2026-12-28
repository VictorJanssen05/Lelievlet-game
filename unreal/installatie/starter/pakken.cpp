// Maakt van de map van een losse versie de bestanden voor internet of een usb-stick:
//   pakken <map met het spel> <doelmap> <nummer> <programma dat gestart wordt>
// Elk bestand wordt geknipt waar de inhoud dat zegt, niet op vaste afstanden: komt er iets tussen, dan blijven de stukken erna gelijk.
#include <algorithm>
#include <cstdio>
#include <cstdlib>
#include <ctime>
#include <fstream>
#include <map>
#include <memory>

#include "lijst.h"
#include "som.h"

namespace fs = std::filesystem;

namespace {

constexpr uint32_t KLEINSTE_STUK = 128 * 1024;
constexpr int BITS = 19;      // gemiddeld een half miljoen bytes erbij
constexpr uint64_t DEEL = 1900ull * 1024 * 1024;      // GitHub neemt bij een release bestanden tot 2 GB; wat erboven komt gaat in een volgend deel

struct Knipper {
	uint64_t tabel[256];
	Knipper() {
		uint64_t x = 0x4c656c6965766c74;      // vast getal: elke computer knipt op dezelfde plek
		for (uint64_t& t : tabel) {
			x += 0x9e3779b97f4a7c15;
			uint64_t z = (x ^ (x >> 30)) * 0xbf58476d1ce4e5b9;
			z = (z ^ (z >> 27)) * 0x94d049bb133111eb;
			t = z ^ (z >> 31);
		}
	}
	size_t knip(const char* p, size_t n) const {
		uint64_t h = 0;
		const size_t max = std::min<size_t>(n, GROOTSTE_STUK);
		for (size_t i = std::min<size_t>(max, KLEINSTE_STUK - 64); i < max; i++) {
			h = (h << 1) + tabel[static_cast<uint8_t>(p[i])];
			if (i >= KLEINSTE_STUK && (h >> (64 - BITS)) == 0) return i + 1;
		}
		return max;
	}
};

// Niet mee: wat alleen bij het bouwen hoort, foto's van de proefvaart, bewaarde spellen en het installeren van Windows-onderdelen als beheerder.
bool mee(const std::string& pad) {
	if (pad.rfind("Manifest_", 0) == 0 || pad.rfind("Engine/Extras/", 0) == 0 || pad.rfind("Engine/Saved/", 0) == 0) return false;
	if (pad.find("/Saved/") != std::string::npos || pad.find("/Beelden/") != std::string::npos) return false;
	const std::string staart = fs::path(pad).extension().string();
	return staart != ".pdb" && staart != ".bat";
}

int klaag(const std::string& wat) {
	fprintf(stderr, "FOUT: %s\n", wat.c_str());
	return 1;
}

}  // namespace

int main(int n, char** arg) {
	if (n != 5 && n != 6) return klaag("gebruik: pakken <map met het spel> <doelmap> <nummer> <programma dat gestart wordt> [bytes per deel, voor de test]");
	const fs::path map = arg[1], doel = arg[2];
	Lijst l;
	l.versie = arg[3];
	l.start = arg[4];
	l.deel = n == 6 ? std::strtoull(arg[5], nullptr, 10) : DEEL;
	if (l.deel < GROOTSTE_STUK) return klaag("een deel moet minstens zo groot zijn als een stuk");
	l.tijd = static_cast<int64_t>(time(nullptr));
	l.gegevens = "gegevens-" + l.versie + ".bin";
	if (!veilig_pad(l.gegevens) || l.versie.find_first_of(" /") != std::string::npos) return klaag("in het nummer mogen alleen cijfers, letters, punten en streepjes");
	std::error_code fout;
	std::vector<std::string> paden;
	for (const auto& e : fs::recursive_directory_iterator(map, fout)) {
		if (!e.is_regular_file()) continue;
		const std::u8string u = e.path().lexically_relative(map).generic_u8string();
		const std::string pad(u.begin(), u.end());
		if (mee(pad)) paden.push_back(pad);
	}
	if (fout || paden.empty()) return klaag("geen spel gevonden in " + map.string());
	std::sort(paden.begin(), paden.end());
	fs::create_directories(doel, fout);
	std::vector<std::string> delen;
	std::ofstream uit;
	bool geschreven = true;
	const auto open_deel = [&] {
		if (uit.is_open()) uit.close();
		geschreven = geschreven && uit;
		delen.push_back(l.deel_naam(delen.size()));
		uit.open(doel / delen.back(), std::ios::binary | std::ios::trunc);
	};
	open_deel();
	const Knipper knipper;
	std::map<std::string, uint64_t> gehad;
	uint64_t plek = 0, alles = 0, samen = 0;
	const size_t VENSTER = 16 * 1024 * 1024;
	for (const std::string& pad : paden) {
		if (!veilig_pad(pad)) return klaag("deze naam kan niet mee: " + pad);
		Bestand b;
		b.pad = pad;
		std::ifstream f(map / als_pad(pad), std::ios::binary);
		if (!f) return klaag("niet te lezen: " + pad);
		Som heel;
		std::string blok;
		for (size_t vanaf = 0;;) {
			if (blok.size() - vanaf < GROOTSTE_STUK && f) {
				blok.erase(0, vanaf);
				vanaf = 0;
				const size_t had = blok.size();
				blok.resize(VENSTER);
				f.read(blok.data() + had, static_cast<std::streamsize>(VENSTER - had));
				blok.resize(had + static_cast<size_t>(f.gcount()));
			}
			if (vanaf == blok.size()) break;
			const char* p = blok.data() + vanaf;
			const size_t maat = knipper.knip(p, blok.size() - vanaf);
			Stuk s;
			s.maat = static_cast<uint32_t>(maat);
			s.som = som_van(p, maat);
			heel.erbij(p, maat);
			if (!gehad.count(s.som) && plek % l.deel + maat > l.deel) {      // een stuk staat altijd heel in een deel
				plek = (plek / l.deel + 1) * l.deel;
			}
			if (!gehad.count(s.som) && plek / l.deel >= delen.size()) open_deel();
			const auto [al, nieuw] = gehad.emplace(s.som, plek);
			s.plek = al->second;
			if (nieuw) {
				uit.write(p, static_cast<std::streamsize>(maat));
				plek += maat;
				samen += maat;
			}
			b.maat += maat;
			b.stukken.push_back(s);
			vanaf += maat;
		}
		if (!f.eof()) return klaag("halverwege niet te lezen: " + pad);
		b.som = heel.klaar();
		alles += b.maat;
		l.bestanden.push_back(b);
	}
	uit.close();
	if (!uit || !geschreven) return klaag("schrijven mislukt, is de schijf vol?");
	const std::string tekst = schrijf_lijst(l), naam = "lijst-" + l.versie + ".txt";
	Lijst terug;
	if (!lees_lijst(tekst, terug)) return klaag("de lijst klopt niet; bestaat " + l.start + "?");
	if (!schrijf_tekst(doel / naam, tekst) || !schrijf_tekst(doel / "versie.txt", std::to_string(l.tijd) + " " + l.versie + " " + naam + " " + som_van(tekst.data(), tekst.size()) + "\n")) return klaag("schrijven mislukt");
	printf("Versie %s: %zu bestanden, %.0f MB op de schijf, %.0f MB te downloaden\n", l.versie.c_str(), paden.size(), double(alles) / 1e6, double(samen) / 1e6);
	printf("Uitbrengen:");
	for (const std::string& d : delen) printf(" %s", d.c_str());
	printf(" %s versie.txt\n", naam.c_str());
	return 0;
}
