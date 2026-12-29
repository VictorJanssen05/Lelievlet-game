// De meters: snelheid, schoten en waarschuwingen. De windroos staat in windroos.cpp, de uitleg van de toetsen in toets_hulp.cpp.
#include "meterbeeld.h"
#include "bedien_paneel.h"
#include "hud_maat.h"
#include "pad_namen.h"
#include "roepen.h"
#include "toetsen.h"
#include "voorkeuren.h"

#include <cmath>
#include <cstdio>

namespace vletspel {

namespace {

using namespace kleur;

constexpr double RECHT = 8.0;      // graden: zo recht van voren of van achteren heeft de wind geen kant
constexpr int TE_SCHEEF = 25;      // graden helling

/// De toets of de knop om op te drukken; pad is de naam op een Xbox-controller.
std::string toets(const MeterVraag& v, Actie a, const char* pad) { return v.controller ? pad_tekst(pad) : toets_naam(a); }

void snelheid(Doek& d, const Meters& m, bool helling) {
	const double h = std::fabs(m.wind_hoek);
	const char* koers = h < 42.0 ? "In de wind" : h < 78.0 ? "Aan de wind" : h < 102.0 ? "Halve wind" : h < 165.0 ? "Ruime wind" : "Voor de wind";
	char t[16];
	const bool km = wil_aan(SNELHEID_IN);
	std::snprintf(t, sizeof t, "%.1f", m.vaart_kn * (km ? 1.852 : 1.0));
	for (char* c = t; *c; c++) if (*c == '.') *c = ',';
	d.vak(28, 28, 286, 154, ACHTER);
	d.tekst(52, 36, t, WIT, 72);
	d.tekst(290, 72, km ? "km per uur" : "knopen", DIM, 28, 1);
	d.tekst(52, 116, koers, h < 42.0 ? ROOD : GEEL, 30);
	if (h > RECHT && h < 180.0 - RECHT) d.tekst(52, 151, m.wind_hoek < 0.0 ? "Wind van bakboord" : "Wind van stuurboord", DIM, 22);
	if (helling) {
		const int graden = static_cast<int>(std::lround(std::fabs(m.helling)));
		d.vak(326, 28, 132, 88, ACHTER);
		d.tekst(392, 34, "Helling", DIM, 24, 0);
		d.tekst(392, 64, std::to_string(graden) + "\u00B0", graden >= TE_SCHEEF ? ROOD : WIT, 36, 0);
	}
}

void schoot(Doek& d, const char* naam, double los, bool op, double x, double onder, uint32_t kleur) {
	constexpr double HOOG = 170.0;
	d.vak(x - 13, onder - HOOG, 26, HOOG, LEEG, 13);
	const double vol = op ? std::fmax(0.0, std::fmin(1.0, 1.0 - los)) * HOOG : 0.0;
	if (vol >= 1.0) d.vak(x - 13, onder - std::fmax(vol, 26.0), 26, std::fmax(vol, 26.0), kleur, 13);
	d.tekst(x, onder + 8, naam, op ? WIT : DIM, 24, 0);
}

/// Aan het roer van de Avontuur hoort er een toets bij.
std::string brug_tekst(const Meters& m, const MeterVraag& v) {
	const bool hut = m.brug.ends_with("Stuurhut omlaag");
	return m.brug + (!hut ? "" : v.controller ? ": houd " + pad_naam(PAD_L3) + " vast" : ": druk op " + toets_naam(STUURHUT_TOETS));
}

/// Wat er bij een sluis of een lage brug te doen is.
void onderweg(Doek& d, const Meters& m, const MeterVraag& v, double x, double& y) {
	const std::string brug = brug_tekst(m, v);
	for (const std::string& t : {brug, m.sluis.empty() || !m.sluis_knop ? m.sluis : m.sluis + (v.controller ? ": houd " + pad_naam(PAD_L3) + " vast" : ": druk op " + toets_naam(SLUIS_TOETS))}) {
		if (t.empty()) continue;
		d.pil(x, y, t, t == brug ? GEEL : BLAUW, 32);
		y += 72.0;
	}
}

/// Bij een sluis kijk je naar de deuren en het water: hooguit twee meldingen, links onder de snelheid in plaats van midden voor het zeil.
void bij_sluis(Doek& d, const Meters& m, const MeterVraag& v) {
	std::vector<std::pair<std::string, uint32_t>> lijst;
	const auto houd = [&](Actie a) { return v.controller ? ": houd " + pad_naam(PAD_L3) + " vast" : ": druk op " + toets_naam(a); };
	if (m.vol) lijst.push_back({std::string("Volgelopen! Druk op ") + toets(v, OPNIEUW_TOETS, "X"), ROOD});
	else if (m.water_kg > 25.0) lijst.push_back({m.hoost ? "Aan het hozen" : "Water in de boot. Hozen" + houd(HOZEN), GEEL});
	if (!v.bericht.empty()) lijst.push_back({v.bericht, WIT});
	lijst.push_back({m.sluis_knop ? m.sluis + houd(SLUIS_TOETS) : m.sluis, BLAUW});
	if (!m.sleper.empty()) lijst.push_back({"Je hangt aan de " + m.sleper + ". Los" + houd(VASTMAKEN), GROEN});
	else if (!m.lijnen.empty()) lijst.push_back({m.lijnen + (m.lijn_toets == 0 ? "" : std::string(": houd ") + (m.lijn_toets > 0 ? toets(v, GROOT_VIER, "RB") : toets(v, GROOT_AAN, "RT")) + " vast"), m.lijn_toets == 0 ? GROEN : GEEL});
	else if (m.vast != 0) lijst.push_back({"Je ligt vast. Los" + houd(VASTMAKEN), GROEN});
	else if (m.wil_tip != 0) lijst.push_back({(m.wil_tip > 0 ? "Hang je stootwillen buiten" : "Haal je stootwillen binnen") + houd(STOOTWILLEN), BLAUW});
	else if (m.kan_vast != 0) lijst.push_back({std::string("Vastmaken: druk op ") + toets(v, VASTMAKEN, "X"), BLAUW});
	else if (!m.brug.empty()) lijst.push_back({brug_tekst(m, v), GEEL});
	const size_t van = d.uit.size();
	double y = 192.0;
	for (size_t i = 0; i < lijst.size() && i < 2; i++, y += 62.0) d.pil(28.0 + (tekst_breed(lijst[i].first, 28.0) + 28.0 * 1.6) * 0.5, y, lijst[i].first, lijst[i].second, 28);
	hud_groot(d.uit, van, LINKSBOVEN, v.breed);
}

void fps(Doek& d, const MeterVraag& v) {
	if (v.fps <= 0) return;
	d.vak(v.breed - 122.0, 20.0, 102, 36, ACHTER, 12);
	d.tekst(v.breed - 34.0, 24.0, std::to_string(v.fps) + " fps", WIT, 22, 1);
}

/// Wat er te doen is bij de helling, in de loods en bij het klussen: een regel uitleg, en daaronder de toetsen naast elkaar.
void tip(Doek& d, const Meters& m, const MeterVraag& v, double& y) {
	std::string knoppen;
	for (const KnopTip& k : m.knoppen) knoppen += (knoppen.empty() ? "" : "     ") + (v.controller ? pad_tekst(k.pad) : toets_naam(static_cast<Actie>(k.actie))) + ": " + k.wat;
	for (const std::string* t : {&m.tip, static_cast<const std::string*>(&knoppen)}) {
		if (t->empty()) continue;
		d.pil(v.breed * 0.5, y, *t, t == &m.tip ? BLAUW : GROEN, 32);
		y += 72.0;
	}
}

/// Wie er moet wijken, of hoe het ging.
void voorrang(Doek& d, const Meters& m, const MeterVraag& v, double& y) {
	if (m.voorrang.empty()) return;
	d.pil(v.breed * 0.5, y, m.voorrang, m.voorrang_goed ? GROEN : GEEL, 30);
	y += 72.0;
}

/// Victor wil bij gewoon varen niets in beeld dan de meters (2026-12-29). Een les, parkoers of oefening houdt zijn eigen tekst.
bool stil(const MeterVraag& v) { return !v.les && !wil_aan(MELDINGEN); }

void klaar(Doek& d, size_t van, const Meters& m, const MeterVraag& v, bool toetsen) {
	hud_groot(d.uit, van, MIDDENBOVEN, v.breed);
	if (v.schuiven) BedienPaneel::maak_ruimte(d.uit, van, m, v.breed);
	if (!v.pad_open) roep_lijst(d, m, v.breed, v.controller);
	if (!toetsen || v.pad_open) return;
	van = d.uit.size();
	toets_hulp(d, m, v.controller);
	hud_groot(d.uit, van, LINKSONDER, v.breed);
}

/// Het blok boven in het midden is af; daarna de toetsen links onder.
std::vector<MeterDing> af(Doek& d, size_t van, const Meters& m, const MeterVraag& v, bool toetsen) {
	klaar(d, van, m, v, toetsen);
	fps(d, v);
	return d.uit;
}

/// De Avontuur: waar het roer staat, en de toeren van de motor.
void avontuur(Doek& d, const Meters& m, double x) {
	const double rx = x - 330.0, ry = 940.0, uit = std::fmax(-1.0, std::fmin(1.0, m.motor_roer / 35.0)) * 100.0;
	d.vak(rx - 130.0, ry - 60.0, 260, 172, ACHTER);
	d.vak(rx - 100.0, ry, 200, 16, LEEG, 8);
	d.vak(rx + uit - 9.0, ry - 10.0, 18, 36, std::fabs(uit) < 4.0 ? WIT : GROEN, 6);
	d.tekst(rx, ry - 50.0, "Roer", WIT, 24, 0);
	d.tekst(rx, ry + 52.0, std::to_string(static_cast<int>(std::lround(m.toeren / 10.0) * 10)) + " toeren", DIM, 24, 0);
}

/// In een motorboot: snelheid in km per uur en het gas.
std::vector<MeterDing> motorboot(const Meters& m, const MeterVraag& v) {
	Doek d;
	const double mx = v.breed * 0.5;
	const std::string vaart = std::to_string(static_cast<int>(std::lround(m.vaart_ms * 3.6)));
	d.vak(28, 28, 286, 146, ACHTER);
	d.tekst(52, vaart.size() > 2 ? 48 : 36, vaart, WIT, vaart.size() > 2 ? 56 : 72);
	d.tekst(290, 72, "km per uur", DIM, 28, 1);
	d.tekst(52, 124, m.vliegt_s > 0.12 ? "Los van het water!" : m.turbo ? "TURBO 100 pk" : m.planeert ? "Je planeert" : !m.sleper.empty() ? "Je sleept" : m.motor_vast ? "Ligt vast" : m.vaart_ms > 0.5 ? "Varen" : "Stil", GEEL, 30);
	hud_groot(d.uit, 0, LINKSBOVEN, v.breed);
	size_t van = d.uit.size();
	const double hoog = 170.0, x = v.breed - 120.0, onder = 1006.0, vol = std::fabs(m.gas) * hoog;
	d.vak(x - 60.0, onder - 194.0, 120, 240, ACHTER);
	d.vak(x - 13, onder - hoog, 26, hoog, LEEG, 13);
	if (vol >= 1.0) d.vak(x - 13, onder - std::fmax(vol, 26.0), 26, std::fmax(vol, 26.0), m.gas < 0.0 ? GEEL : GROEN, 13);
	d.tekst(x, onder + 8, m.gas < -0.02 ? "Achteruit" : "Gas", WIT, 24, 0);
	if (m.motor_soort == "avontuur") avontuur(d, m, x);
	hud_groot(d.uit, van, RECHTSONDER, v.breed);
	van = d.uit.size();
	if (stil(v)) return af(d, van, m, v, v.uitleg);
	double y = 108.0;
	if (m.motor_soort == "avontuur") {
		if (!m.landvasten.empty()) {
			d.pil(mx, y, "Vast: " + m.landvasten, BLAUW, 26);
			y += 64.0;
		}
	}
	if (m.slaat_om) d.pil(mx, 36.0, "Omgeslagen! Wacht even", ROOD, 32);
	else if (!m.sleper.empty()) d.pil(mx, 36.0, std::string("Je boot hangt aan de lijn. Los: druk op ") + toets(v, VASTMAKEN, "B"), GROEN, 32);
	else if (m.motor_soort == "avontuur" && (m.motor_vast || !m.landvasten.empty())) d.pil(mx, 36.0, "Losgooien: druk op " + toets(v, VASTMAKEN, "B"), GROEN, 32);
	else if (m.motor_soort == "avontuur" && m.kan_vast != 0 && !m.sluis.empty()) d.pil(mx, 36.0, "Vastmaken: druk op " + toets(v, VASTMAKEN, "B"), BLAUW, 32);
	else if (m.kan_haken) d.pil(mx, 36.0, std::string("Je boot slepen: druk op ") + toets(v, VASTMAKEN, "B"), BLAUW, 32);
	else if (m.kan_uit) d.pil(mx, 36.0, std::string(m.op_schip ? "Stuur loslaten: druk op " : "Uitstappen: druk op ") + toets(v, IN_UIT, "X"), WIT, 32);
	if (m.gas_hoe) {
		d.pil(mx, y, "Gas geven: " + toets(v, GAS_VOORUIT, "RT") + ". Sturen: " + (v.controller ? std::string("linker stick") : toets_naam(STUUR_BB) + " en " + toets_naam(STUUR_SB)), GEEL, 32);
		y += 72.0;
	}
	if (m.motor_klem != 0) {
		d.pil(mx, y, std::string("Je zit klem. Vaar ") + (m.motor_klem > 0 ? "achteruit: " + toets(v, GAS_ACHTERUIT, "LT") : "vooruit: " + toets(v, GAS_VOORUIT, "RT")), GEEL, 32);
		y += 72.0;
	}
	for (const std::string& t : {m.slaat_om ? "" : rib_tekst(m, v), sprint_tekst(m)}) {
		if (t.empty()) continue;
		d.pil(mx, y, t, t[0] == '0' ? GROEN : ROOD, 32);
		y += 72.0;
	}
	voorrang(d, m, v, y);
	onderweg(d, m, v, mx, y);
	if (!v.bericht.empty()) d.pil(mx, std::fmax(250.0, y + 12.0), v.bericht, WIT, 44);
	return af(d, van, m, v, v.uitleg);
}

/// Waar je aan wal heen kunt: een pijltje de goede kant op, de naam en hoeveel meter.
void wegwijzers(Doek& d, const Meters& m) {
	if (m.wegen.empty()) return;
	constexpr double RIJ = 42.0, PIJL = 13.0;
	double breed = 0.0, y = 28.0;
	for (const Wegwijs& w : m.wegen) breed = std::fmax(breed, tekst_breed(w.naam, 26.0));
	d.vak(28, y, breed + 190.0, RIJ * static_cast<double>(m.wegen.size()) + 20.0, ACHTER);
	y += 10.0;
	for (const Wegwijs& w : m.wegen) {
		const double x = 60.0, my = y + RIJ * 0.5, c = std::cos(w.hoek), s = std::sin(w.hoek);
		const auto punt = [&](double voor, double rechts) { return std::pair<float, float>(static_cast<float>(x + s * voor + c * rechts), static_cast<float>(my - c * voor + s * rechts)); };
		const auto top = punt(PIJL, 0.0), r = punt(-PIJL * 0.8, PIJL * 0.75), in = punt(-PIJL * 0.35, 0.0), l = punt(-PIJL * 0.8, -PIJL * 0.75);
		d.vlak({top.first, top.second, r.first, r.second, in.first, in.second, l.first, l.second}, GEEL);
		d.tekst(88, y + 4.0, w.naam, WIT, 26);
		d.tekst(28.0 + breed + 172.0, y + 4.0, std::to_string(static_cast<int>(std::lround(w.ver))) + " m", DIM, 26, 1);
		y += RIJ;
	}
}

/// Aan wal: geen meters, wel wat je hier kunt doen.
std::vector<MeterDing> aan_wal(const Meters& m, const MeterVraag& v) {
	Doek d;
	const double mx = v.breed * 0.5;
	if (!stil(v)) wegwijzers(d, m);
	hud_groot(d.uit, 0, LINKSBOVEN, v.breed);
	const size_t van = d.uit.size();
	double y = 36.0;
	if (stil(v)) {
		tip(d, m, v, y);      // de helling, de loods en het klussen: zonder de toetsen kun je daar niets
		return af(d, van, m, v, v.uitleg);
	}
	if (m.bij_wiel) d.pil(mx, y, "Stuur pakken: druk op " + toets(v, IN_UIT, "X"), GROEN, 32);
	else if (!m.kan_motorboot.empty()) d.pil(mx, y, "In de " + m.kan_motorboot + " stappen: druk op " + toets(v, IN_UIT, "X"), GROEN, 32);
	else if (m.kan_in) {
		d.pil(mx, y, std::string("Instappen: druk op ") + toets(v, IN_UIT, "X"), GROEN, 32);
		y += 72.0;
		if (m.vast == 0 && !v.controller) d.pil(mx, y, "Je boot ligt los. Vastmaken: druk op " + toets_naam(VASTMAKEN), GEEL, 32);
	} else if (!m.bolder.empty()) d.pil(mx, y, "Bolder: " + m.bolder + ", druk op " + toets(v, VASTMAKEN, "LB"), GROEN, 32);
	else if (m.zwemt) d.pil(mx, y, "Zwem naar de kant of naar je boot", BLAUW, 32);
	y += 72.0;
	if (!m.knoppen.empty() && y < 109.0 && !m.kan_in && m.kan_motorboot.empty() && m.bolder.empty()) y = 36.0;
	tip(d, m, v, y);
	onderweg(d, m, v, mx, y);
	if (!v.bericht.empty()) d.pil(mx, std::fmax(250.0, y + 12.0), v.bericht, WIT, 44);
	return af(d, van, m, v, v.uitleg);
}

}  // namespace

std::vector<MeterDing> meterbeeld(const Meters& m, const MeterVraag& v) {
	if (m.klus && !v.pad_open) return klus_scherm(*m.klus, v.breed, v.controller);
	if (!m.motorboot.empty()) return motorboot(m, v);
	if (m.te_voet) return aan_wal(m, v);
	Doek d;
	snelheid(d, m, wil_aan(IN_BEELD) && !v.les);      // bij een les of parkoers staat daar de balk
	hud_groot(d.uit, 0, LINKSBOVEN, v.breed);
	size_t van = d.uit.size();
	const double mx = v.breed - 176.0, onder = 1006.0;
	windroos(d, m, mx, 904.0, wil_aan(IN_BEELD));
	if (wil_aan(IN_BEELD) && !v.schuiven) {
		d.vak(mx - 330.0, onder - 194.0, 172, 240, ACHTER);
		schoot(d, "Groot", m.grootschoot, m.grootzeil_op, mx - 286.0, onder, GROEN);
		schoot(d, "Fok", m.fokkenschoot, m.fok_op, mx - 202.0, onder, m.fok_bak ? GEEL : GROEN);
	}
	if (const std::string stand = stil(v) ? "" : zeilstand_tekst(m, v); !stand.empty()) d.pil(std::fmin(mx, v.breed - 28.0 - tekst_breed(stand, 22.0) * 0.5 - 18.0), 904.0 - 254.0, stand, WIT, 22);
	hud_groot(d.uit, van, RECHTSONDER, v.breed);
	van = d.uit.size();

	const std::string negen = toets(v, VASTMAKEN, "X"), los = v.controller ? "Los: houd " + pad_naam(PAD_L3) + " vast" : "Los: druk op " + toets_naam(VASTMAKEN);
	double y = v.les ? 340.0 : 36.0;
	const auto let_op = [&](const std::string& t, uint32_t k) {
		d.pil(v.breed * 0.5, y, t, k, 32);
		y += 72.0;
	};
	if (stil(v)) {
		if (m.vol) let_op(std::string("Volgelopen! Druk op ") + toets(v, OPNIEUW_TOETS, "X"), ROOD);      // anders kom je niet verder
		return af(d, van, m, v, v.uitleg && !wil_aan(ONTWIKKEL));
	}
	if (!m.sluis.empty() && !v.les) {
		bij_sluis(d, m, v);
		van = d.uit.size();
		return af(d, van, m, v, v.uitleg && !(wil_aan(ONTWIKKEL) && !m.oefent));
	}
	if (!v.les) voorrang(d, m, v, y);
	if (m.vol) let_op(std::string("Volgelopen! Druk op ") + toets(v, OPNIEUW_TOETS, "X"), ROOD);
	else if (m.aan_de_grond && m.vast == 0) let_op(m.zwaard > 0.5 && !v.les ? "Je ligt aan de wal. Zwaard omhoog: " + toets(v, ZWAARD_OP_NEER, "B") : "Je ligt aan de wal", GEEL);
	if (m.water_kg > 1.0 && !m.vol) let_op(m.hoost ? std::string("Aan het hozen") : v.controller ? "Water in de boot. Hozen: houd " + pad_naam(PAD_L3) + " vast" : "Water in de boot. Hozen: druk op " + toets_naam(HOZEN), GEEL);
	const bool in_wind = m.zeiltip == ZeilTip::IN_WIND_LINKS || m.zeiltip == ZeilTip::IN_WIND_RECHTS;      // die staat er ook in een parkoers
	if (const std::string t = (v.les && !in_wind) || m.vol ? "" : zeiltip_tekst(m, v); !t.empty()) let_op(t, m.zeiltip == ZeilTip::HELLING ? ROOD : GEEL);
	if (m.fok_bak && !in_wind) let_op(std::string("De fok staat aan de verkeerde kant. Fok over: ") + toets(v, FOK_OVER, "A"), GEEL);
	if (!m.sleper.empty()) let_op("Je hangt aan de " + m.sleper + ". " + los, GROEN);
	else if (m.vast != 0) let_op(m.vast == 3 ? (v.controller ? "Je ligt voor anker. Ophalen: houd " + pad_naam(PAD_L3) + " vast" : "Je ligt voor anker. Ophalen: druk op " + toets_naam(VASTMAKEN)) : m.vast == 2 ? "Vast aan de paal. Los: druk op " + negen : "Je ligt vast. " + los, GROEN);
	else if (m.kan_vast != 0 && !v.les) let_op(std::string(m.kan_vast == 2 ? "Lijn om de paal" : "Vastmaken") + ": druk op " + negen, BLAUW);
	if (!m.ponton.empty() && !v.les && m.vast == 0) let_op("Je bent bij " + m.ponton + ". Oefenen: " + (v.controller ? "houd " + pad_naam(PAD_L3) + " vast" : "druk op " + toets_naam(OEFENEN)), BLAUW);
	if (!v.les) tip(d, m, v, y);
	if (!v.les) onderweg(d, m, v, v.breed * 0.5, y);
	if (m.kan_uit && !v.les && (m.vast != 0 || !v.controller)) let_op(std::string("Uitstappen: druk op ") + toets(v, IN_UIT, "X"), WIT);
	if (!v.bericht.empty() && !v.les) d.pil(v.breed * 0.5, std::fmax(250.0, y + 12.0), v.bericht, WIT, 44);
	return af(d, van, m, v, v.uitleg && !v.les && !(wil_aan(ONTWIKKEL) && !m.oefent));      // in de ontwikkelmodus staan daar de schuiven
}

}  // namespace vletspel
