// Lelievlet.exe: installeert het spel, werkt het bij en start het. Zie ../LEESMIJ.md.
//   /stil  zonder venster      /map=<map>  ergens anders      /bron=<adres of map>  andere plek om te downloaden
//   /niet-starten      /herstel  alles nakijken      /verwijderen
// Alles wat met een - begint gaat door naar het spel (-kwaliteit=laag).
#include "venster.h"

#include <shellapi.h>

#include <memory>

#include "plek.h"
#include "som.h"
#include "web.h"

namespace fs = std::filesystem;

namespace {

const char* const NAKIJKEN = "herstel.txt";      // staat dit er, dan kijkt de volgende start alles na
const char* const INTERNET = "https://github.com/VictorJanssen05/Lelievlet-game/releases/download/unreal/";

struct Starter {
	Venster scherm;
	fs::path map = spelmap();
	std::wstring bron;
	bool starten = true, herstel = false, weg = false;
	std::vector<std::wstring> voor_het_spel;
	int code = 0;

	void lees(int n, wchar_t** arg);
	void doe();
	void verwijderen();
	bool werk_bij(const Lijst& nu);
	bool haal_versie(Bron& b, const Lijst& nu, Lijst& uit, bool& bereikt);
	void start();
	void mis(const std::wstring& zin) {
		code = 1;
		scherm.fout(zin);
	}
};

std::wstring mb(uint64_t bytes) { return std::to_wstring((bytes + 999999) / 1000000); }
std::wstring breed(const std::string& s) { return std::wstring(s.begin(), s.end()); }

void Starter::lees(int n, wchar_t** arg) {
	for (int i = 1; i < n; i++) {
		const std::wstring a = arg[i];
		if (a == L"/stil") scherm.stil = true;
		else if (a.rfind(L"/map=", 0) == 0) map = fs::absolute(a.substr(5));
		else if (a.rfind(L"/bron=", 0) == 0) bron = a.substr(6);
		else if (a == L"/niet-starten") starten = false;
		else if (a == L"/herstel") herstel = true;
		else if (a == L"/verwijderen") weg = true;
		else voor_het_spel.push_back(a);
	}
}

bool Starter::haal_versie(Bron& b, const Lijst& nu, Lijst& uit, bool& bereikt) {
	std::string tekst;
	Uitgave u;
	bereikt = b.tekst("versie.txt", tekst) && lees_uitgave(tekst, u);
	if (!bereikt || (u.tijd <= nu.tijd && !herstel)) return false;
	bereikt = b.tekst(u.lijst, tekst) && som_van(tekst.data(), tekst.size()) == u.som && lees_lijst(tekst, uit);
	return bereikt;
}

// true: het spel dat er staat mag starten
bool Starter::werk_bij(const Lijst& nu) {
	const bool eerste = nu.tijd == 0;
	std::unique_ptr<Bron> b;
	std::error_code fout;
	const fs::path hiernaast = zelf().parent_path();
	if (bron.rfind(L"http", 0) == 0) b = std::make_unique<WebBron>(std::string(bron.begin(), bron.end()));
	else if (!bron.empty()) b = std::make_unique<MapBron>(bron);
	else if (eerste && fs::exists(hiernaast / "versie.txt", fout)) b = std::make_unique<MapBron>(hiernaast);      // usb-stick
	else b = std::make_unique<WebBron>(INTERNET);
	scherm.zeg(eerste ? L"Het spel opzoeken..." : L"Kijken of er een nieuwe versie is...");
	if (!eerste) scherm.knop(L"Meteen spelen");
	Lijst nieuw;
	bool bereikt = false;
	if (!haal_versie(*b, nu, nieuw, bereikt)) {
		if (!eerste) return !scherm.dicht();
		if (!scherm.dicht()) mis(bereikt ? L"Er is geen spel om te installeren." : L"Het spel is nu niet te downloaden. Kijk of je internet hebt en probeer het later nog eens.");
		return false;
	}
	if (scherm.gestopt()) return !eerste && !scherm.dicht();
	Voortgang v;
	const std::wstring wat = (eerste ? L"Lelievlet installeren (versie " : L"Bijwerken naar versie ") + breed(nieuw.versie) + (eerste ? L")" : L"");
	scherm.zeg(wat);
	v.stop = [this] { return scherm.gestopt(); };
	uint64_t laatst = 0;
	v.meld = [&](uint64_t klaar, uint64_t totaal) {
		scherm.balk(klaar, totaal);
		if (klaar / 1000000 == laatst && klaar < totaal) return;
		laatst = klaar / 1000000;
		if (!scherm.stil) scherm.zeg(wat + L"\n" + mb(klaar) + L" van " + mb(totaal) + L" MB");
	};
	v.wacht = [&](int poging) {
		scherm.zeg(L"Het internet hapert. Nog een keer proberen...");
		for (int i = 0; i < 10 * poging && !scherm.gestopt(); i++) Sleep(200);
	};
	const Uitslag u = zet_klaar(map, nieuw, *b, v, herstel);
	scherm.knop(L"");
	if (scherm.stil) scherm.zeg(L"gedownload " + mb(v.gedownload) + L" MB");
	if (u == Uitslag::GOED) return true;
	if (scherm.dicht()) return false;
	if (u != Uitslag::GESTOPT || eerste) {
		mis(u == Uitslag::GEEN_RUIMTE ? L"Er is te weinig ruimte op de schijf. Maak wat ruimte vrij en probeer het nog eens."
			: u == Uitslag::NIET_SCHRIJVEN ? L"Het spel kan niet op de schijf gezet worden. Is de schijf vol?"
			: L"Het downloaden is niet gelukt. Start dit programma nog eens, dan gaat het verder waar het was.");
	}
	return !eerste;
}

void Starter::start() {
	Lijst l;
	if (!lees_versie(map, l)) return mis(L"Het spel staat niet goed op deze computer. Start dit programma nog eens.");
	const fs::path programma = map / als_pad(l.start);
	if (!begin(programma, voor_het_spel, programma.parent_path())) {
		schrijf_tekst(map / NAKIJKEN, "");
		mis(L"Het spel start niet. Open Lelievlet nog een keer, dan wordt het hersteld.");
	}
}

void Starter::doe() {
	std::error_code fout;
	fs::create_directories(map, fout);
	if (fout) return mis(L"De map voor het spel kan niet gemaakt worden.");
	const fs::path opzij = map / L"Lelievlet.exe.oud";
	fs::remove(opzij, fout);
	herstel = herstel || fs::exists(map / NAKIJKEN, fout);
	Lijst nu;
	lees_versie(map, nu);
	const bool bezig = nu.tijd > 0 && draait(map / als_pad(nu.start));      // twee keer openen kan, maar dan niet bijwerken
	if (!bezig) {
		if (staat_klaar(map)) plaats(map);      // de vorige keer onderbroken
		nu = Lijst();
		lees_versie(map, nu);
		if (!werk_bij(nu)) return;
		fs::remove(map / NAKIJKEN, fout);
		if (staat_klaar(map)) {
			scherm.zeg(L"Op zijn plek zetten...");
			if (!plaats(map)) return mis(L"Bijwerken is niet gelukt. Sluit het spel en start dit programma nog eens.");
			lees_versie(map, nu);
			uint64_t bytes = 0;
			for (const Bestand& b : nu.bestanden) bytes += b.maat;
			if (map == spelmap()) meld_aan(map, nu.versie, bytes);
			scherm.zeg(L"Klaar: versie " + breed(nu.versie));
		}
	}
	if (starten) start();
}

void Starter::verwijderen() {
	Lijst l;
	lees_versie(map, l);
	const fs::path hier = zelf();
	if (hier.parent_path() == map) {      // een programma kan zichzelf niet weggooien: een kopie doet het werk
		if (!scherm.vraag(L"Lelievlet van deze computer halen?\nJe voortgang en je eigen vlet blijven bewaard.")) return;
		const fs::path kopie = fs::temp_directory_path() / L"Lelievlet-verwijderen.exe";
		std::error_code fout;
		fs::copy_file(hier, kopie, fs::copy_options::overwrite_existing, fout);
		if (fout || !begin(kopie, {L"/verwijderen", L"/stil", L"/map=" + map.wstring()}, kopie.parent_path())) mis(L"Verwijderen is niet gelukt.");
		return;
	}
	if (l.tijd > 0 && draait(map / als_pad(l.start))) return mis(L"Sluit eerst het spel.");
	Sleep(500);      // tot de starter waar dit een kopie van is, gestopt is
	verwijder(map);
	if (map == spelmap()) meld_af();
}

}  // namespace

int WINAPI WinMain(HINSTANCE programma, HINSTANCE, LPSTR, int) {
	int n = 0;
	wchar_t** arg = CommandLineToArgvW(GetCommandLineW(), &n);
	Starter s;
	s.lees(n, arg);
	LocalFree(arg);
	CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
	const HANDLE een = CreateMutexW(nullptr, FALSE, L"Lelievlet-starter");      // niet twee keer tegelijk installeren
	if (WaitForSingleObject(een, s.scherm.stil ? 60000 : 0) == WAIT_TIMEOUT) return 0;
	if (s.weg) s.verwijderen();
	else s.scherm.draai(programma, [&s] {
		try {
			s.doe();
		} catch (const std::exception&) {      // een schijf die wegvalt, een map op slot
			s.mis(L"Er ging iets mis met de schijf. Start dit programma nog eens.");
		}
	});
	if (s.scherm.stil && !s.weg) schrijf_tekst(s.map / "starter.log", s.scherm.logboek);
	CoUninitialize();
	return s.code;
}
