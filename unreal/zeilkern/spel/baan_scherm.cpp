// De schermen van de parkoersen: wat de knoppen doen en hoe het eruitziet.
#include "baan_scherm.h"

#include <algorithm>

#include "les_scherm.h"
#include "scherm_delen.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;
using wedstrijd::tijd_tekst;

static constexpr double KOLOM = 614.0, X = 36.0, B = KOLOM - 72.0;
static const char* const GROEPEN[] = {"", "Varen", "Aanleggen", "Wedstrijd", "Zelf"};

void BaanScherm::naar(Wat w, int eerste_knop) {
	wat = w;
	t = 0.0;
	knoppen.nieuw(eerste_knop);
}

int BaanScherm::hierna() const {
	const size_t i = static_cast<size_t>(nr) + 1;
	return !spel.proef && i < spel.banen.size() && (spel.banen[i].groep != EIGEN_GROEP || groep == EIGEN_GROEP) ? nr + 1 : -1;
}

/// Terug uit het bouwen: de eigen parkoersen, met dat waar je aan werkte gekozen.
void BaanScherm::open_eigen() {
	if (spel.bezig()) spel.stop();
	groep = EIGEN_GROEP;
	eerste = 0;
	int kies_ = BOUW, n = 0;
	for (size_t i = 0; i < spel.banen.size(); i++) {
		if (spel.banen[i].groep != EIGEN_GROEP) continue;
		if (spel.banen[i].id == bouw.id()) {
			nr = static_cast<int>(i);
			eerste = n / PER_BLAD * PER_BLAD;
			kies_ = BAAN + nr;
		}
		n++;
	}
	naar(LIJST, kies_);
}

/// Het gekozen eigen parkoers.
void BaanScherm::gooi_weg() {
	const std::string id = baan().id;
	if (spel.bezig()) spel.stop();
	bouw.eigen.gooi_weg(id);
	nr = 0;
	open_eigen();
}

void BaanScherm::open_bouwen(const std::string& van) {
	const wedstrijd::Baan* b = nullptr;
	for (const auto& q : spel.banen) if (q.id == van) b = &q;
	bouw.open(b);
	if (spel.bezig()) spel.stop();
	naar(BOUWEN, -1);
}

void BaanScherm::open_lijst() {
	if (spel.proef) return open_eigen();
	nr = std::min(nr, static_cast<int>(spel.banen.size()) - 1);
	groep = baan().groep;
	naar(LIJST, BAAN + nr);
}

void BaanScherm::kies(int i) {
	nr = i;
	groep = baan().groep;
	spel.klaarzetten(nr);      // de boot ligt al klaar achter de uitleg
	naar(UITLEG, VAREN);
}

bool BaanScherm::open(const std::string& id) {
	for (size_t i = 0; i < spel.banen.size(); i++) {
		if (spel.banen[i].id != id) continue;
		kies(static_cast<int>(i));
		return true;
	}
	return false;
}

bool BaanScherm::begin(const std::string& id, bool voordoen) {
	if (!open(id)) return false;
	doe(voordoen ? KIJK : VAREN);
	return true;
}

const std::vector<MeterDing>& BaanScherm::beeld(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z) {
	pad = controller;
	midden = breed * 0.5;
	t += dt;
	if (wat == VAART && spel.bezig() && spel.afgelopen() && !spel.samen) {
		if (spel.voordoen) {      // gezien hoe het moet: nu zelf
			kies(nr);
			return beeld(breed, 0.0, {}, controller, kijk_x, kijk_z);
		}
		record = spel.bewaar();
		naar(UITSLAG, spel.sterren() > 0 && hierna() >= 0 ? VOLGENDE : OPNIEUW);
	}
	if (wat == BOUWEN) {
		switch (bouw.beeld(breed, dt, in, doek)) {
			case BouwScherm::PROEF:
				spel.klaarzetten_proef(bouw.parkoers());
				naar(VAART, -1);
				break;
			case BouwScherm::TERUG: open_eigen(); break;
			default: return doek.uit;
		}
		return beeld(breed, 0.0, {}, controller, kijk_x, kijk_z);
	}
	const auto alles = [&] {
		doek.uit.clear();
		knoppen.begin();
		switch (wat) {
			case VAART: balk(breed, kijk_x, kijk_z); break;
			case LIJST: teken_lijst(); break;
			case UITLEG: teken_uitleg(); break;
			case UITSLAG: teken_uitslag(); break;
			case PAUZE: teken_pauze(); break;
			case BOUWEN: break;
		}
	};
	alles();
	const int id = knoppen.verwerk(in);
	if (id >= 0) doe(id);
	else if (in.terug && wat != VAART) doe(TERUG);
	alles();
	return doek.uit;
}

void BaanScherm::doe(int id) {
	const bool nog_een_keer = zeker;
	zeker = id == WEGGOOIEN && !nog_een_keer;
	if (id >= BAAN) return kies(id - BAAN);
	if (id >= GROEP) {
		groep = id - GROEP;
		eerste = 0;
		for (size_t i = spel.banen.size(); i-- > 0;) if (spel.banen[i].groep == groep) nr = static_cast<int>(i);      // de eerste van dit blad
		return naar(LIJST, id);
	}
	switch (id) {
		case TERUG:
			if (wat == LIJST && spel.bezig()) spel.stop();
			if (wat == LIJST || wat == PAUZE) naar(VAART, -1);
			else open_lijst();
			break;
		case VAREN:
			if (spel.voordoen) spel.opnieuw();
			naar(VAART, -1);
			break;
		case KIJK:
			spel.klaarzetten(nr, true);
			naar(VAART, VAREN);
			break;
		case OPNIEUW:
			spel.opnieuw();
			naar(VAART, -1);
			break;
		case VOLGENDE: kies(hierna()); break;
		case KIEZEN: open_lijst(); break;
		case BOUW: open_bouwen(""); break;
		case AANPASSEN: open_bouwen(baan().id); break;
		case WEGGOOIEN: if (nog_een_keer) gooi_weg(); break;
		case MEER: eerste += PER_BLAD; break;      // teken_lijst begint weer vooraan als dat te ver is
		case UITLEG_KNOP: naar(UITLEG, VAREN); break;
		case EERST_LES: naar_les = les_eerst(baan().id, baan().groep); break;
		case VRIJ:
			spel.laat_gaan();
			naar(VAART, -1);
			break;
		case BOTEN:
			spel.tegenstanders = spel.tegenstanders % RaceSpel::MEESTE + 1;
			spel.klaarzetten(nr);
			break;
		case VOORSPRONG:
			spel.voorsprong = (spel.voorsprong + 1) % 3;
			spel.klaarzetten(nr);
			break;
		default: break;
	}
}

void BaanScherm::teken_lijst() {
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	doek.tekst(X + 8, 22, "Parkoersen", WIT, 52);
	int aantal[EIGEN_GROEP + 1] = {}, bladen = 0, n = 0;
	for (const auto& b : spel.banen) aantal[b.groep]++;
	aantal[EIGEN_GROEP]++;      // dat blad is er altijd
	for (int g = 1; g <= EIGEN_GROEP; g++) bladen += aantal[g] > 0;
	aantal[EIGEN_GROEP]--;
	const double tb = (B - 10.0 * (bladen - 1)) / bladen;
	double tx = X;
	for (int g = 1; g <= EIGEN_GROEP; g++) {
		if (aantal[g] == 0 && g != EIGEN_GROEP) continue;
		knoppen.vlak(doek, GROEP + g, tx, 98, tb, 70, g == groep ? Knoppen::HOOFD : Knoppen::GEWOON);
		doek.tekst(tx + tb * 0.5, 120, GROEPEN[g], WIT, 23, 0);
		tx += tb + 10.0;
	}
	if (eerste >= aantal[groep]) eerste = 0;
	double y = 196.0;
	const double h = 96.0;
	for (size_t i = 0; i < spel.banen.size(); i++) {
		const auto& b = spel.banen[i];
		if (b.groep != groep) continue;
		if (const int k = n++; groep == EIGEN_GROEP && (k < eerste || k >= eerste + PER_BLAD)) continue;
		const auto s = spel.score(b.id);
		knoppen.vlak(doek, BAAN + static_cast<int>(i), X, y, B, h);
		doek.plaatje(X + 16, y + 18, 60, spel.plaatje(static_cast<int>(i)));
		doek.tekst(X + 96, y + 14, b.naam, WIT, 28);
		doek.tekst(X + 96, y + 53, s.tijd > 0.0 ? "Beste tijd " + tijd_tekst(s.tijd) : "Nog niet gevaren", DIM, 22);
		sterren_rij(doek, X + B - 84, y + 66, 13, s.sterren);
		y += h + 10.0;
	}
	if (groep == EIGEN_GROEP) {
		if (n == 0) doek.blok(X + 8, y + 6, B - 16, "Hier komen de parkoersen die je zelf maakt.", DIM, 28);
		if (n > PER_BLAD) knoppen.knop(doek, MEER, X, 834, B, 54, "Meer", "", Knoppen::GEWOON, 26);
		knoppen.knop(doek, BOUW, X, 898, B, 80, bouw.onbewaard() ? "Verder met je parkoers" : "Zelf een parkoers maken", "route", Knoppen::HOOFD, 32);
	}
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Terug", "terug");
}

/// Hoe snel je moet zijn voor een, twee of drie sterren.
void BaanScherm::tijden(double x, double y) {
	const auto& b = baan();
	const double grens[] = {b.een, b.twee, b.drie};
	for (int i = 0; i < 3; i++) {
		const double tx = x + i * 178.0;
		sterren_rij(doek, tx + 14, y + 16, 12, i + 1);
		doek.tekst(tx + 6, y + 36, "tot " + tijd_tekst(grens[i]).substr(0, tijd_tekst(grens[i]).size() - 2), DIM, 24);
	}
}

void BaanScherm::teken_uitleg() {
	const double b = 1240.0, h = 760.0, x = midden - b * 0.5, y = 160.0, onder = y + h - 116.0;
	doek.vak(x, y, b, h, DICHT, 26.0);
	doek.tekst(x + 40, y + 28, baan().naam, WIT, 46);
	kaartje(x + 40, y + 108, 500, 510, false);
	doek.blok(x + 580, y + 108, b - 620.0, met_toetsen(baan().uitleg, pad), WIT, 30);
	if (baan().groep == 3) race_uitleg(x + 580, y + 552);
	else tijden(x + 580, y + 552);
	knoppen.knop(doek, TERUG, x + 40, onder, 200, 84, "Terug", "terug");
	if (!spel.proef && les_eerst && !les_eerst(baan().id, baan().groep).empty()) knoppen.knop(doek, EERST_LES, x + 580, y + 456, 330, 74, "Eerst de les", "roer");
	if (groep == 1 && !spel.proef) knoppen.knop(doek, AANPASSEN, x + 260, onder, 240, 84, "Namaken", "route");
	static const char* const VOOR[] = {"Geen voorsprong", "1 minuut voorsprong", "2 minuten voorsprong"};
	if (baan().groep == 3) knoppen.knop(doek, VOORSPRONG, x + 580, y + 456, 420, 74, VOOR[spel.voorsprong], "verder");
	if (baan().groep == 3) knoppen.knop(doek, BOTEN, x + b - 720, onder, 330, 84, "Tegen " + std::to_string(spel.tegenstanders) + (spel.tegenstanders == 1 ? " boot" : " boten"), "voorrang");
	if (groep == EIGEN_GROEP && !spel.proef) knoppen.knop(doek, AANPASSEN, x + b - 720, onder, 330, 84, "Veranderen", "route");
	if (groep == EIGEN_GROEP && !spel.proef) knoppen.knop(doek, WEGGOOIEN, x + 260, onder, 240, 84, zeker ? "Zeker weten?" : "Weggooien", "", zeker ? Knoppen::HOOFD : Knoppen::GEWOON);
	if (kan_voordoen()) knoppen.knop(doek, KIJK, x + b - 720, onder, 330, 84, "Doe het voor", "camera");
	knoppen.knop(doek, VAREN, x + b - 370, onder, 330, 84, "Zelf varen", "zeilboot", Knoppen::HOOFD);
}

void BaanScherm::teken_uitslag() {
	const auto& loop = spel.verloop();
	const int sterren = spel.sterren();
	const bool binnen = loop.stand == wedstrijd::BaanLoop::BINNEN, straks = sterren > 0 && hierna() >= 0;
	const double b = 1120.0, h = 640.0, x = midden - b * 0.5, y = 215.0, onder = y + h - 116.0;
	doek.vak(x, y, b, h, DICHT, 26.0);
	static const char* const namen[] = {"Bijna!", "Gelukt!", "Goed gedaan!", "Netjes gevaren!"};
	doek.tekst(midden, y + 32, binnen ? namen[sterren] : "Net niet binnen", binnen ? WIT : GEEL, 56, 0);
	sterren_rij(doek, midden - 46 * 2.3, y + 160, 46, sterren, t);
	if (spel.wedstrijd()) {
		race_uitslag(y, b);
	} else if (binnen) {
		doek.tekst(midden, y + 226, tijd_tekst(loop.netto()), WIT, 60, 0);
		std::string klein = record ? "Je snelste tijd tot nu toe!" : "Je beste tijd is " + tijd_tekst(spel.score(baan().id).tijd);
		if (spel.proef) klein = "Dit was een proef, deze tijd bewaren we niet.";
		if (loop.straf > 0.0) klein += "   (" + std::to_string(static_cast<int>(loop.straf)) + " s straf erbij geteld)";
		doek.tekst(midden, y + 304, klein, record ? GEEL : DIM, 28, 0);
	}
	if (!spel.wedstrijd()) doek.blok(midden, y + 366, b - 140, loop.tip(), WIT, 32, 0);
	const double kb = (b - 80 - 40) / 3.0;
	if (spel.proef) knoppen.knop(doek, BOUW, x + 40, onder, kb, 84, "Verder maken", "route");
	else knoppen.knop(doek, KIEZEN, x + 40, onder, kb, 84, "Kiezen", "route");
	knoppen.knop(doek, OPNIEUW, x + 60 + kb, onder, kb, 84, "Nog een keer", "bocht", straks ? Knoppen::GEWOON : Knoppen::HOOFD);
	if (straks) knoppen.knop(doek, VOLGENDE, x + 80 + 2 * kb, onder, kb, 84, "Volgende", "verder", Knoppen::HOOFD);
}

void BaanScherm::teken_pauze() {
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	doek.tekst(X + 8, 34, "Pauze", WIT, 52);
	doek.blok(X + 8, 108, B, baan().naam, DIM, 32);
	knoppen.knop(doek, VAREN, X, 200, B, 118, "Verder varen", "verder", Knoppen::HOOFD, 38);
	knoppen.knop(doek, OPNIEUW, X, 338, B, 104, "Opnieuw", "bocht", Knoppen::GEWOON, 32);
	knoppen.knop(doek, UITLEG_KNOP, X, 462, B, 104, "Uitleg en kaart", "kompas", Knoppen::GEWOON, 32);
	if (spel.proef) knoppen.knop(doek, BOUW, X, 586, B, 104, "Verder maken", "route", Knoppen::GEWOON, 32);
	else knoppen.knop(doek, KIEZEN, X, 586, B, 104, "Ander parkoers", "route", Knoppen::GEWOON, 32);
	if (!spel.proef) knoppen.knop(doek, VRIJ, X, 710, B, 104, "Stoppen en vrij zeilen", "wind", Knoppen::GEWOON, 32);
}

}  // namespace vletspel
