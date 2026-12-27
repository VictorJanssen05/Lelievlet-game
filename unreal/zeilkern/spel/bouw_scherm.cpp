// Zelf een parkoers maken: wat elke knop doet, klikken en slepen op de kaart, en het intypen van de naam.
#include "bouw_scherm.h"

#include <cctype>
#include <cmath>

namespace vletspel {

using namespace zeil;
using namespace wedstrijd;

static constexpr double DRAAI = 15.0;                      // graden per tik
static constexpr size_t NAAM_LANG = 28, UITLEG_LANG = 160;      // bytes

void BouwScherm::nieuw() {
	ontwerp = Ontwerp();
	ontwerp.id = eigen.vrije_id();
	ontwerp.start = spel.water().vertrek;
	ontwerp.wind_van = std::round(rad_to_deg(spel.wind_van()) / DRAAI) * DRAAI;
	ontwerp.koers = fposmod(ontwerp.wind_van - 90.0, 360.0);      // halve wind
	veranderd = false;
	pak = STARTLIJN;
	gekozen = -1;
	gegevens = false;
	reken();
	alles_in_beeld();
	zeg("Klik op het water. Begin met de startlijn.", true);
}

void BouwScherm::open(const Baan* van) {
	veld = GEEN_VELD;
	vast = NIETS_VAST;
	gooi = wijst = false;
	melding.clear();
	Ontwerp kopie;
	if (van && kopie.neem(*van)) {
		const bool zelf = van->groep == EIGEN_GROEP;
		if (!zelf) {
			kopie.id = eigen.vrije_id();
			const bool woord = van->naam.size() > 1 && std::islower(static_cast<unsigned char>(van->naam[1]));
			kopie.naam = "Mijn " + (woord ? static_cast<char>(std::tolower(static_cast<unsigned char>(van->naam[0]))) + van->naam.substr(1) : van->naam);
		}
		ontwerp = kopie;
		veranderd = !zelf;
		pak = SLEPEN;
		gekozen = -1;
		gegevens = false;
		reken();
		alles_in_beeld();
	} else if (ontwerp.id.empty() || (!veranderd && !spel.proef)) {
		nieuw();
	}
	knoppen.nieuw(K_PAK + pak);
}

void BouwScherm::reken() { baan = ontwerp.baan(spel.water().vertrek, &spel.water()); }

void BouwScherm::zeg(const std::string& zin, bool goed) {
	melding = zin;
	melding_goed = goed;
}

BouwScherm::Klaar BouwScherm::beeld(double breed_, double dt, const SchermInvoer& in, Doek& doek) {
	t += dt;
	breed = breed_;
	const auto alles = [&] {
		doek.uit.clear();
		knoppen.begin();
		teken_kaart(doek);
		teken_paneel(doek);
	};
	alles();
	Klaar klaar = BEZIG;
	if (veld != GEEN_VELD && !in.klik) {
		typ(in);
	} else {
		veld = GEEN_VELD;
		beweeg_kaart(in, dt);
		if (!op_kaart(in)) {
			SchermInvoer knop = in;
			if (wijst) knop.ok = false;      // die is voor het kruis
			if (in.wijs_x != 0.0 || in.wijs_y != 0.0) knop.op = knop.opzij = 0;
			const int id = knoppen.verwerk(knop);
			if (id >= 0) klaar = doe(id);
			else if (in.weg && gekozen >= 0) klaar = doe(K_WEG);
			else if (in.terug) klaar = doe(K_TERUG);
		}
	}
	muis_x = in.x;
	muis_y = in.y;
	if (klaar == BEZIG) alles();
	return klaar;
}

/// Schuiven en zoomen; de linker stick beweegt een kruis over de kaart.
void BouwScherm::beweeg_kaart(const SchermInvoer& in, double dt) {
	if (in.schuif) midden += Vector2((muis_x - in.x) / schaal, (muis_y - in.y) / schaal);
	midden += Vector2(in.duw_x, in.duw_y) * (620.0 * dt / schaal);
	if (in.muis || in.klik || in.op != 0 || in.opzij != 0) wijst = false;
	if (in.wijs_x != 0.0 || in.wijs_y != 0.0) {
		wijst = true;
		kruis_x += in.wijs_x * 800.0 * dt;
		kruis_y += in.wijs_y * 800.0 * dt;
	}
	kruis_x = clampf(kruis_x, KOLOM + 12.0, breed - 12.0);
	kruis_y = clampf(kruis_y, 12.0, 1068.0);
	if (in.zoom != 0.0) zoom(in.zoom, wijst ? kruis_x : maxf(in.x, KOLOM), wijst ? kruis_y : in.y);
	begrens();
}

bool BouwScherm::op_kaart(const SchermInvoer& in) {
	const double x = wijst ? kruis_x : in.x, y = wijst ? kruis_y : in.y;
	const Vector2 p = plek_van(x, y);
	if (vast != NIETS_VAST) {
		if (!in.vast) {
			vast = NIETS_VAST;
			return false;
		}
		Vector2& plek = vast == BOOT_VAST ? ontwerp.start : ontwerp.punten[static_cast<size_t>(vast)].plek;
		if (plek.distance_to(p) * schaal > 1.0) {
			plek = p;
			anders();
		}
		return true;
	}
	if (!(wijst ? in.ok : in.klik) || x < KOLOM || (x > breed - 100.0 && y > 860.0 && y < 1000.0)) return false;      // rechts onder: dichterbij en verder weg
	klik(p);
	return true;
}

void BouwScherm::klik(const Vector2& p) {
	static constexpr Poort::Soort SOORT[] = {Poort::POORT, Poort::START, Poort::POORT, Poort::BOEI, Poort::FINISH, Poort::AANLEG, Poort::DRENKELING, Poort::POORT};      // per gereedschap
	const double ver = maxf(3.0, 14.0 / schaal);
	const int raak = ontwerp.pak(p, ver);
	melding.clear();
	gooi = false;
	if (pak == BOOT || (pak == SLEPEN && raak < 0 && p.distance_to(ontwerp.start) < ver)) {
		ontwerp.start = p;
		vast = BOOT_VAST;
		gekozen = -1;
		anders();
	} else if (raak >= 0 && (pak == SLEPEN || ontwerp.punten[static_cast<size_t>(raak)].soort == SOORT[pak])) {
		gekozen = vast = raak;
	} else if (pak == SLEPEN) {
		gekozen = -1;
	} else {
		gekozen = vast = ontwerp.zet(SOORT[pak], p, gekozen);
		if (pak == STARTLIJN) knoppen.gekozen = K_PAK + (pak = POORTJE);
		anders();
	}
}

BouwScherm::Klaar BouwScherm::doe(int id) {
	const bool wis = gooi;
	gooi = false;
	melding.clear();
	if (id >= K_PAK && id < K_PAK + int{GEREEDSCHAPPEN}) {
		pak = id - K_PAK;
		return BEZIG;
	}
	for (int s = 1; s <= 3; s++) {
		if (id != K_TIJD_MIN + s && id != K_TIJD_PLUS + s) continue;
		const Ontwerp::Tijden nu = ontwerp.tijden();
		ontwerp.zet_tijd(s, (s == 3 ? nu.drie : s == 2 ? nu.twee : nu.een) + (id == K_TIJD_PLUS + s ? 5.0 : -5.0));
		anders();
		return BEZIG;
	}
	switch (id) {
		case K_TERUG: return TERUG;
		case K_PROEF:
			if (klopt()) return PROEF;
			zeg("Dat kan nog niet.", false);
			break;
		case K_BEWAAR: bewaar(); break;
		case K_NIEUW:
			if (veranderd && !wis) {
				gooi = true;
				zeg("Dit parkoers is nog niet opgeslagen. Druk nog een keer op Nieuw om het weg te gooien.", false);
			} else nieuw();
			break;
		case K_TEKENEN: case K_GEGEVENS: gegevens = id == K_GEGEVENS; break;
		case K_SMALLER: case K_BREDER: ontwerp.breder(gekozen, id == K_BREDER ? 2.0 : -2.0); anders(); break;
		case K_LINKSOM: case K_RECHTSOM: ontwerp.draai(gekozen, id == K_RECHTSOM ? DRAAI : -DRAAI); anders(); break;
		case K_RECHT: ontwerp.vanzelf_recht(gekozen); anders(); break;
		case K_ANDERSOM: ontwerp.andersom(gekozen); anders(); break;
		case K_WEG:
			ontwerp.weg(gekozen);
			gekozen = std::min(gekozen, static_cast<int>(ontwerp.punten.size()) - 1);
			anders();
			break;
		case K_ALLES_WEG:
			if (!wis) {
				gooi = true;
				zeg("Druk nog een keer om alle boeien weg te halen.", false);
				break;
			}
			ontwerp.punten.clear();
			gekozen = -1;
			pak = STARTLIJN;
			anders();
			break;
		case K_BOOT_LINKSOM: case K_BOOT_RECHTSOM: ontwerp.koers = fposmod(ontwerp.koers + (id == K_BOOT_RECHTSOM ? DRAAI : -DRAAI), 360.0); anders(); break;
		case K_NAAM: veld = NAAMVELD; break;
		case K_UITLEG: veld = UITLEGVELD; break;
		case K_WIND_MIN: case K_WIND_PLUS: ontwerp.wind_van = fposmod(ontwerp.wind_van + (id == K_WIND_PLUS ? DRAAI : -DRAAI), 360.0); anders(); break;
		case K_STERREN: {
			const Ontwerp::Tijden nu = ontwerp.tijden();
			ontwerp.drie = nu.drie;
			ontwerp.twee = nu.twee;
			ontwerp.een = nu.een;
			ontwerp.ster_vanzelf = !ontwerp.ster_vanzelf;
			anders();
			break;
		}
		case K_IN: case K_UIT: zoom(id == K_IN ? 2.0 : -2.0, (KOLOM + breed) * 0.5, 540.0); break;
		default: break;
	}
	return BEZIG;
}

bool BouwScherm::bewaar() {
	while (!ontwerp.naam.empty() && ontwerp.naam.back() == ' ') ontwerp.naam.pop_back();
	if (ontwerp.naam.empty()) {
		gegevens = true;
		zeg("Geef je parkoers eerst een naam.", false);
		return false;
	}
	if (!klopt()) {
		zeg("Opslaan kan nog niet.", false);
		return false;
	}
	eigen.bewaar(ontwerp);
	veranderd = false;
	zeg("Opgeslagen. Je vindt het bij Parkoersen, onder Zelf.", true);
	return true;
}

void BouwScherm::typ(const SchermInvoer& in) {
	std::string& s = veld == NAAMVELD ? ontwerp.naam : ontwerp.uitleg;
	const std::string was = s;
	for (int i = 0; i < in.wis && !s.empty(); i++) {
		while (s.size() > 1 && (static_cast<unsigned char>(s.back()) & 0xC0) == 0x80) s.pop_back();      // een letter kan meer bytes zijn
		s.pop_back();
	}
	const size_t lang = veld == NAAMVELD ? NAAM_LANG : UITLEG_LANG;
	for (size_t i = 0; i < in.getypt.size();) {
		const unsigned char c = static_cast<unsigned char>(in.getypt[i]);
		const size_t n = c < 0x80 ? 1 : c < 0xE0 ? 2 : c < 0xF0 ? 3 : 4;
		if (c >= 32 && c != 127 && n <= 2 && s.size() + n <= lang) s += in.getypt.substr(i, n);      // andere tekens heeft de letter van het spel niet
		i += n;
	}
	if (s != was) anders();
	if (in.ok || in.terug) veld = GEEN_VELD;
}

}  // namespace vletspel
