// Klikt een wedstrijd open en vaart hem: aftellen, tegenstanders in beeld en in de weg, plaats en uitslag.
#include <cmath>
#include <cstdio>

#include "vlet_spel.h"

using namespace vletspel;

int test_wedstrijd(VletSpel& s) {
	int mis = 0;
	Punt doel;
	const auto kijk = [&](bool goed, const char* wat) {
		if (!goed) mis++;
		std::printf("%s wedstrijd: %s\n", goed ? "[GOED]" : "[FOUT]", wat);
	};
	const auto staat_er = [&](const std::string& zoek) {
		std::string alles;
		for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) alles += d.tekst + " ";
		return alles.find(zoek) != std::string::npos;
	};
	const auto klik = [&](const std::string& naam) {
		SchermInvoer in;
		in.klik = true;
		for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) {
			if (d.tekst.rfind(naam, 0) != 0) continue;
			in.x = d.punten[0];
			in.y = d.punten[1] + 10.0;
		}
		s.scherm(1920, 1.0 / 60.0, in, false, 1, 0);
	};
	const auto vaar = [&](double seconden) {
		for (int i = 0; i < seconden * 60 && !s.scherm_open(); i++) {
			s.verder(1.0 / 60.0, {});
			s.scherm(1920, 1.0 / 60.0, {}, false, 1, 0);
		}
	};
	const std::string was = s.voortgang();
	s.open_parkoersen();
	klik("Wedstrijd");
	kijk(staat_er("Olympische driehoek") && staat_er("Up-and-down") && staat_er("Rondje"), "drie banen in de lijst");
	klik("Olympische driehoek");
	kijk(staat_er("Tegen 2 boten") && !staat_er("Doe het voor"), "uitleg met het aantal boten");
	klik("Tegen 2");
	kijk(staat_er("Tegen 3 boten") && s.anderen().empty(), "een tik geeft een boot erbij");
	klik("Geen voorsprong");
	klik("Zelf varen");
	vaar(50);
	const bool wacht = !staat_er("Nu mogen");
	vaar(41);
	kijk(wacht && staat_er("Nu mogen de andere boten ook!"), "een minuut voorsprong: de anderen starten later");
	s.pauzeer_les();
	klik("Uitleg en kaart");
	klik("1 minuut");
	klik("2 minuten");
	kijk(staat_er("Geen voorsprong"), "en weer zonder voorsprong");
	klik("Zelf varen");
	vaar(1);
	kijk(s.anderen().size() == 3 && staat_er("tot de toeter"), "drie boten achter de lijn, en aftellen");
	bool los = true, heel = true;
	for (const AndereBoot& a : s.anderen()) {
		los &= std::hypot(a.boot.plek.x - s.boot().plek.x, a.boot.plek.z - s.boot().plek.z) > 5.0;
		for (const Zeil& z : a.zeil) for (const Punt& p : z.punten) heel &= std::isfinite(p.x) && std::fabs(p.x) < 4.0 && p.y > 0.2 && p.y < 7.0 && std::fabs(p.z) < 4.0;
	}
	kijk(!staat_er("Start!") && !s.meters().toeter, "nog geen toeter");
	kijk(los, "niemand ligt op een ander");
	kijk(heel, "hun zeilen hebben een gewone maat");
	// de eigen fok en de fok van een ander horen op dezelfde plek vast te zitten
	const Punt e = s.zeil(1).punten.front(), a = s.anderen()[0].zeil[1].punten.front();
	kijk(std::hypot(e.x - a.x, e.y - a.y) < 0.1, "de fok zit op dezelfde plek vast");
	const Punt eg = s.zeil(0).punten.back(), ag = s.anderen()[0].zeil[0].punten.back();
	std::printf("       top van het grootzeil: %.2f %.2f en %.2f %.2f\n", eg.x, eg.y, ag.x, ag.y);
	int cijfers = 0, toeters = 0, starts = 0;
	for (int i = 0; i < 1920; i++) {      // aftellen duurt een halve minuut
		vaar(1.0 / 60.0);
		for (const MeterDing& d : s.scherm(1920, 0.0, {}, false, 1, 0)) {
			if (d.maat < 100.0f) continue;
			cijfers += d.tekst == "1" || d.tekst == "2" || d.tekst == "3";
			starts += d.tekst == "Start!";
		}
		toeters += s.meters().toeter;
	}
	kijk(std::abs(cijfers - 180) < 4 && std::abs(starts - 90) < 4 && std::abs(toeters - 72) < 4, "3, 2, 1, Start! groot in beeld, met een toeter");
	kijk(staat_er("1e") && staat_er("4e") && staat_er("Hercules"), "na de toeter staat de stand in beeld");
	Invoer weer;
	weer.opnieuw = true;
	s.verder(1.0 / 60.0, weer);
	kijk(s.anderen().size() == 3 && !staat_er("tot de toeter") && staat_er("1e"), "R begint een wedstrijd niet opnieuw, hij loopt door");
	s.pauzeer_les();
	klik("Ander parkoers");
	klik("Terug");
	kijk(!s.lessen_open() && s.anderen().empty(), "terug naar gewoon varen, de boten zijn weg");
	kijk(s.voortgang() == was, "niet gefinisht telt niet");
	s.begin_parkoers("T1-01", false);
	vaar(6);
	const auto tip = [&] { return s.meters().zeiltip == ZeilTip::IN_WIND_LINKS || s.meters().zeiltip == ZeilTip::IN_WIND_RECHTS; };
	bool stil = false;
	for (int i = 0; i < 60 * 90 && !stil; i++) {      // boeg in de wind, met de fok los
		Invoer in;
		in.grootschoot = -1.0;
		in.fokkenschoot = 1.0;
		in.roer = std::fmax(-1.0, std::fmin(1.0, s.meters().wind_hoek / 10.0));
		s.verder(1.0 / 60.0, in);
		stil = tip();
	}
	kijk(stil, "stil in de wind tijdens een parkoers: een tip");
	s.begin_parkoers("T1-01", false);
	vaar(6);
	kijk(!tip(), "opnieuw begonnen: geen tip");
	// bij een steiger staat er op tijd wat je moet doen; de boot vaart er recht op af
	const auto zegt = [&](const std::string& zin, bool strijk) {
		for (int i = 0; i < 60 * 200; i++) {
			Invoer in;
			in.automaat = s.doel(doel);
			in.hijs_groot = strijk && i == 0;
			in.koers_doel = zeil::fposmod(zeil::rad_to_deg(std::atan2(doel.x - s.boot().plek.x, s.boot().plek.z - doel.z)), 360.0);
			s.verder(1.0 / 60.0, in);
			if (i % 30 == 0 && staat_er(zin)) return true;
		}
		return false;
	};
	s.begin_parkoers("T2-02", false);
	kijk(zegt("Strijk het grootzeil: ", false), "lager wal: grootzeil neer");
	kijk(zegt("Strijk ook de fok: ", true), "en daarna de fok");
	// hoger wal: eerst ernaartoe, en dan drijft hij weg
	s.begin_parkoers("T2-01", false);
	bool losgooien = false, opnieuw = false;
	double dichtst = 1e9;
	for (int i = 0; i < 60 * 150 && !opnieuw; i++) {
		Invoer in;
		if (i == 0) in.zet = {{Zet::GROOT, 0.21}, {Zet::FOK, 0.21}};
		in.automaat = s.doel(doel);
		if (i > 60 * 20) dichtst = std::fmin(dichtst, std::hypot(doel.x - s.boot().plek.x, doel.z - s.boot().plek.z));
		in.koers_doel = dichtst < 13.0 ? 90.0 : i < 60 * 15 ? 330.0 : zeil::fposmod(zeil::rad_to_deg(std::atan2(doel.x - s.boot().plek.x, s.boot().plek.z - doel.z)) + 6.0, 360.0);
		s.verder(1.0 / 60.0, in);
		if (i % 30 != 0) continue;
		losgooien = losgooien || staat_er("Zeilen los: ");
		opnieuw = staat_er("Niet gelukt? Begin opnieuw: ");
	}
	kijk(losgooien && opnieuw && dichtst < 13.0, "hoger wal: zeilen los, en na een mislukte poging opnieuw beginnen");
	s.begin_parkoers("T1-01", false);
	vaar(6);
	const Houding daar = s.boot();
	const double vaart = s.meters().vaart_ms;
	s.pauzeer_les();
	klik("Stoppen en vrij");
	kijk(!s.lessen_open() && s.vrij_verder() && std::hypot(s.boot().plek.x - daar.plek.x, s.boot().plek.z - daar.plek.z) < 0.1, "stoppen en vrij zeilen: de boot blijft waar hij is");
	for (int i = 0; i < 300; i++) s.verder(1.0 / 60.0, {});
	const double ver = std::hypot(s.boot().plek.x - daar.plek.x, s.boot().plek.z - daar.plek.z);
	kijk(vaart > 0.3 && ver > 2.0 && ver < 20.0 && !s.doel(doel), "en hij vaart gewoon door, zonder boeien");
	s.begin_parkoers("T1-01", false);
	kijk(!s.vrij_verder(), "daarna kun je weer een parkoers varen");
	s.pauzeer_les();
	klik("Ander parkoers");
	klik("Terug");
	return mis;
}
