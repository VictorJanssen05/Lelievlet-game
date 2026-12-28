// Bijwerken: stukken die er al zijn overnemen, de rest downloaden, alles nakijken en dan pas op zijn plek zetten.
#include "bijwerken.h"

#include <algorithm>
#include <chrono>
#include <fstream>
#include <map>
#include <set>
#include <thread>

#include "som.h"

namespace fs = std::filesystem;

namespace {

constexpr uint64_t PER_KEER = 16 * 1024 * 1024;      // zoveel in één verzoek
constexpr int POGINGEN = 6;
const char* const LIJST = "lijst.txt";

struct Plek {
	const Bestand* bestand;
	uint64_t vanaf;
	uint32_t maat;
};

bool lees_stuk(std::istream& f, uint64_t vanaf, uint32_t maat, std::string& uit) {
	uit.resize(maat);
	f.clear();
	f.seekg(static_cast<std::streamoff>(vanaf));
	return bool(f.read(uit.data(), maat));
}

bool zelfde(const fs::path& pad, const Bestand& b) {
	std::ifstream f(pad, std::ios::binary);
	uint64_t vanaf = 0;
	std::string inhoud;
	for (const Stuk& s : b.stukken) {
		if (!lees_stuk(f, vanaf, s.maat, inhoud) || som_van(inhoud.data(), inhoud.size()) != s.som) return false;
		vanaf += s.maat;
	}
	return bool(f);
}

// Virusscanners houden een nieuw bestand soms even vast: dan nog een paar keer proberen.
bool geduldig(const std::function<void(std::error_code&)>& doe) {
	std::error_code fout;
	for (int i = 0; i < 20; i++) {
		fout.clear();
		doe(fout);
		if (!fout) return true;
		std::this_thread::sleep_for(std::chrono::milliseconds(250));
	}
	return false;
}

// Haalt stukken die op internet achter elkaar staan in één keer op, en zet elk goed stuk op zijn plek in het bestand.
struct Ophaler {
	struct Vraag {
		const Stuk* stuk;
		uint64_t naar;
	};
	Bron& bron;
	const Lijst& lijst;
	std::ostream& uit;
	Voortgang& v;
	const std::function<void(uint64_t)>& klaar;
	std::vector<Vraag> rij;

	uint64_t nr(const Stuk& s) const { return lijst.deel ? s.plek / lijst.deel : 0; }
	bool past(const Stuk& s) const { return rij.empty() || (nr(*rij.front().stuk) == nr(s) && rij.back().stuk->plek + rij.back().stuk->maat == s.plek && s.plek + s.maat - rij.front().stuk->plek <= PER_KEER); }

	Uitslag haal() {
		size_t af = 0;
		for (int poging = 0; af < rij.size();) {
			const uint64_t begin = rij[af].stuk->plek, eind = rij.back().stuk->plek + rij.back().stuk->maat;
			const size_t eerst = af;
			std::string binnen;
			bool schrijffout = false;
			bron.haal(lijst.deel_naam(nr(*rij[af].stuk)), lijst.deel ? begin % lijst.deel : begin, eind - begin, [&](const char* p, size_t n) {
				v.gedownload += n;
				while (n > 0 && af < rij.size()) {
					const Stuk& s = *rij[af].stuk;
					const size_t deel = std::min<size_t>(n, s.maat - binnen.size());
					binnen.append(p, deel);
					p += deel;
					n -= deel;
					if (binnen.size() < s.maat) break;
					if (som_van(binnen.data(), binnen.size()) != s.som) return false;
					uit.seekp(static_cast<std::streamoff>(rij[af].naar));
					if (!uit.write(binnen.data(), static_cast<std::streamsize>(binnen.size()))) {
						schrijffout = true;
						return false;
					}
					klaar(s.maat);
					binnen.clear();
					af++;
				}
				return !(v.stop && v.stop());
			});
			if (schrijffout) return Uitslag::NIET_SCHRIJVEN;
			if (v.stop && v.stop()) return Uitslag::GESTOPT;
			if (af > eerst) poging = 0;
			else if (++poging >= POGINGEN) return Uitslag::NIET_BINNEN;
			if (af < rij.size() && v.wacht) v.wacht(poging);
		}
		rij.clear();
		return Uitslag::GOED;
	}
};

}  // namespace

bool MapBron::tekst(const std::string& naam, std::string& uit) { return lees_tekst(map / als_pad(naam), uit); }

bool MapBron::haal(const std::string& naam, uint64_t plek, uint64_t maat, const Naar& naar) {
	std::ifstream f(map / als_pad(naam), std::ios::binary);
	std::string blok;
	for (uint64_t gehad = 0; gehad < maat; gehad += blok.size()) {
		if (!lees_stuk(f, plek + gehad, static_cast<uint32_t>(std::min<uint64_t>(1024 * 1024, maat - gehad)), blok) || !naar(blok.data(), blok.size())) return false;
	}
	return true;
}

bool lees_versie(const fs::path& map, Lijst& uit) {
	std::string tekst;
	return lees_tekst(map / LIJST, tekst) && lees_lijst(tekst, uit);
}

bool staat_klaar(const fs::path& map) { return fs::exists(map / "nieuw" / LIJST); }

Uitslag zet_klaar(const fs::path& map, const Lijst& nieuw, Bron& bron, Voortgang& v, bool alles_nakijken) {
	Lijst oud;
	lees_versie(map, oud);
	std::map<std::string, Plek> hier;      // stukken die al op deze computer staan
	for (const Bestand& b : oud.bestanden) {
		uint64_t vanaf = 0;
		for (const Stuk& s : b.stukken) {
			hier.emplace(s.som, Plek{&b, vanaf, s.maat});
			vanaf += s.maat;
		}
	}
	std::vector<const Bestand*> nodig;
	uint64_t totaal = 0, klaar = 0, staat_al = 0;
	std::error_code fout;
	for (const Bestand& b : nieuw.bestanden) {
		const Bestand* o = oud.zoek(b.pad);
		const fs::path pad = map / als_pad(b.pad);
		if (o && o->som == b.som && fs::file_size(pad, fout) == b.maat && !fout && (!alles_nakijken || zelfde(pad, b))) continue;
		nodig.push_back(&b);
		totaal += b.maat;
		const uint64_t al = fs::file_size(map / "nieuw" / als_pad(b.pad), fout);
		if (!fout) staat_al += std::min(al, b.maat);
	}
	fs::create_directories(map / "nieuw", fout);
	if (fout) return Uitslag::NIET_SCHRIJVEN;
	const fs::space_info ruimte = fs::space(map, fout);
	if (!fout && ruimte.available < totaal - staat_al + 200 * 1024 * 1024) return Uitslag::GEEN_RUIMTE;
	const std::function<void(uint64_t)> erbij = [&](uint64_t n) {
		klaar += n;
		if (v.meld) v.meld(klaar, totaal);
	};

	for (const Bestand* b : nodig) {
		const fs::path doel = map / "nieuw" / als_pad(b->pad);
		fs::create_directories(doel.parent_path(), fout);
		if (!fs::exists(doel)) std::ofstream(doel, std::ios::binary);
		std::fstream f(doel, std::ios::binary | std::ios::in | std::ios::out);
		if (!f) return Uitslag::NIET_SCHRIJVEN;
		Ophaler op{bron, nieuw, f, v, erbij, {}};
		uint64_t naar = 0;
		std::string inhoud;
		for (const Stuk& s : b->stukken) {
			if (v.stop && v.stop()) return Uitslag::GESTOPT;
			bool goed = lees_stuk(f, naar, s.maat, inhoud) && som_van(inhoud.data(), inhoud.size()) == s.som;      // van de vorige keer
			f.clear();
			if (const auto h = hier.find(s.som); !goed && h != hier.end()) {
				std::ifstream van(map / als_pad(h->second.bestand->pad), std::ios::binary);
				goed = h->second.maat == s.maat && lees_stuk(van, h->second.vanaf, s.maat, inhoud) && som_van(inhoud.data(), inhoud.size()) == s.som;
				if (goed) {
					f.seekp(static_cast<std::streamoff>(naar));
					if (!f.write(inhoud.data(), s.maat)) return Uitslag::NIET_SCHRIJVEN;
				}
			}
			if (goed) erbij(s.maat);
			else {
				if (!op.past(s)) if (const Uitslag u = op.haal(); u != Uitslag::GOED) return u;
				op.rij.push_back({&s, naar});
			}
			naar += s.maat;
		}
		if (const Uitslag u = op.haal(); u != Uitslag::GOED) return u;
		f.close();
		if (!f) return Uitslag::NIET_SCHRIJVEN;
		fs::resize_file(doel, b->maat, fout);
		if (fout) return Uitslag::NIET_SCHRIJVEN;
	}
	return schrijf_tekst(map / "nieuw" / LIJST, schrijf_lijst(nieuw)) ? Uitslag::GOED : Uitslag::NIET_SCHRIJVEN;
}

bool plaats(const fs::path& map) {
	const fs::path klaar = map / "nieuw";
	Lijst nieuw, oud;
	std::error_code fout;
	if (!lees_versie(klaar, nieuw)) {
		fs::remove(klaar / LIJST, fout);
		return false;
	}
	lees_versie(map, oud);
	for (const Bestand& b : nieuw.bestanden) {
		const fs::path van = klaar / als_pad(b.pad), naar = map / als_pad(b.pad);
		if (!fs::exists(van)) continue;      // niet veranderd, of de vorige keer al verplaatst
		fs::create_directories(naar.parent_path(), fout);
		if (!geduldig([&](std::error_code& f) { fs::rename(van, naar, f); })) {
			// een programma dat nog draait (de starter zelf) mag je niet overschrijven, wel een andere naam geven
			fs::path opzij = naar;
			opzij += ".oud";
			fs::remove(opzij, fout);
			fs::rename(naar, opzij, fout);
			if (fout) return false;
			fs::rename(van, naar, fout);
			if (fout) return false;
		}
	}
	std::set<std::string> blijft;
	for (const Bestand& b : nieuw.bestanden) blijft.insert(b.pad);
	for (const Bestand& b : oud.bestanden) if (!blijft.count(b.pad)) fs::remove(map / als_pad(b.pad), fout);
	if (!geduldig([&](std::error_code& f) { fs::rename(klaar / LIJST, map / LIJST, f); })) return false;
	fs::remove_all(klaar, fout);
	return true;
}

void verwijder(const fs::path& map) {
	Lijst l;
	std::error_code fout;
	if (!lees_versie(map, l)) return;
	std::set<fs::path> mappen;
	for (const Bestand& b : l.bestanden) {
		const fs::path pad = map / als_pad(b.pad);
		geduldig([&](std::error_code& f) { fs::remove(pad, f); });
		fs::path opzij = pad;
		opzij += ".oud";
		fs::remove(opzij, fout);
		for (fs::path m = pad.parent_path(); m != map && m.has_relative_path(); m = m.parent_path()) mappen.insert(m);
	}
	fs::remove_all(map / "nieuw", fout);
	fs::remove(map / LIJST, fout);
	for (auto m = mappen.rbegin(); m != mappen.rend(); ++m) fs::remove(*m, fout);      // alleen als hij leeg is, de diepste eerst
	fs::remove(map, fout);
}
