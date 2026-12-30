// Welke melding er staat, en hoe hij eruitziet. Bovenaan in elke lijst staat wat voorgaat.
// Victor (2026-12-29): meldingen stapelden zich op, zagen er allemaal anders uit en vulden het halve scherm.
#include "melding.h"

#include <cmath>
#include <initializer_list>

#include "pad_namen.h"
#include "toetsen.h"

namespace vletspel {

using namespace kleur;

namespace {

constexpr double LETTER = 25.0, HOOG = 50.0, TOETS = 34.0, RUIM = 12.0, TUSSEN = 26.0, BREEDST = 760.0;

struct Kiezer {
	const Meters& m;
	const MeterVraag& v;

	/// pad: de naam op een Xbox-controller.
	Melding::Knopje knop(Actie a, const std::string& pad, const std::string& wat) const { return {v.controller ? pad_tekst(pad) : toets_naam(a), wat}; }
	Melding een(Actie a, const char* pad, const std::string& wat) const { return {"", {knop(a, pad, wat)}}; }

	Melding tip() const;
	Melding vast() const;
	Melding sluis(const char* pad_vast) const;
	Melding vlet() const;
	Melding motorboot() const;
	Melding wal() const;
	Melding helling() const;
};

/// Iets aan het zeilen dat beter kan (zeil_tips.h).
Melding Kiezer::tip() const {
	switch (m.zeiltip) {
		case ZeilTip::KLEM: return een(GROOT_VIER, "LT", "Afduwen");
		case ZeilTip::GIEK: return een(GROOT_AAN, "RT", "Schoot aantrekken");
		case ZeilTip::HELLING: return een(GROOT_VIER, "RB", "Schoot vieren");
		case ZeilTip::IN_WIND_LINKS:
		case ZeilTip::IN_WIND_RECHTS: {      // met de fok bak draait de boeg het snelst weg
			const bool links = m.zeiltip == ZeilTip::IN_WIND_LINKS;
			if (m.fok_op && !m.fok_bak) return een(FOK_OVER, "A", links ? "Fok bak en stuur naar links" : "Fok bak en stuur naar rechts");
			return {links ? "Stuur naar links" : "Stuur naar rechts", {}};
		}
		case ZeilTip::BOEG_DIEP: return een(BEM_ACHTER, "L3", "Bemanning naar achteren");
		case ZeilTip::SPIEGEL_DIEP: return een(BEM_VOOR, "L3", "Bemanning naar voren");
		case ZeilTip::DRIJFT_AF: return m.zwaard < 0.5 ? een(ZWAARD_OP_NEER, "B", "Zwaard omlaag") : Melding();
		case ZeilTip::TE_LOS: return een(GROOT_AAN, "RT", "Schoot aantrekken");
		case ZeilTip::TE_STRAK: return een(GROOT_VIER, "RB", "Schoot vieren");
		case ZeilTip::WRIKT_TEGEN: return m.brug.empty() ? een(HIJS_GROOT, "L3", "Zeilen hijsen") : een(WIND_MINDER, "L3", "Minder wind");
		case ZeilTip::GEEN: break;
	}
	return {};
}

Melding Kiezer::vast() const {
	if (!m.sleper.empty()) return m.hulp.empty() ? een(VASTMAKEN, "L3", v.controller ? "Sleep los" : "Vasthouden: sleep los") : Melding{m.hulp, {}};
	if (!m.langszij.empty()) return een(VASTMAKEN, "L3", "Langszij los");
	if (m.vast == 0) return {};
	Melding w = een(VASTMAKEN, m.vast == 2 ? "X" : "L3", m.vast == 3 ? "Anker ophalen" : "Losgooien");
	if (m.kan_uit && !v.les && !(v.controller && m.vast == 2)) w.knopjes.push_back(knop(IN_UIT, "X", "Uitstappen"));
	return w;
}

/// Bij een sluis of een lage brug: de lijnen, de knop van de sluis, en vastmaken.
Melding Kiezer::sluis(const char* pad_vast) const {
	if (!m.sluis.empty()) {
		if (!m.lijnen.empty()) return m.lijn_toets == 0 ? Melding{m.lijnen, {}} : m.lijn_toets > 0 ? een(GROOT_VIER, "RB", m.lijnen) : een(GROOT_AAN, "RT", m.lijnen);
		const auto met = [&](const char* t) { return m.sluis.find(t) != std::string::npos; };
		if (met("Maak je boot") && m.kan_vast != 0) return een(VASTMAKEN, pad_vast, "Vastmaken");
		if (met("Maak los")) return een(VASTMAKEN, m.motorboot.empty() ? "L3" : "B", "Groen licht: losgooien");
		Melding w;
		if (m.sluis_knop) w = een(SLUIS_TOETS, "L3", met("Openen") ? "Sluis openen" : m.sluis);
		if (m.wil_tip != 0 && (m.sluis_knop || met("open.") || met("Goed zo"))) w.knopjes.push_back(knop(STOOTWILLEN, "L3", m.wil_tip > 0 ? "Stootwillen buiten" : "Stootwillen binnen"));
		else if (m.kan_vast != 0 && m.vast == 0 && !m.motor_vast && m.sluis_knop) w.knopjes.push_back(knop(VASTMAKEN, pad_vast, "Vastmaken"));
		return w.leeg() ? Melding{m.sluis, {}} : w;
	}
	if (m.brug.ends_with("Stuurhut omlaag")) return een(STUURHUT_TOETS, "L3", "Lage brug: stuurhut omlaag");
	return {m.brug, {}};
}

Melding Kiezer::helling() const {
	Melding w;
	for (const KnopTip& k : m.knoppen) w.knopjes.push_back(knop(static_cast<Actie>(k.actie), k.pad, k.wat));
	if (w.leeg()) w.zin = m.tip;
	return w;
}

Melding Kiezer::vlet() const {
	const bool vrij = !v.les, in_wind = m.zeiltip == ZeilTip::IN_WIND_LINKS || m.zeiltip == ZeilTip::IN_WIND_RECHTS;      // die staat er ook in een parkoers
	if (m.vol && m.in_race) return een(HOZEN, "L3", "Volgelopen: hozen");
	if (m.vol) return een(OPNIEUW_TOETS, "X", "Volgelopen: opnieuw");
	if (vrij && !v.bericht.empty()) return {v.bericht, {}};
	if (vrij && !m.voorrang.empty()) return {m.voorrang, {}};
	Melding w;
	if (vrij && m.kan_vast != 0 && m.vast == 0 && m.sluis.empty()) {
		w = een(VASTMAKEN, "X", m.kan_vast == 2 ? "Lijn om de paal" : "Aanleggen");
		if (!m.ponton.empty()) w.knopjes.push_back(knop(OEFENEN, "L3", "Oefenen"));
		else if (m.kan_uit && !v.controller) w.knopjes.push_back(knop(IN_UIT, "X", "Uitstappen"));
		return w;
	}
	if (vrij && !m.kan_langs.empty() && m.sleep_wie.empty()) return een(VASTMAKEN, "X", "Aanleggen op " + m.kan_langs);
	if (vrij && m.zeiltip == ZeilTip::KLEM) return tip();
	if (m.aan_de_grond && m.vast == 0) return vrij && m.zwaard > 0.5 ? een(ZWAARD_OP_NEER, "B", "Aan de grond: zwaard omhoog") : Melding{"Je ligt aan de wal", {}};
	if (m.water_kg > 25.0 && !m.hoost) return een(HOZEN, "L3", "Hozen");
	if (vrij && (!m.sluis.empty() || !m.brug.empty()) && !(m.zeiltip == ZeilTip::WRIKT_TEGEN && m.sluis.empty())) return sluis("X");
	if (w = vast(); !w.leeg()) return w;
	if (vrij || in_wind) if (w = m.zeiltip == ZeilTip::TE_LOS || m.zeiltip == ZeilTip::TE_STRAK ? Melding() : tip(); !w.leeg()) return w;
	if (!m.hulp.empty()) return {m.hulp, {}};
	if (vrij && m.kan_haken) return een(VASTMAKEN, "L3", "Achter de " + m.haak_wie + " hangen");
	if (vrij && m.kan_mee) return een(VASTMAKEN, "L3", "Boot slepen");
	if (vrij && m.vast == 0 && !m.sleep_wie.empty()) return een(VASTMAKEN, "L3", v.controller ? "Sleep los" : "Vasthouden: sleep los");
	if (m.fok_bak) return een(FOK_OVER, "A", "Fok over");
	if (!vrij) return {};
	if (!m.ponton.empty()) w.knopjes.push_back(knop(OEFENEN, "L3", "Oefenen"));
	if (m.kan_uit && !v.controller) w.knopjes.push_back(knop(IN_UIT, "X", "Uitstappen"));
	if (!w.leeg()) return w;
	if (w = helling(); !w.leeg()) return w;
	if (!m.grootzeil_op && !m.fok_op && !m.roeit && !m.wrikt) return {"", {knop(GROOT_AAN, "RT", "Wrikken"), knop(HIJS_GROOT, "L3", "Zeilen hijsen")}};
	return tip();
}

Melding Kiezer::motorboot() const {
	if (m.slaat_om) return {"Omgeslagen! Wacht even", {}};
	switch (m.rib_let_op) {
		case RibLetOp::GAAT_OM:
		case RibLetOp::LUCHT:
		case RibLetOp::TE_STEIL: return {"Gas los!", {}};
		case RibLetOp::WIEBELT:
		case RibLetOp::STAMPT: return een(MOTOR_IN, "LB", "Motor rechtop");
		case RibLetOp::NIETS: break;
	}
	if (!v.bericht.empty()) return {v.bericht, {}};
	if (!m.voorrang.empty()) return {m.voorrang, {}};
	if (m.motor_klem != 0) return m.motor_klem > 0 ? een(GAS_ACHTERUIT, "LT", "Klem: achteruit") : een(GAS_VOORUIT, "RT", "Klem: vooruit");
	const bool avontuur = m.motor_soort == "avontuur", ligt = avontuur && (m.motor_vast || !m.landvasten.empty());
	if (!m.sluis.empty() || !m.brug.empty()) {
		Melding w = sluis("B");
		if (ligt && w.knopjes.size() < 2) w.knopjes.push_back(knop(VASTMAKEN, "B", "Losgooien"));
		return w;
	}
	if (!m.langszij.empty() && !avontuur) return een(VASTMAKEN, "B", "Langszij los");
	if (!m.geef_wie.empty() && !ligt) return een(VASTMAKEN, "B", "Sleep achter " + m.geef_wie + " hangen");
	if (!m.sleper.empty() && !ligt) return m.kan_haken ? een(VASTMAKEN, "B", "Nog een boot erbij") : een(VASTMAKEN, "B", "Vasthouden: sleep los");
	if (!m.gesleept.empty() && !ligt) return een(VASTMAKEN, "B", "Vasthouden: lijn los");
	if (m.krabt) return m.ketting_op ? Melding{"Het anker krabt", {}} : een(KETTING_TOETS, "L3", "Anker krabt: meer ketting");
	Melding w;
	if (!ligt && m.anker == 2) w.knopjes.push_back(knop(ANKER_TOETS, "L3", "Anker ophalen"));      // boten::Anker::LIGT
	else if (ligt) w.knopjes.push_back(knop(VASTMAKEN, "B", m.ole.empty() ? "Losgooien" : m.ole));
	else if (!m.ole.empty() && !m.kan_haken) w.knopjes.push_back(knop(VASTMAKEN, "B", m.ole));
	else if (!m.kan_langs.empty()) w.knopjes.push_back(knop(VASTMAKEN, "B", "Langszij vastmaken"));
	else if (m.kan_haken) w.knopjes.push_back(knop(VASTMAKEN, "B", m.hang_wie.empty() ? "Boot slepen" : "Achter de " + m.hang_wie));
	else if (m.kan_afduwen) w.knopjes.push_back(knop(AFDUWEN, "pijltje omlaag", "Afduwen"));
	else if (m.gas_hoe) w.knopjes.push_back(knop(GAS_VOORUIT, "RT", m.roeit ? "Roeien" : "Gas geven"));
	if (m.kan_uit) w.knopjes.push_back(knop(IN_UIT, "X", m.op_schip ? "Stuur loslaten" : "Uitstappen"));
	return w.leeg() ? Melding{sprint_tekst(m), {}} : w;
}

Melding Kiezer::wal() const {
	if (!v.bericht.empty()) return {v.bericht, {}};
	if (m.mee_motor >= 0) return een(IN_UIT, "X", m.stuur_vrij ? "Stuur pakken" : m.op_dek ? "Opstaan" : "Uitstappen");
	if (!m.tros.empty()) {
		Melding w = een(VASTMAKEN, "LB", m.tros);
		if (!m.tros_anders.empty()) w.knopjes.push_back(knop(GEBRUIKEN, "RB", m.tros_anders));
		else if (!m.lier.empty()) w.knopjes.push_back(knop(GEBRUIKEN, "RB", m.lier));
		if (m.tros_kies) w.knopjes.push_back(knop(KIES_VOLGENDE, "pijltje rechts", "andere paal"));
		return w;
	}
	if (m.bij_wiel) return een(IN_UIT, "X", "Stuur pakken");
	if (!m.mee_met.empty()) return een(IN_UIT, "X", "Meevaren met " + m.mee_met);
	if (!m.kan_motorboot.empty()) return een(IN_UIT, "X", "In de " + m.kan_motorboot + " stappen");
	if (m.kan_in) {
		Melding w = een(IN_UIT, "X", "Instappen");
		if (m.vast == 0 && !v.controller) w.knopjes.push_back(knop(VASTMAKEN, "LB", "Boot vastmaken"));
		return w;
	}
	if (m.kan_zitten) return een(IN_UIT, "X", "Gaan zitten");
	if (!m.bolder.empty() || !m.lier.empty()) {
		Melding w;
		if (!m.bolder.empty()) w.knopjes.push_back(knop(VASTMAKEN, "LB", m.bolder));
		if (m.lijn_m > 0.0) {
			w.knopjes.push_back(knop(LIJN_STRAK, "pijltje omhoog", "strakker"));
			w.knopjes.push_back(knop(LIJN_LOS, "pijltje omlaag", "losser: " + std::to_string(static_cast<int>(std::lround(m.lijn_m))) + " m"));
		} else if (!m.lier.empty()) w.knopjes.push_back(knop(GEBRUIKEN, "RB", m.lier));
		return w;
	}
	if (!m.dek_sleep.empty()) return een(VASTMAKEN, "LB", m.dek_sleep);
	if (const Melding w = helling(); !w.leeg()) return w;
	if (m.zwemt) return {"Zwem naar de kant of je boot", {}};
	return sluis("LB");
}

/// De vier figuurtjes van een PlayStation-controller; 0 = een gewone naam.
char figuur(const std::string& knop) { return knop == "Vierkant" ? 'v' : knop == "Rondje" ? 'o' : knop == "Kruisje" ? 'x' : knop == "Driehoek" ? 'd' : 0; }

double knop_breed(const std::string& knop) { return figuur(knop) ? TOETS : std::fmax(TOETS, tekst_breed(knop, LETTER - 3.0) + 18.0); }

void teken_knop(Doek& d, const std::string& knop, double x, double y) {
	const double b = knop_breed(knop), mx = x + b * 0.5, my = y + TOETS * 0.5;
	d.vak(x, y, b, TOETS, LEEG, 9.0);
	const auto lijn = [&](std::initializer_list<double> l) {
		std::vector<float> p;
		int i = 0;
		for (const double w : l) p.push_back(static_cast<float>((i++ % 2 ? my : mx) + w));
		d.lijn(p, WIT, 3.0);
	};
	switch (figuur(knop)) {
		case 'v': return lijn({-8, -8, 8, -8, 8, 8, -8, 8, -8, -8});
		case 'd': return lijn({0, -10, 10, 7, -10, 7, 0, -10});
		case 'o': return d.lijn(boog(mx, my, 9.0, 0.0, 360.0, 24), WIT, 3.0);
		case 'x':
			lijn({-8, -8, 8, 8});
			return lijn({-8, 8, 8, -8});
		default: d.tekst(mx, y + 4.0, knop, WIT, LETTER - 3.0, 0);
	}
}

}  // namespace

Melding kies_melding(const Meters& m, const MeterVraag& v) {
	const Kiezer k{m, v};
	return !m.motorboot.empty() ? k.motorboot() : m.te_voet ? k.wal() : k.vlet();
}

void teken_melding(Doek& d, const Melding& w, double mx, double y) {
	if (w.leeg()) return;
	if (w.knopjes.empty()) {      // een lange zin gaat over twee regels
		const std::vector<std::string> regels = regels_van(w.zin, LETTER, BREEDST);
		double b = 0.0;
		for (const std::string& r : regels) b = std::fmax(b, tekst_breed(r, LETTER));
		const double hoog = HOOG + static_cast<double>(regels.size() - 1) * LETTER * REGEL_HOOG;
		d.vak(mx - b * 0.5 - 18.0, y, b + 36.0, hoog, ACHTER, 14.0);
		for (size_t i = 0; i < regels.size(); i++) d.tekst(mx, y + 10.0 + static_cast<double>(i) * LETTER * REGEL_HOOG, regels[i], WIT, LETTER, 0);
		return;
	}
	double b = -TUSSEN;
	for (const Melding::Knopje& k : w.knopjes) b += TUSSEN + knop_breed(k.knop) + RUIM + tekst_breed(k.wat, LETTER);
	double x = mx - b * 0.5;
	d.vak(x - 10.0, y, b + 28.0, HOOG, ACHTER, 14.0);
	for (const Melding::Knopje& k : w.knopjes) {
		teken_knop(d, k.knop, x, y + (HOOG - TOETS) * 0.5);
		x += knop_breed(k.knop) + RUIM;
		d.tekst(x, y + 10.0, k.wat, WIT, LETTER);
		x += tekst_breed(k.wat, LETTER) + TUSSEN;
	}
}

}  // namespace vletspel
