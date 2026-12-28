// Een spel ingaan of zelf openen, het wachten daarop, en wat je ziet als het niet lukt: waarom, wat je kunt proberen, en een knop om het nog
// eens te doen.
#include "samen_scherm.h"

namespace vletspel {

using namespace kleur;

namespace {
constexpr double X = 36.0, B = 542.0;
constexpr double ZOEK = 5.0;             // s: zo lang zeggen we alleen dat we zoeken
constexpr double KIJK_ELKE = 5.0;        // s tussen twee keer kijken op welke wifi we zitten
const char* const HIER = "127.0.0.1";

/// Voorkomt dat het spel lang naar een woord zoekt dat nooit een adres kan zijn.
bool lijkt_adres(const std::string& ip) {
	if (ip.find_first_not_of("0123456789.") != std::string::npos) return ip.find('.') != std::string::npos || ip == "localhost";
	int delen = 0;
	for (size_t i = 0; i <= ip.size();) {
		const size_t k = std::min(ip.find('.', i), ip.size());
		if (k == i || k - i > 3 || std::stoi(ip.substr(i, k - i)) > 255) return false;
		delen++;
		i = k + 1;
	}
	return delen == 4;
}
}

void SamenScherm::ga(const SamenDoel& d, const std::string& naam) {
	poging = {d, naam, -1};
	naar(WACHTEN, TERUG);
	spel.mee(d);
}

void SamenScherm::wacht(const SamenDoel& d) {
	poging = {d, "", -1};
	naar(WACHTEN, TERUG);
}

void SamenScherm::ga_naar_adres() {
	if (adres.empty() || !naam_mag()) return;
	SamenDoel d;
	if (!net::lees_adres(adres, d.ip, d.poort) || !lijkt_adres(d.ip)) {
		fout = "Dat adres klopt niet. Een adres ziet er zo uit: 192.168.1.5";
		return;
	}
	ga(d, "");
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
	const bool ver = plek > 0 && plek <= static_cast<int>(s.size());
	poging = {{}, i.naam, ver ? plek : 0};
	fout.clear();
	naar(WACHTEN, TERUG);
	if (ver) {
		i.sleutel = maak_sleutel = net::maak_sleutel();
		i.spelversie = net::SPELVERSIE;
		zoeker.open_spel(*s[static_cast<size_t>(plek) - 1], i, spel.nu());
		return "";
	}
	const std::string reden = spel.zet_open(i);
	if (!reden.empty()) mislukt(reden);
	return reden;
}

void SamenScherm::werk() {
	const double nu = spel.nu();
	if (wat == DICHT || wat == MEEDOEN || wat == NAMEN || wat == STOPPEN) {
		if (wat != DICHT && !spel.aan()) {      // de verbinding viel weg terwijl je keek
			open();
			fout = spel.waarom;
		}
		return;
	}
	zoeker.verder(nu);
	if (wat != WACHTEN) return;
	std::string ip, reden;
	int poort = 0;
	const net::Zoeker::Opent o = zoeker.opent(nu, ip, poort, reden);
	if (o == net::Zoeker::GELUKT) {
		poging.doel = {ip, maak_sleutel, poort, spel.keuze.race ? 0 : spel.keuze.gebied};
		poging.plek = -1;
		return spel.mee(poging.doel);
	}
	if (o == net::Zoeker::MIS) return mislukt(reden);
	if (o == net::Zoeker::WACHT || spel.bezig()) return;
	if (spel.aan()) return dicht();
	mislukt(spel.waarom);
}

void SamenScherm::mislukt(const std::string& reden) {
	fout = reden.empty() ? "Er ging iets mis." : reden;
	naar(MISLUKT, kan_nog_eens() ? NOG_EENS : TERUG);
}

/// Een spel dat we zelf op deze computer openden is weg zodra het mislukt; na het laden van een andere kaart weten we de keuze niet meer.
bool SamenScherm::kan_nog_eens() const { return poging.plek >= 0 || (!poging.doel.ip.empty() && !(poging.doel.ip == HIER && !poging.doel.sleutel.empty())); }

void SamenScherm::nog_eens() {
	if (poging.plek >= 0) openen(poging.plek);
	else ga(SamenDoel(poging.doel), std::string(poging.naam));
}

const std::string& SamenScherm::eigen_adres() {
	if (spel.nu() - thuis_t < KIJK_ELKE) return thuis;
	thuis_t = spel.nu();
	const auto alle = net::eigen_adressen();
	thuis = alle.empty() ? "" : alle.front();
	return thuis;
}

void SamenScherm::teken_wachten() {
	const bool zelf = poging.plek >= 0 || !poging.doel.sleutel.empty();
	doek.tekst(X + 8, 26, zelf ? "Spel openen" : "Meedoen", WIT, 52);
	const std::string wat_ = zelf ? "Je spel gaat open" : poging.naam.empty() ? "We zoeken het spel op" : "Je gaat naar " + poging.naam;
	const double y = 130.0 + doek.blok(X + 8, 130, B - 16, wat_ + std::string(static_cast<size_t>(std::fmod(t * 2.0, 4.0)), '.'), WIT, 32);
	if (t > 3.0) doek.blok(X + 8, y + 16.0, B - 16, "Dit duurt hooguit tien tellen.", DIM, 26);
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Stoppen", "terug");
}

void SamenScherm::teken_mislukt() {
	const bool zelf = poging.plek >= 0 || !poging.doel.sleutel.empty(), getypt = !zelf && poging.naam.empty() && !adres.empty() && !spel.klant.geweigerd;
	doek.blok(X + 8, 26, B, zelf ? "Openen lukt niet" : "Meedoen lukt niet", WIT, 48);
	double y = 122.0 + doek.blok(X + 8, 122, B - 16, fout, GEEL, 32) + 28.0;
	// zei het spel zelf nee, dan is er met de wifi niets mis
	if (!zelf && !spel.klant.geweigerd) {
		std::vector<std::string> tips;
		if (eigen_adres().empty()) tips = {"Je computer lijkt niet op een wifi te zitten. Zet de wifi aan."};
		else {
			tips = {"Staat het spel van de ander nog open?", "Zitten jullie op dezelfde wifi?"};
			if (getypt) tips.push_back("Heb je het adres goed getypt? Je typte " + adres);
			tips.push_back("Vraagt Windows iets bij de ander? Kies daar Toestaan.");
		}
		doek.tekst(X + 8, y, "Kijk dit na", WIT, 28);
		y += 48.0;
		for (const std::string& tip : tips) {
			doek.vak(X + 10, y + 12, 10, 10, GEEL, 5.0);
			y += doek.blok(X + 36, y, B - 44, tip, DIM, 26) + 14.0;
		}
	}
	if (kan_nog_eens()) knoppen.knop(doek, NOG_EENS, X, getypt ? 790 : 878, B, 92, "Nog eens proberen", "bocht", Knoppen::HOOFD, 34);
	if (getypt) knoppen.knop(doek, ADRES, X, 896, B, 72, "Adres verbeteren", "", Knoppen::GEWOON, 28);
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Naar alle spellen", "terug");
}

/// De lijst is leeg; geeft terug waar het eronder verder gaat.
double SamenScherm::teken_geen_spel(double y) {
	if (zoeker.al(spel.nu()) < ZOEK && !zoeker.andere_versie(spel.nu())) return y + doek.blok(X + 8, y, B - 16, "Spellen zoeken...", DIM, 28) + 20.0;
	if (const int v = zoeker.andere_versie(spel.nu())) return y + doek.blok(X + 8, y, B - 16, "Er is een spel, maar je kunt er nog niet bij. " + net::versie_zin(std::to_string(net::VERSIE), std::to_string(v)), GEEL, 28) + 20.0;
	if (eigen_adres().empty()) return y + doek.blok(X + 8, y, B - 16, "Je computer lijkt niet op een wifi te zitten. Zet de wifi aan, dan zoeken we vanzelf verder.", GEEL, 28) + 20.0;
	y += doek.blok(X + 8, y, B - 16, "Er is nog geen spel. Zo begin je samen:", WIT, 28) + 16.0;
	const char* const stappen[] = {"Ga allemaal op dezelfde wifi.", "Een van jullie kiest Zelf een spel openen.", "Bij de anderen komt het spel hier vanzelf te staan.", "Zie je het niet? Vraag het adres en typ het hieronder in."};
	for (int i = 0; i < 4; i++) {
		doek.tekst(X + 8, y, std::to_string(i + 1), GEEL, 28);
		y += doek.blok(X + 44, y, B - 52, stappen[i], DIM, 26) + 14.0;
	}
	return y;
}

}  // namespace vletspel
