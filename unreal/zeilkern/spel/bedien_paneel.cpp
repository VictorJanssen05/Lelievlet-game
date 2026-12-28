// De schuiven en knoppen om met de muis te varen. Rechts onder staan roer en schoten, links de trim van de ontwikkelmodus.
#include "bedien_paneel.h"

#include <algorithm>
#include <cmath>
#include <cstdio>

#include "hud_maat.h"
#include "voorkeuren.h"

namespace vletspel {

using namespace kleur;

namespace {

constexpr double ONDER = 1006.0, HOOG = 170.0;                    // de schoten, net zo groot als in meterbeeld.cpp
constexpr double LX = 28.0, LY = 190.0, LB = 480.0, RIJ = 54.0;   // het blok links
constexpr double KB = 148.0, KH = 42.0, KSTAP = 50.0;             // een knop in dat blok
constexpr double ROER_B = 300.0;
constexpr double RUIM = 26.0;                                     // zo ver naast een schuif mag je klikken

struct Naam { Actie actie; const char* naam; };
const Naam KNOPPEN[] = {{WIND_MINDER, "Wind min"}, {WIND_MEER, "Wind plus"}, {WIND_DRAAIEN, "Wind draaien"}, {ZWAARD_OP_NEER, "Zwaard"}, {FOK_OVER, "Fok over"}, {CAMERA_TOETS, "Camera"},
		{HIJS_GROOT, "Grootzeil"}, {HIJS_FOK, "Fok op, neer"}, {REVEN, "Reven"}, {STORMFOK_OM, "Stormfok"}, {HOZEN, "Hozen"}, {UITZIT_AUTO, "Uitzitten"},
		{UITLEG_PIJLEN, "Pijlen"}, {UITLEG_DRUK, "Druk"}, {UITLEG_STROOM, "Stroming"}, {UITLEG_PUNTEN, "Punten"}, {UITLEG_METEN, "Cijfers"}, {UITLEG_GRAFIEKEN, "Grafieken"}};
constexpr int TRIMMEN[] = {Zet::SCOUTS, Zet::PLAATS, Zet::UITZITTEN, Zet::PIEKEVAL, Zet::ONDERLIJK, Zet::LEIOOG};

double stand(int wat, const Meters& m) {
	switch (wat) {
		case Zet::ROER: return m.roer;
		case Zet::GROOT: return m.grootschoot;
		case Zet::FOK: return m.fokkenschoot;
		case Zet::SCOUTS: return m.scouts;
		case Zet::PLAATS: return m.plaats;
		case Zet::UITZITTEN: return m.uitzitten;
		case Zet::PIEKEVAL: return m.piekeval;
		case Zet::ONDERLIJK: return m.onderlijk;
		default: return m.leioog;
	}
}

std::string kant(double w, const char* min, const char* plus) {
	return std::fabs(w) < 0.05 ? "midden" : std::to_string(std::lround(std::fabs(w) * 100.0)) + "% " + (w < 0.0 ? min : plus);
}

std::string tekst_van(int wat, const Meters& m) {
	const double w = stand(wat, m);
	const std::string deel = std::to_string(std::lround(w * 100.0)) + "%";
	switch (wat) {
		case Zet::SCOUTS: return "Aan boord: " + std::to_string(m.scouts);
		case Zet::PLAATS: return "Voor of achter: " + kant(w, "achterin", "voorin");
		case Zet::UITZITTEN: return "Uitzitten: " + kant(w, "bakboord", "stuurboord") + (m.vanzelf_uitzitten ? ", vanzelf" : "");
		case Zet::PIEKEVAL: return "Piekeval: " + deel;
		case Zet::ONDERLIJK: return "Onderlijk: " + deel;
		default: return "Leioog van de fok: " + deel;
	}
}

}  // namespace

static double maat_links(double breed) { return std::fmin(1.15, hud_maat(breed)); }

double BedienPaneel::maat(bool links) const { return links ? maat_links(breed) : hud_maat(breed); }

/// In een les kiest de les het weer en de trim, en staat op die plek de uitleg.
bool BedienPaneel::met_trim(const Meters& m) { return wil_aan(ONTWIKKEL) && !m.in_les && !m.oefent; }

void BedienPaneel::maak_ruimte(std::vector<MeterDing>& uit, size_t van, const Meters& m, double breed) {
	const double k = maat_links(breed);
	if (met_trim(m)) naast_paneel(uit, van, HUD_RAND + (LX + LB - HUD_RAND) * k, HUD_RAND + (LY - HUD_RAND) * k);
}

BedienPaneel::Muis BedienPaneel::naar(const Muis& m, bool links) const {
	Muis u = m;
	const double ax = links ? HUD_RAND : breed - HUD_RAND, ay = links ? HUD_RAND : HUD_ONDER;
	u.x = ax + (m.x - ax) / maat(links);
	u.y = ay + (m.y - ay) / maat(links);
	return u;
}

void BedienPaneel::leg(int minst) {
	schuiven.clear();
	knoppen.clear();
	const double mx = breed - 176.0;      // het midden van de windroos
	schuiven.push_back({Zet::GROOT, mx - 286.0, ONDER - HOOG, HOOG, true, 0.0, 1.0, false});
	schuiven.push_back({Zet::FOK, mx - 202.0, ONDER - HOOG, HOOG, true, 0.0, 1.0, false});
	schuiven.push_back({Zet::ROER, mx - 370.0 - ROER_B, ONDER + 10.0, ROER_B, false, -1.0, 1.0, false});
	if (!trim) return;
	double y = LY + 14.0;
	for (const int wat : TRIMMEN) {
		const bool heen = wat == Zet::PLAATS || wat == Zet::UITZITTEN, scouts = wat == Zet::SCOUTS;
		schuiven.push_back({wat, LX + 22.0, y + 38.0, LB - 44.0, false, scouts ? 1.0 * minst : heen ? -1.0 : 0.0, scouts ? 4.0 : 1.0, true});
		y += RIJ;
	}
	y += 14.0;
	int nr = 0;
	for (const Naam& n : KNOPPEN) {
		knoppen.push_back({n.actie, LX + 10.0 + nr % 3 * (KB + 8.0), y + nr / 3 * KSTAP});
		nr++;
	}
}

void BedienPaneel::werk(double b, bool tonen, const Muis& muis, const Meters& m) {
	zetten.clear();
	knop = ACTIES;
	breed = b;
	trim = met_trim(m);
	open = tonen && (wil_aan(ONTWIKKEL) || wil_aan(MUIS_STUREN)) && !m.te_voet && m.motorboot.empty() && !m.klus;
	if (!open || !muis.vast) {
		vast = -1;
		op_knop = false;
	}
	if (!open) return;
	leg(m.scouts_min);
	if (muis.klik) {
		vast = -1;
		op_knop = false;
		for (size_t i = 0; i < schuiven.size(); i++) {
			const Schuif& s = schuiven[i];
			const Muis p = naar(muis, s.links);
			const double langs = s.staand ? p.y - s.y : p.x - s.x, naast = s.staand ? p.x - s.x : p.y - s.y, ruim = s.links ? 13.0 : RUIM;
			if (langs > -20.0 && langs < s.lang + 20.0 && std::fabs(naast) < ruim) vast = static_cast<int>(i);
		}
		const Muis p = naar(muis, true);
		for (const Knop& k : knoppen) {
			if (p.x < k.x || p.x > k.x + KB || p.y < k.y || p.y > k.y + KH) continue;
			knop = k.actie;
			op_knop = true;
		}
		// naast een schuif, maar wel op het blok: dan draait de camera ook niet
		op_knop = op_knop || (trim && p.x > LX && p.x < LX + LB && p.y > LY && p.y < knoppen.back().y + KH);
	}
	if (vast < 0 || vast >= static_cast<int>(schuiven.size())) return;
	const Schuif& s = schuiven[static_cast<size_t>(vast)];
	const Muis p = naar(muis, s.links);
	const double deel = std::clamp((s.staand ? p.y - s.y : p.x - s.x) / s.lang, 0.0, 1.0);
	double w = s.min + deel * (s.max - s.min);
	if (s.wat == Zet::SCOUTS) w = std::round(w);
	if (s.min < 0.0 && std::fabs(w) < 0.04) w = 0.0;      // het midden is makkelijk te vinden
	zetten.push_back({static_cast<Zet::Wat>(s.wat), w});
}

std::vector<MeterDing> BedienPaneel::beeld(const Meters& m) const {
	Doek d;
	if (!open) return d.uit;
	const double mx = breed - 176.0;
	d.vak(mx - 330.0, ONDER - 194.0, 172, 240, ACHTER);
	d.vak(mx - 394.0 - ROER_B, ONDER - 46.0, ROER_B + 48.0, 92, ACHTER);
	d.tekst(mx - 370.0 - ROER_B * 0.5, ONDER - 38.0, "Roer", WIT, 24, 0);
	const auto schuif = [&](const Schuif& s) {
		const double deel = std::clamp((stand(s.wat, m) - s.min) / (s.max - s.min), 0.0, 1.0) * s.lang;
		if (s.staand) {      // vol is strak, net als in de gewone meters
			const bool op = s.wat == Zet::GROOT ? m.grootzeil_op : m.fok_op;
			const uint32_t k = !op ? DIM : s.wat == Zet::FOK && m.fok_bak ? GEEL : GROEN;
			d.vak(s.x - 8, s.y, 16, s.lang, LEEG, 8);
			if (s.lang - deel > 16.0) d.vak(s.x - 8, s.y + deel, 16, s.lang - deel, k, 8);
			d.vak(s.x - 26, s.y + deel - 10.0, 52, 20, WIT, 10);
			d.tekst(s.x, ONDER + 12.0, s.wat == Zet::GROOT ? "Groot" : "Fok", op ? WIT : DIM, 24, 0);
			return;
		}
		const double dik = s.links ? 8.0 : 14.0, k = s.links ? 11.0 : 17.0;
		d.vak(s.x, s.y - dik * 0.5, s.lang, dik, LEEG, dik * 0.5);
		if (s.min < 0.0) d.vak(s.x + s.lang * 0.5 - 1.5, s.y - dik, 3, dik * 2.0, DIM, 1);
		d.vak(s.x + deel - k * 0.5, s.y - k, k, k * 2.0, vast >= 0 && schuiven[static_cast<size_t>(vast)].wat == s.wat ? GEEL : WIT, 5);
	};
	for (const Schuif& s : schuiven) if (!s.links) schuif(s);
	schaal_dingen(d.uit, 0, breed - HUD_RAND, HUD_ONDER, maat(false));
	if (!trim) return d.uit;
	const size_t van = d.uit.size();
	d.vak(LX, LY, LB, knoppen.back().y + KH + 12.0 - LY, ACHTER);
	for (const Schuif& s : schuiven) {
		if (!s.links) continue;
		d.tekst(s.x, s.y - 34.0, tekst_van(s.wat, m), WIT, 20);
		schuif(s);
	}
	int nr = 0;
	for (const Knop& k : knoppen) {
		d.vak(k.x, k.y, KB, KH, knop == k.actie ? KNOP_AAN : KNOP, 10);
		d.tekst(k.x + KB * 0.5, k.y + 9.0, KNOPPEN[nr++].naam, WIT, 20, 0);
	}
	schaal_dingen(d.uit, van, HUD_RAND, HUD_RAND, maat(true));
	return d.uit;
}

}  // namespace vletspel
