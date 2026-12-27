// Test zonder Windows en zonder internet: installeren, bijwerken, afgebroken en kapotte downloads, verwijderen.  sh unreal/installatie/test.sh
#include <cstdio>
#include <fstream>

#include "bijwerken.h"
#include "som.h"

namespace fs = std::filesystem;

namespace {
int fouten = 0;
void check(bool goed, const char* wat) {
	printf("%s: %s\n", goed ? "PASS" : "FAIL", wat);
	fouten += !goed;
}
struct Slecht : MapBron {      // valt weg na een aantal bytes, of levert onzin
	using MapBron::MapBron;
	uint64_t over = ~0ull;
	bool onzin = false;
	bool haal(const std::string& naam, uint64_t plek, uint64_t maat, const Naar& naar) override {
		return MapBron::haal(naam, plek, maat, [&](const char* p, size_t n) {
			if (n > over) return false;
			over -= n;
			return onzin ? naar(std::string(n, 'x').data(), n) : naar(p, n);
		});
	}
};
Lijst lijst_van(Bron& b) {
	std::string t;
	Uitgave u;
	Lijst l;
	check(b.tekst("versie.txt", t) && lees_uitgave(t, u) && b.tekst(u.lijst, t) && som_van(t.data(), t.size()) == u.som && lees_lijst(t, l), "versie.txt en de lijst kloppen");
	return l;
}
bool gelijk(const fs::path& map, const Lijst& l, const fs::path& bron) {
	for (const Bestand& b : l.bestanden) {
		std::string een, twee;
		if (!lees_tekst(map / als_pad(b.pad), een) || !lees_tekst(bron / als_pad(b.pad), twee) || een != twee) return false;
	}
	return true;
}
}  // namespace

int main(int, char** arg) {      // <map met spel1, spel2, uit1 en uit2>
	const fs::path w = arg[1], map = w / als_pad("ge\xc3\xafnstalleerd");
	check(som_van("abc", 3) == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad", "SHA-256 klopt");
	for (const char* p : {"../weg", "a/../b", "/etc/x", "C:/x", "a\\b", "a//b", "", "a/."}) check(!veilig_pad(p), "een pad buiten de map mag niet");
	check(veilig_pad("LelievletUnreal/Content/Paks/a b.ucas"), "een gewoon pad mag wel");
	Slecht een(w / "uit1"), twee(w / "uit2");
	const Lijst l1 = lijst_van(een), l2 = lijst_van(twee);
	Voortgang v;
	een.over = 9 * 1024 * 1024;
	check(zet_klaar(map, l1, een, v) == Uitslag::NIET_BINNEN && !staat_klaar(map), "internet valt weg: er staat niets klaar");
	een.over = ~0ull;
	const uint64_t eerder = v.gedownload;
	v.gedownload = 0;
	check(zet_klaar(map, l1, een, v) == Uitslag::GOED && staat_klaar(map), "tweede keer lukt het");
	uint64_t alles = 0;
	for (const Bestand& b : l1.bestanden) alles += b.maat;
	check(eerder > 0 && v.gedownload < alles - eerder / 2, "en gaat hij verder waar hij was");
	check(plaats(map) && gelijk(map, l1, w / "spel1") && !fs::exists(map / "nieuw"), "versie 1 staat er helemaal");
	fs::create_directories(map / "LelievletUnreal/Saved");
	std::ofstream(map / "LelievletUnreal/Saved/eigen.txt") << "van de speler";

	twee.onzin = true;
	check(zet_klaar(map, l2, twee, v) == Uitslag::NIET_BINNEN && gelijk(map, l1, w / "spel1"), "kapotte download: de oude versie blijft heel");
	twee.onzin = false;
	v = Voortgang();
	bool stop = false;
	v.stop = [&] { return stop; };
	v.meld = [&](uint64_t, uint64_t) { stop = true; };
	check(zet_klaar(map, l2, twee, v) == Uitslag::GESTOPT, "stoppen kan halverwege");
	v = Voortgang();
	fs::remove_all(map / "nieuw");
	check(zet_klaar(map, l2, twee, v) == Uitslag::GOED, "bijwerken lukt");
	printf("      gedownload: %.1f MB van %.1f MB\n", double(v.gedownload) / 1e6, double(alles) / 1e6);
	check(v.gedownload < alles / 5, "bijwerken haalt alleen op wat anders is");
	// stroom valt uit terwijl de bestanden verplaatst worden
	const Bestand& eerste = l2.bestanden.front();
	if (fs::exists(map / "nieuw" / als_pad(eerste.pad))) fs::rename(map / "nieuw" / als_pad(eerste.pad), map / als_pad(eerste.pad));
	check(staat_klaar(map) && plaats(map) && gelijk(map, l2, w / "spel2"), "een onderbroken plaatsing wordt afgemaakt");
	check(!fs::exists(map / "oud.txt"), "een bestand dat niet meer meedoet is weg");
	Lijst nu;
	check(lees_versie(map, nu) && nu.versie == l2.versie, "het nummer is dat van versie 2");
	{
		std::fstream f(map / "groot.bin", std::ios::binary | std::ios::in | std::ios::out);
		f.seekp(3000000);
		f << "kapot";
	}
	v = Voortgang();
	check(zet_klaar(map, l2, twee, v, true) == Uitslag::GOED && plaats(map) && gelijk(map, l2, w / "spel2") && v.gedownload < 3 * GROOTSTE_STUK, "herstellen haalt alleen het kapotte stuk op");
	verwijder(map);
	check(!fs::exists(map / "groot.bin") && !fs::exists(map / "lijst.txt") && fs::exists(map / "LelievletUnreal/Saved/eigen.txt"), "verwijderen laat alleen het eigen werk van de speler staan");
	printf("%d fout\n", fouten);
	return fouten > 0;
}
