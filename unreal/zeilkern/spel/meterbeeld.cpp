// De meters: snelheid en schoten. De ene melding staat in melding.cpp, de windroos in windroos.cpp, de uitleg van de toetsen in toets_hulp.cpp.
#include "meterbeeld.h"
#include "bedien_paneel.h"
#include "hud_maat.h"
#include "melding.h"
#include "roepen.h"
#include "voorkeuren.h"

#include <cmath>
#include <cstdio>

namespace vletspel {

namespace {

using namespace kleur;

constexpr double RECHT = 8.0;      // graden: zo recht van voren of van achteren heeft de wind geen kant
constexpr int TE_SCHEEF = 25;      // graden helling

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

void fps(Doek& d, const MeterVraag& v) {
	if (v.fps <= 0) return;
	d.vak(v.breed - 122.0, 20.0, 102, 36, ACHTER, 12);
	d.tekst(v.breed - 34.0, 24.0, std::to_string(v.fps) + " fps", WIT, 22, 1);
}

/// De melding en de toetsen links onder. In een les staat de melding onder de balk.
std::vector<MeterDing> af(Doek& d, const Meters& m, const MeterVraag& v, bool toetsen, bool balk = false) {
	size_t van = d.uit.size();
	if (v.les || wil_aan(MELDINGEN) || m.vol || !m.knoppen.empty()) teken_melding(d, kies_melding(m, v), v.breed * 0.5, balk ? 340.0 : 28.0);
	hud_groot(d.uit, van, MIDDENBOVEN, v.breed);
	if (v.schuiven) BedienPaneel::maak_ruimte(d.uit, van, m, v.breed);
	if (!v.pad_open) roep_lijst(d, m, v.breed, v.controller);
	if (toetsen && !v.pad_open) {
		van = d.uit.size();
		toets_hulp(d, m, v.controller);
		hud_groot(d.uit, van, LINKSONDER, v.breed);
	}
	fps(d, v);
	return d.uit;
}

/// Waar het roer of de motor staat, bij elke motorboot (Victor, 2026-12-29); op de Avontuur ook de toeren.
void roerstand(Doek& d, const Meters& m, double x) {
	const bool toeren = m.motor_soort == "avontuur";
	const double rx = x - 200.0, ry = toeren ? 940.0 : 994.0, uit = std::fmax(-1.0, std::fmin(1.0, m.motor_roer)) * 100.0;
	d.vak(rx - 130.0, ry - 60.0, 260, 1052.0 - ry + 60.0, ACHTER);
	d.vak(rx - 100.0, ry, 200, 16, LEEG, 8);
	d.vak(rx - 1.5, ry - 6.0, 3, 28, DIM, 1);
	d.vak(rx + uit - 9.0, ry - 10.0, 18, 36, std::fabs(uit) < 4.0 ? WIT : GROEN, 6);
	d.tekst(rx, ry - 50.0, "Roer", WIT, 24, 0);
	if (toeren) d.tekst(rx, ry + 52.0, std::to_string(static_cast<int>(std::lround(m.toeren / 10.0) * 10)) + " toeren", DIM, 24, 0);
}

/// km per uur, met een cijfer achter de komma: zo zie je of je langzaam harder of zachter gaat. De snelle RIB heeft dat niet nodig (Victor, 2026-12-29).
std::string vaart_tekst(const Meters& m) {
	char t[16];
	std::snprintf(t, sizeof t, m.motor_soort == "rib" ? "%.0f" : "%.1f", std::fabs(m.vaart_ms * 3.6));
	for (char* c = t; *c; c++) if (*c == '.') *c = ',';
	return t;
}

/// In een motorboot: snelheid in km per uur en het gas.
std::vector<MeterDing> motorboot(const Meters& m, const MeterVraag& v) {
	Doek d;
	const std::string vaart = vaart_tekst(m);
	d.vak(28, 28, 286, 146, ACHTER);
	d.tekst(52, vaart.size() > 2 ? 48 : 36, vaart, WIT, vaart.size() > 2 ? 56 : 72);
	d.tekst(290, 72, "km per uur", DIM, 28, 1);
	d.tekst(52, 124, m.vliegt_s > 0.12 ? "Los van het water!" : m.turbo ? "TURBO 100 pk" : m.planeert ? "Je planeert" : !m.sleper.empty() ? "Je sleept" : m.motor_vast ? "Ligt vast" : m.vaart_ms > 0.5 ? "Varen" : "Stil", GEEL, 30);
	hud_groot(d.uit, 0, LINKSBOVEN, v.breed);
	const size_t van = d.uit.size();
	const double hoog = 170.0, x = v.breed - 120.0, onder = 1006.0, vol = std::fabs(m.gas) * hoog;
	d.vak(x - 60.0, onder - 194.0, 120, 240, ACHTER);
	d.vak(x - 13, onder - hoog, 26, hoog, LEEG, 13);
	if (m.neutraal) d.vak(x - 9, onder - 22, 18, 18, WIT, 9);      // een wit bolletje: hij staat in neutraal (Victor, 2026-12-29)
	else if (vol >= 1.0) d.vak(x - 13, onder - std::fmax(vol, 26.0), 26, std::fmax(vol, 26.0), m.gas < 0.0 ? GEEL : GROEN, 13);
	d.tekst(x, onder + 8, m.gas < -0.02 && !m.neutraal ? "Achteruit" : "Gas", WIT, 24, 0);
	roerstand(d, m, x);
	hud_groot(d.uit, van, RECHTSONDER, v.breed);
	return af(d, m, v, v.uitleg);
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

/// Aan wal: geen meters. Met de toetsen (H) komen ook de pijltjes naar je boot en de loods in beeld.
std::vector<MeterDing> aan_wal(const Meters& m, const MeterVraag& v) {
	Doek d;
	if (v.uitleg) wegwijzers(d, m);
	hud_groot(d.uit, 0, LINKSBOVEN, v.breed);
	return af(d, m, v, v.uitleg);
}

}  // namespace

std::vector<MeterDing> meterbeeld(const Meters& m, const MeterVraag& v) {
	if (m.klus && !v.pad_open) return klus_scherm(*m.klus, v.breed, v.controller);
	if (!m.motorboot.empty()) return motorboot(m, v);
	if (m.te_voet) return aan_wal(m, v);
	Doek d;
	snelheid(d, m, wil_aan(IN_BEELD) && !v.les);      // bij een les of parkoers staat daar de balk
	hud_groot(d.uit, 0, LINKSBOVEN, v.breed);
	const size_t van = d.uit.size();
	const double mx = v.breed - 176.0, onder = 1006.0;
	windroos(d, m, mx, 904.0, wil_aan(IN_BEELD));
	if (wil_aan(IN_BEELD) && !v.schuiven) {
		d.vak(mx - 330.0, onder - 194.0, 172, 240, ACHTER);
		schoot(d, "Groot", m.grootschoot, m.grootzeil_op, mx - 286.0, onder, GROEN);
		schoot(d, "Fok", m.fokkenschoot, m.fok_op, mx - 202.0, onder, m.fok_bak ? GEEL : GROEN);
	}
	hud_groot(d.uit, van, RECHTSONDER, v.breed);
	return af(d, m, v, v.uitleg && !v.les && !(wil_aan(ONTWIKKEL) && !m.oefent), v.les);      // in de ontwikkelmodus staan daar de schuiven
}

}  // namespace vletspel
