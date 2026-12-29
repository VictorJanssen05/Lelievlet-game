// Hoe het scherm Instellingen eruitziet en wat de knoppen doen.
#include "instel_scherm.h"

#include <algorithm>
#include <cmath>

namespace vletspel {

using namespace kleur;

namespace {
constexpr double KOLOM = 614.0, X = 36.0, B = KOLOM - 72.0;      // de kolom links, net als bij de lessen
constexpr double PX = KOLOM + 36.0;                              // waar het rechterdeel begint
constexpr double BALK = 300.0;
const char* const NAAM[InstelScherm::BLADEN] = {"", "Toetsen", "Sturen en kijken", "Geluid", "In beeld", "Voor begeleiders"};
const char* const PLAATJE[InstelScherm::BLADEN] = {"", "schoot", "camera", "hoorn", "kompas", "zeiler"};
constexpr double BOVEN = 128.0;

/// Hoe hoog een regel is: met veel regels lager, zodat ook de onderste op het scherm past.
double rij_hoog(int groep) {
	int n = 0;
	for (int i = 0; i < VOORKEUREN; i++) n += voorkeur(static_cast<Voorkeur>(i)).groep == groep && voorkeur_te_zien(static_cast<Voorkeur>(i));
	return std::fmin(112.0, (1080.0 - BOVEN - 12.0) / std::max(1, n));
}
}

void InstelScherm::open(Wat blad) {
	wat = blad;
	groep = GROEP_ZEILEN;
	wacht = ACTIES;
	melding.clear();
	knoppen.nieuw(BLAD + static_cast<int>(blad));
}

const std::vector<MeterDing>& InstelScherm::beeld(double breed, const SchermInvoer& in) {
	rechts = std::fmax(1300.0, breed - 36.0);
	const auto alles = [&] {
		doek.uit.clear();
		knoppen.begin();
		teken();
	};
	alles();
	if (vraagt_toets()) neem_toets(in);
	else {
		const int id = knoppen.verwerk(in);
		if (id >= 0) doe(id);
		else if (in.terug) doe(TERUG);
		else if (in.klik) sleep(in);
	}
	alles();
	return doek.uit;
}

void InstelScherm::neem_toets(const SchermInvoer& in) {
	if (in.klik || in.terug || in.toets == "Escape") {
		wacht = ACTIES;
		melding.clear();
		return;
	}
	if (in.toets.empty()) return;
	const Actie a = wacht;
	wacht = ACTIES;
	const std::vector<Actie> anderen = zet_toets(a, in.toets);
	melding = actie_naam(a) + ": " + toets_naam(a) + ".";
	for (const Actie b : anderen) melding += " " + actie_naam(b) + " is nu: " + toets_naam(b) + ".";
}

void InstelScherm::doe(int id) {
	melding.clear();
	if (id >= TOETS) {
		wacht = static_cast<Actie>(id - TOETS);
		melding = "Druk op de nieuwe toets voor: " + actie_naam(wacht) + ". Escape is laat maar.";
	} else if (id >= KIES) stap_voorkeur(static_cast<Voorkeur>(id - KIES), 1);
	else if (id >= PLUS) stap_voorkeur(static_cast<Voorkeur>(id - PLUS), 1);
	else if (id >= MIN) stap_voorkeur(static_cast<Voorkeur>(id - MIN), -1);
	else if (id >= GROEPKNOP) groep = id - GROEPKNOP;
	else if (id >= BLAD) wat = static_cast<Wat>(id - BLAD);
	else if (id == STANDAARD) {
		if (wat == TOETSEN) herstel_toetsen();
		else herstel_voorkeuren(wat - KIJKEN);
		melding = std::string(NAAM[wat]) + " staat weer zoals het was.";
	} else wat = DICHT;
}

void InstelScherm::teken() {
	doek.uit.clear();
	if (wat == DICHT) return;
	doek.vak(0, 0, KOLOM, 1080, 0x0C1C29E0, 0.0);
	doek.vak(KOLOM, 0, rechts + 36.0 - KOLOM, 1080, 0x0C1C29B0, 0.0);
	doek.tekst(X + 8, 26, "Instellingen", WIT, 52);
	for (int b = TOETSEN; b < BLADEN; b++) {
		const double y = 112.0 + (b - TOETSEN) * 102.0;
		knoppen.knop(doek, BLAD + b, X, y, B, 88, NAAM[b], PLAATJE[b], b == wat ? Knoppen::HOOFD : Knoppen::GEWOON, 32);
	}
	knoppen.knop(doek, STANDAARD, X, 890, B, 76, wat == TOETSEN ? "Standaard toetsen terug" : "Standaard terugzetten", "", Knoppen::GEWOON, 28);
	knoppen.knop(doek, TERUG, X, 990, B, 66, "Terug", "terug");
	doek.tekst(PX + 8, 36, NAAM[wat], WIT, 40);
	if (wat == TOETSEN) teken_toetsen();
	else teken_voorkeuren(wat - KIJKEN);
}

void InstelScherm::teken_toetsen() {
	constexpr int N = TOETSGROEPEN;
	const double breed = rechts - PX, b = (breed - (N - 1) * 10.0) / N;
	for (int g = 0; g < N; g++) {
		const double x = PX + g * (b + 10.0);
		knoppen.vlak(doek, GROEPKNOP + g, x, BOVEN, b, 64, g == groep ? Knoppen::HOOFD : Knoppen::GEWOON);
		const double maat = std::fmin(28.0, 28.0 * (b - 16.0) / std::fmax(1.0, tekst_breed(TOETSGROEP[g].naam, 28.0)));
		doek.tekst(x + b * 0.5, BOVEN + 32.0 - maat * 0.62, TOETSGROEP[g].naam, WIT, maat, 0);
	}
	std::vector<Actie> rij;
	for (int a = 0; a < ACTIES; a++) if (groep_van(static_cast<Actie>(a)) == groep) rij.push_back(static_cast<Actie>(a));
	const size_t per = (rij.size() + 1) / 2;
	const double kb = (breed - 20.0) * 0.5;
	const double stap = std::fmin(84.0, (884.0 - BOVEN - 88.0) / static_cast<double>(std::max<size_t>(1, per))), midden = stap * 0.5 - 5.0;      // boven de uitleg onderaan
	for (size_t i = 0; i < rij.size(); i++) {
		const double x = PX + (i / per) * (kb + 20.0), y = BOVEN + 88.0 + static_cast<double>(i % per) * stap;
		knoppen.vlak(doek, TOETS + static_cast<int>(rij[i]), x, y, kb, stap - 10.0);
		const auto regels = regels_van(actie_naam(rij[i]), 26, kb - 220.0);
		double ry = y + midden - static_cast<double>(regels.size()) * 26.0 * REGEL_HOOG * 0.5;
		for (const std::string& r : regels) {
			doek.tekst(x + 18, ry, r, WIT, 26);
			ry += 26.0 * REGEL_HOOG;
		}
		const bool nu = rij[i] == wacht;
		const std::string t = nu ? "Druk nu" : toets_naam(rij[i]);
		doek.vak(x + kb - 176, y + 8, 164, stap - 26.0, nu ? ROOD : LEEG, 12);
		const double maat = std::fmin(28.0, 28.0 * 148.0 / std::fmax(1.0, tekst_breed(t, 28.0)));
		doek.tekst(x + kb - 94, y + midden - maat * 0.62, t, toets_van(rij[i]).empty() && !nu ? GEEL : WIT, maat, 0);
	}
	doek.blok(PX + 8, 900, breed - 16, melding.empty() ? "Kies een regel om de toets te veranderen." : melding, melding.empty() ? DIM : GEEL, 28);
}

void InstelScherm::teken_voorkeuren(int groep_nr) {
	const double RIJ = rij_hoog(groep_nr), krap = (112.0 - RIJ) * 0.5;
	double y = BOVEN;
	for (int i = 0; i < VOORKEUREN; i++) {
		const Voorkeur v = static_cast<Voorkeur>(i);
		const VoorkeurSoort& s = voorkeur(v);
		if (s.groep != groep_nr || !voorkeur_te_zien(v)) continue;
		doek.vak(PX, y, rechts - PX, RIJ - 12.0, KNOP);
		const bool uitleg = s.uitleg[0] != 0;
		doek.tekst(PX + 24, y + (uitleg ? 16 : 32) - krap, s.naam, WIT, 30);
		if (uitleg) doek.blok(PX + 24, y + 56 - krap * 1.4, rechts - PX - 560.0, s.uitleg, DIM, 22);
		if (s.vorm == VoorkeurSoort::SCHUIF) {
			const double bx = rechts - 100.0 - BALK, my = y + (RIJ - 12.0) * 0.5, vol = (wil(v) - s.min) / (s.max - s.min) * BALK;
			for (const bool plus : {false, true}) {
				const double kx = plus ? rechts - 84.0 : bx - 84.0;
				knoppen.vlak(doek, (plus ? PLUS : MIN) + i, kx, my - 34, 68, 68);
				doek.vak(kx + 20, my - 3, 28, 6, WIT, 3);
				if (plus) doek.vak(kx + 31, my - 14, 6, 28, WIT, 3);
			}
			doek.vak(bx, my + 4, BALK, 18, LEEG, 9);
			if (vol >= 18.0) doek.vak(bx, my + 4, vol, 18, GROEN, 9);
			doek.tekst(bx + BALK * 0.5, my - 34, voorkeur_tekst(v), WIT, 28, 0);
		} else {
			knoppen.vlak(doek, KIES + i, rechts - 316, y + 14 - krap * 0.6, 300, RIJ - 40.0 + krap * 1.2);
			doek.tekst(rechts - 166, y + 32 - krap, voorkeur_tekst(v), s.vorm == VoorkeurSoort::AANUIT && wil(v) > 0.5 ? GROEN : WIT, 30, 0);
		}
		y += RIJ;
	}
	if (!melding.empty()) doek.blok(PX + 8, 900, rechts - PX - 16, melding, GEEL, 28);
}

void InstelScherm::sleep(const SchermInvoer& in) {
	if (wat == TOETSEN) return;
	const double RIJ = rij_hoog(wat - KIJKEN);
	double y = BOVEN;
	for (int i = 0; i < VOORKEUREN; i++) {
		const VoorkeurSoort& s = voorkeur(static_cast<Voorkeur>(i));
		if (s.groep != wat - KIJKEN || !voorkeur_te_zien(static_cast<Voorkeur>(i))) continue;
		const double deel = (in.x - (rechts - 100.0 - BALK)) / BALK;
		if (s.vorm == VoorkeurSoort::SCHUIF && in.y >= y && in.y < y + RIJ - 12.0 && deel >= -0.05 && deel <= 1.05) zet_voorkeur(static_cast<Voorkeur>(i), s.min + std::clamp(deel, 0.0, 1.0) * (s.max - s.min));
		y += RIJ;
	}
}

}  // namespace vletspel
