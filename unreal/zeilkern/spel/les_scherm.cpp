// Wat elke knop in de zeillessen doet (scripts/academy/wsa/les_kaarten.gd en de lessenlijst). Tekenen staat in les_kaarten.cpp.
#include "les_scherm.h"
#include "pad_namen.h"

namespace vletspel {

using namespace zeil;
using lessen::Leerlijn;

std::string met_toetsen(std::string zin, bool controller) {
	static const char* const namen[][3] = {{"{sturen}", "A en D", "de linker stick"}, {"{schoot_aan}", "W", "RT"}, {"{schoot_los}", "S", "RB"}, {"{fok_aan}", "Q", "LT"}, {"{fok_los}", "E", "LB"},
			{"{fok_over}", "F", "A"}, {"{opnieuw}", "R", "X"}, {"{groot_strijk}", "7", "L3"}, {"{fok_strijk}", "8", "L3"}};
	for (const auto& n : namen) {
		const bool wiel = std::string(n[2]) == "L3";      // strijken zit in het actiewiel
		const std::string wordt = !controller ? n[1] : wiel ? "houd " + pad_naam(PAD_L3) + " vast" : pad_tekst(n[2]);
		for (size_t i; (i = zin.find(n[0])) != std::string::npos;) zin.replace(i, std::string(n[0]).size(), wordt);
	}
	return zin;
}

void LesScherm::naar(Wat w, int eerste_knop) {
	wat = w;
	t = 0.0;
	knoppen.nieuw(eerste_knop);
}

void LesScherm::open_lijst(int n) {
	niveau = n > 0 ? n : spel.lijn.bezig_met();
	int eerste = LES;
	const Variant straks = spel.lijn.volgende(niveau);
	int i = 0;
	for (const Variant& l : spel.lijn.lessen_van(niveau)) {
		if (straks.soort == Variant::BOEK && tekst(l["id"]) == tekst(straks["id"])) eerste = LES + i;
		i++;
	}
	naar(LIJST, eerste);
}

void LesScherm::kies(const Variant& l) {
	les = l;
	kaart = 0;
	if (l.has("opdrachten")) spel.klaarzetten(l);      // de boot ligt al op zijn plek achter de uitleg
	else if (spel.bezig()) spel.stop();
	naar(UITLEG, VERDER);
}

bool LesScherm::begin(const std::string& id, bool voordoen) {
	for (niveau = 1; niveau <= Leerlijn::NIVEAUS; niveau++) {
		for (const Variant& l : spel.lijn.lessen_van(niveau)) {
			if (tekst(l["id"]) != id || !l.has("opdrachten")) continue;
			kies(l);
			doe(voordoen ? KIJK : VAREN);
			return true;
		}
	}
	niveau = 1;
	return false;
}

const std::vector<MeterDing>& LesScherm::beeld(double breed, double dt, const SchermInvoer& in, bool controller, double kijk_x, double kijk_z) {
	pad = controller;
	midden = breed * 0.5;
	t += dt;
	if (wat == VAART && spel.bezig() && spel.afgelopen()) toon_uitslag();
	const auto alles = [&] {
		doek.uit.clear();
		knoppen.begin();
		if (wat == VAART) balk(breed, kijk_x, kijk_z);
		else teken();
	};
	alles();
	const int id = knoppen.verwerk(in);
	if (id >= 0) doe(id);
	else if (in.terug && wat != VAART) doe(TERUG);
	alles();
	return doek.uit;
}

void LesScherm::doe(int id) {
	const bool bij_kaart = wat == UITLEG;
	if (id >= LES) {
		const Variant l = spel.lijn.lessen_van(niveau)[id - LES];
		if (spel.lijn.les_open(l)) kies(l);
		return;
	}
	if (id >= OPTIE) return antwoord(id - OPTIE);
	if (id >= NIVEAU) {
		if (spel.lijn.niveau_open(id - NIVEAU)) open_lijst(id - NIVEAU);
		return;
	}
	switch (id) {
		case TERUG:
			if (bij_kaart && kaart > 0) {
				kaart--;
				naar(UITLEG, VERDER);
			} else if (wat == LIJST) {
				if (spel.bezig()) spel.stop();
				naar(VAART, -1);
			} else if (wat == PAUZE) {
				naar(VAART, -1);
			} else {
				open_lijst(niveau);
			}
			break;
		case VERDER:
			if (bij_kaart) kaart++;
			naar(UITLEG, kaart + 1 < static_cast<int>(les["uitleg"].size()) ? VERDER : les.has("vragen") ? VRAGEN : VAREN);
			break;
		case VAREN:
			if (wat != PAUZE) spel.begin(false);
			naar(VAART, -1);
			break;
		case KIJK:
			spel.begin(true);
			naar(VAART, VAREN);
			break;
		case VRAGEN:
			rij.clear();
			for (const Variant& v : les["vragen"]) rij.push_back(v);
			fouten = 0;
			volgende_vraag();
			break;
		case OPNIEUW:
			if (wat == PAUZE) {
				spel.opnieuw();
				naar(VAART, -1);
			} else if (les.has("opdrachten")) {
				spel.begin(false);
				naar(VAART, -1);
			} else {
				kies(les);
			}
			break;
		case VOLGENDE: {
			const bool hoger = wat == DIPLOMA && niveau < Leerlijn::NIVEAUS;
			if (hoger) niveau++;
			kies(hoger ? spel.lijn.lessen_van(niveau)[0] : hierna());
			break;
		}
		case UITLEG_KNOP:
			les = spel.les();
			kaart = 0;
			naar(UITLEG, VERDER);
			break;
		case VRAAG_VERDER: volgende_vraag(); break;
		case LESSEN: open_lijst(niveau); break;
		default: break;
	}
}

/// Een fout antwoord krijgt uitleg en komt later terug. Je bent klaar als alles een keer goed is.
void LesScherm::volgende_vraag() {
	if (rij.empty()) {
		if (les.has("opdrachten")) {
			spel.begin(false);
			naar(VAART, -1);
		} else {
			vragen_klaar();
		}
		return;
	}
	vraag = rij.front();
	volgorde.clear();
	for (int i = 0; i < vraag["opties"].size(); i++) volgorde.push_back(i);
	for (size_t i = volgorde.size(); i > 1; i--) {
		toeval = toeval * 1103515245u + 12345u;
		std::swap(volgorde[i - 1], volgorde[(toeval >> 16) % i]);
	}
	naar(VRAAG, OPTIE);
}

void LesScherm::antwoord(int nr) {
	goed = volgorde[static_cast<size_t>(nr)] == static_cast<int>(geheel(vraag["juist"]));
	rij.erase(rij.begin());
	if (!goed) {
		fouten++;
		rij.push_back(vraag);
	}
	naar(ANTWOORD, VRAAG_VERDER);
}

void LesScherm::vragen_klaar() {
	sterren = fouten == 0 ? 3 : fouten <= 2 ? 2 : 1;
	gehaald = true;
	spel.lijn.bewaar(les, sterren, true);
	tekst_uitslag = "Alles goed beantwoord.";
	naar(UITSLAG, hierna().soort == Variant::BOEK ? VOLGENDE : LESSEN);
}

Variant LesScherm::hierna() const {
	bool gezien = false;
	for (const Variant& l : spel.lijn.lessen_van(niveau)) {
		if (gezien) return spel.lijn.les_open(l) ? l : Variant();
		gezien = tekst(l["id"]) == tekst(les["id"]);
	}
	return {};
}

void LesScherm::toon_uitslag() {
	les = spel.les();
	if (spel.voordoen) {      // gezien hoe het moet: nu zelf
		spel.begin(false);
		kaart = static_cast<int>(les["uitleg"].size()) - 1;
		naar(UITLEG, VAREN);
		return;
	}
	const auto& loop = spel.verloop();
	gehaald = loop.geslaagd();
	sterren = loop.sterren();
	const bool diploma = spel.lijn.bewaar(les, sterren, gehaald);
	const lessen::Oorzaak w = loop.oorzaak();
	const auto tips = loop.tips();
	tekst_uitslag.clear();
	if (!w.leeg()) {      // één punt: wat er misging en hoe het beter kan
		tekst_uitslag = w.wat + "\n\nVolgende keer: " + w.beter;
	} else if (!tips.empty()) {
		tekst_uitslag = "Volgende keer nog beter:";
		for (const auto& tip : tips) tekst_uitslag += "\n" + tip;
	} else {
		tekst_uitslag = Leerlijn::is_examen(les) ? "Alles netjes achter elkaar gevaren." : "Alles ging goed. Klaar voor de volgende les?";
	}
	spel.begin(false);      // de boot ligt weer klaar achter de uitslag
	naar(diploma ? DIPLOMA : UITSLAG, gehaald && (diploma ? niveau < Leerlijn::NIVEAUS : hierna().soort == Variant::BOEK) ? VOLGENDE : gehaald ? LESSEN : OPNIEUW);
}

}  // namespace vletspel
