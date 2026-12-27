// Wat elke knop van het scherm Samen zeilen doet, en het intypen van je naam of een adres.
#include "samen_scherm.h"

#include <cstdlib>
#include <iterator>

#include "../wedstrijd/race_baan.h"
#include "gebied.h"

namespace vletspel {

namespace {
const char* const STREKEN[8] = {"noorden", "noordoosten", "oosten", "zuidoosten", "zuiden", "zuidwesten", "westen", "noordwesten"};
const char* const BANEN[wedstrijd::RACES] = {"Up-and-down", "Driehoek", "Rondje"};
constexpr int AFTELTIJD[] = {30, 60, 120, 180};
constexpr int PER_BLAD = 5;
}

std::string SamenKeuze::regel() const {
	std::string r;
	for (const int v : {gebied, bft, streek, static_cast<int>(race), static_cast<int>(zelf_start), baan, aftellen}) r += std::to_string(v) + " ";
	return r + naam;
}

void SamenKeuze::lees(const std::string& r) {
	int g[7];
	size_t i = 0;
	for (int& v : g) {
		const size_t k = r.find(' ', i);
		if (k == std::string::npos) return;
		v = std::atoi(r.substr(i, k - i).c_str());
		i = k + 1;
	}
	gebied = std::clamp(g[0], 0, static_cast<int>(std::size(GEBIEDEN)) - 1);
	bft = std::clamp(g[1], 2, 6);
	streek = std::clamp(g[2], 0, 7);
	race = g[3] != 0;
	zelf_start = g[4] != 0;
	baan = std::clamp(g[5], 0, wedstrijd::RACES - 1);
	aftellen = std::clamp(g[6], 10, 600);
	naam = net::nette_naam(r.substr(i), "");
}

void SamenScherm::naar(Wat w, int eerste_knop) {
	wat = w;
	t = 0.0;
	veld = NIETS;
	knoppen.nieuw(eerste_knop);
	if (w == LIJST && !zoeker.bezig()) zoeker.begin(spel.nu());
	if (w == DICHT || w == MEEDOEN) zoeker.stop();
}

void SamenScherm::open() {
	fout.clear();
	if (spel.aan()) return naar(MEEDOEN, VERDER);
	eerste = 0;
	naar(LIJST, spel.keuze.naam.empty() ? NAAM : MAAK);
}

std::vector<const net::Vindplaats*> SamenScherm::servers() const {
	std::vector<const net::Vindplaats*> uit;
	for (const net::Vindplaats& v : zoeker.gevonden) if (v.mag_openen) uit.push_back(&v);
	return uit;
}

/// Alle spellen die er nu zijn; de vaste van een server staan bovenaan.
std::vector<SamenScherm::Rij> SamenScherm::rijen() const {
	std::vector<Rij> uit;
	for (const net::Vindplaats& v : zoeker.gevonden)
		for (const net::Gevonden& g : v.spellen) uit.push_back({g, v.bijnaam});
	std::stable_sort(uit.begin(), uit.end(), [](const Rij& a, const Rij& b) { return a.g.vast != b.g.vast ? a.g.vast : a.g.ip + std::to_string(a.g.poort) < b.g.ip + std::to_string(b.g.poort); });
	return uit;
}

void SamenScherm::werk() {
	const double nu = spel.nu();
	if (wat == DICHT || wat == MEEDOEN || wat == NAMEN) {
		if (wat != DICHT && !spel.aan()) open();      // de verbinding viel weg terwijl je keek
		return;
	}
	zoeker.verder(nu);
	if (wat != WACHTEN) return;
	std::string ip, reden;
	int poort = 0;
	const net::Zoeker::Opent o = zoeker.opent(nu, ip, poort, reden);
	if (o == net::Zoeker::GELUKT) return spel.mee({ip, maak_sleutel, poort, spel.keuze.race ? 0 : spel.keuze.gebied});
	if (o == net::Zoeker::MIS) fout = reden;
	if (o == net::Zoeker::WACHT || spel.bezig()) return;
	if (spel.aan()) return dicht();
	if (fout.empty()) fout = spel.waarom;
	naar(LIJST, MAAK);
}

const std::vector<MeterDing>& SamenScherm::beeld(double breed, double dt, const SchermInvoer& in) {
	midden = breed * 0.5;
	t += dt;
	const auto alles = [&] {
		doek.uit.clear();
		knoppen.begin();
		teken();
	};
	alles();
	if (veld != NIETS && !in.klik) typ(in);
	else {
		if (veld != NIETS) klaar_met_typen();
		const int id = knoppen.verwerk(in);
		if (id >= 0) doe(id);
		else if (in.terug) doe(TERUG);
	}
	alles();
	return doek.uit;
}

void SamenScherm::typ(const SchermInvoer& in) {
	std::string& s = veld == NAAMVELD ? spel.keuze.naam : adres;
	for (int i = 0; i < in.wis && !s.empty(); i++) {
		while (s.size() > 1 && (static_cast<unsigned char>(s.back()) & 0xC0) == 0x80) s.pop_back();      // een letter kan meer bytes zijn
		s.pop_back();
	}
	if (veld == NAAMVELD) {
		// spaties aan het eind mogen nog even: er komt misschien een woord achteraan
		if (!in.getypt.empty()) s = in.getypt == " " && !s.empty() && s.size() < net::NAAM_MAX ? s + " " : net::nette_naam(s + in.getypt, "");
	} else {
		for (const char c : in.getypt) if (s.size() < 40 && c > 32 && c < 127) s += c;
	}
	if (in.ok || in.terug) {
		const bool ga = in.ok && veld == ADRESVELD;
		klaar_met_typen();
		if (ga) doe(ADRES);
	}
}

void SamenScherm::klaar_met_typen() {
	if (veld == NAAMVELD) {
		spel.keuze.naam = net::nette_naam(spel.keuze.naam, "");
		naam_mag();
	}
	veld = NIETS;
}

bool SamenScherm::naam_mag() {
	fout = spel.keur(spel.keuze.naam);
	return fout.empty();
}

bool SamenScherm::keus_er(int k) const {
	const bool race = spel.keuze.race;
	if (k == KAART) return !race;                       // de wedstrijdbanen liggen op de plas
	return (k != BAAN && k != AFTELLEN && k != STARTEN) || race;
}

std::string SamenScherm::keus_tekst(int k) const {
	const SamenKeuze& q = spel.keuze;
	switch (k) {
		case WAAR: {
			const auto s = servers();
			if (waar == 0 || waar > static_cast<int>(s.size())) return "Op deze wifi";
			const net::Vindplaats& v = *s[static_cast<size_t>(waar) - 1];
			return "Server " + (!v.bijnaam.empty() ? v.bijnaam : v.spellen.empty() ? v.ip : v.spellen.front().naam);
		}
		case SOORT: return q.race ? "Wedstrijd" : "Vrij zeilen";
		case KAART: return q.gebied == 0 ? "Kralingse Plas" : "Harderhaven";
		case KRACHT: return std::to_string(q.bft);
		case STREEK: return std::string("uit het ") + STREKEN[q.streek];
		case BAAN: return BANEN[q.baan];
		case AFTELLEN: return q.aftellen < 60 ? std::to_string(q.aftellen) + " seconden" : q.aftellen == 60 ? "1 minuut" : std::to_string(q.aftellen / 60) + " minuten";
		default: return q.zelf_start ? "Ik druk op start" : "Vanzelf";
	}
}

void SamenScherm::draai(int k) {
	SamenKeuze& q = spel.keuze;
	switch (k) {
		case WAAR: waar = (waar + 1) % (static_cast<int>(servers().size()) + 1); break;
		case SOORT: q.race = !q.race; break;
		case KAART: q.gebied = (q.gebied + 1) % static_cast<int>(std::size(GEBIEDEN)); break;
		case KRACHT: q.bft = q.bft >= 6 ? 2 : q.bft + 1; break;
		case STREEK: q.streek = (q.streek + 1) % 8; break;
		case BAAN: q.baan = (q.baan + 1) % wedstrijd::RACES; break;
		case AFTELLEN: {
			size_t i = 0;
			while (i < std::size(AFTELTIJD) && AFTELTIJD[i] <= q.aftellen) i++;
			q.aftellen = AFTELTIJD[i % std::size(AFTELTIJD)];
			break;
		}
		default: q.zelf_start = !q.zelf_start;
	}
}

std::string SamenScherm::openen(int plek) {
	const SamenKeuze& q = spel.keuze;
	net::Instellingen i;
	const std::string wie = net::nette_naam(q.naam);
	i.naam = (q.race ? "Race van " : "Spel van ") + wie;
	i.gebied = q.race ? 0 : q.gebied;
	i.race = q.race;
	i.wind = {static_cast<double>(q.bft), q.streek * 45.0};
	i.keus.soort = q.baan;
	i.keus.aftellen = q.aftellen;
	i.keus.zelf_start = q.zelf_start;
	const auto s = servers();
	naar(WACHTEN, TERUG);
	if (plek > 0 && plek <= static_cast<int>(s.size())) {
		i.sleutel = maak_sleutel = net::maak_sleutel();
		i.spelversie = net::SPELVERSIE;
		zoeker.open_spel(*s[static_cast<size_t>(plek) - 1], i, spel.nu());
		return "";
	}
	fout = spel.zet_open(i);
	if (!fout.empty()) naar(LIJST, MAAK);
	return fout;
}

void SamenScherm::doe(int id) {
	if (id != ADRES) fout.clear();
	if (id >= MELD) return meld_naam(id - MELD);
	if ((id >= GEVONDEN || id == MAAK || id == ADRES) && !naam_mag()) return;
	if (id >= GEVONDEN) {
		const auto r = rijen();
		const size_t nr = static_cast<size_t>(id - GEVONDEN);
		if (nr >= r.size()) return;
		const net::Gevonden& g = r[nr].g;
		if (g.spelversie != net::SPELVERSIE) fout = "Dit spel heeft een andere versie. Werk het spel bij.";
		else if (g.vol()) fout = "Dit spel is vol. Kies een ander spel.";
		else {
			naar(WACHTEN, TERUG);
			spel.mee({g.ip, "", g.poort, g.gebied});
		}
		return;
	}
	if (id >= KEUS) return draai(id - KEUS);
	const net::Wind& w = spel.klant.welkom.wind;
	switch (id) {
		case TERUG:
			if (wat == NIEUW) naar(LIJST, MAAK);
			else if (wat == NAMEN) naar(MEEDOEN, VERDER);
			else if (wat == WACHTEN) {
				spel.weg("");
				naar(LIJST, MAAK);
			} else dicht();
			break;
		case NAAM: veld = NAAMVELD; break;
		case ADRES: {
			if (wat == LIJST && adres.empty()) {
				veld = ADRESVELD;
				break;
			}
			SamenDoel d;
			if (!net::lees_adres(adres, d.ip, d.poort)) {
				fout = "Dat is geen goed adres. Het lijkt op 192.168.1.5";
				adres.clear();
				break;
			}
			naar(WACHTEN, TERUG);
			spel.mee(d);
			adres.clear();
			break;
		}
		case MAAK:
			waar = 0;
			naar(NIEUW, OPENEN);
			break;
		case MEER: eerste = eerste + PER_BLAD < rijen().size() ? eerste + PER_BLAD : 0; break;
		case OPENEN: openen(waar); break;
		case VERDER: dicht(); break;
		case NAMEN_OPEN: naar(NAMEN, TERUG); break;
		case WEG:
			spel.weg("");
			open();
			break;
		case START:
			spel.klant.wens({net::Wens::RACE_START, 0, 0.0, 0.0, 0});
			dicht();
			break;
		case OPNIEUW: spel.klant.wens({net::Wens::RACE_OPNIEUW, 0, 0.0, 0.0, 0}); break;
		case WIND_MIN: spel.kies_wind(std::max(1.0, w.bft - 1.0), w.van); break;
		case WIND_PLUS: spel.kies_wind(std::min(6.0, w.bft + 1.0), w.van); break;
		case WIND_OM: spel.kies_wind(w.bft, std::fmod(std::round(w.van / 45.0) * 45.0 + 45.0, 360.0)); break;
		default: break;
	}
}

}  // namespace vletspel
