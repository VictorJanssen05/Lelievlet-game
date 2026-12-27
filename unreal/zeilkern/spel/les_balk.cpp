// Wat je tijdens een les in beeld ziet: de opdracht met een pijl naar het doel, wat de instructeur zegt, en wie wat doet.
#include "les_balk.h"

#include <cmath>

#include "hud_maat.h"
#include "les_scherm.h"
#include "scherm_delen.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;

/// Wat jij doet en wat de computer doet.
static void wie_doet_wat(const lessen::ZeilHulp& h, std::vector<std::string>& jij, std::vector<std::string>& pc) {
	const bool stuurt = std::isnan(h.stuur_vast);
	(stuurt ? jij : pc).push_back(stuurt ? "sturen: {sturen}" : "sturen");
	if (h.zeilen == "auto") {
		pc.push_back("de zeilen");
	} else if (h.zeilen == "samen") {
		jij.push_back("zeilen aan en los: {schoot_aan} {schoot_los}");
	} else {
		jij.push_back("grootzeil aan en los: {schoot_aan} {schoot_los}");
		if (h.zeilen == "fok") {
			pc.push_back("de fok");
		} else {
			jij.push_back("fok aan en los: {fok_aan} {fok_los}");
			jij.push_back("fok over: {fok_over}");
		}
	}
	if (h.fok_zelf) jij.push_back("fok bak en terug: {fok_over}");
	if (h.wending) pc.push_back("helpen bij de draai");
	if (h.koers && stuurt) pc.push_back("rechtdoor als je loslaat");
}

void les_balk(Doek& doek, double midden, double kijk_x, double kijk_z, bool pad, const LesBalk& wat) {
	const lessen::LesLoop& loop = wat.loop;
	size_t van = doek.uit.size();
	const lessen::LesOpdracht& o = loop.opdracht();
	const double b = 860.0, x = midden - b * 0.5;
	const bool doel = o.heeft_doel() && !loop.af;
	const double tx = x + (doel ? 124.0 : 30.0), tb = b - (doel ? 154.0 : 60.0);
	const auto regels = regels_van(met_toetsen(wat.uitslag.empty() ? tekst(o.d["tekst"]) : wat.uitslag, pad), 32, tb);
	const double hoog = 82.0 + static_cast<double>(regels.size()) * 32.0 * REGEL_HOOG;
	doek.vak(x, 18, b, hoog, 0x0C1C29E6, 20.0);
	doek.tekst(tx, 30, wat.kop, GEEL, 22);
	double y = 58.0;
	for (const auto& r : regels) {
		doek.tekst(tx, y, r, WIT, 32);
		y += 32.0 * REGEL_HOOG;
	}
	doek.vak(tx, y + 8, tb, 16, LEEG, 8.0);
	const double vol = clampf(loop.af ? 1.0 : o.deel, 0.0, 1.0) * tb;
	if (vol > 16.0) doek.vak(tx, y + 8, vol, 16, GROEN, 8.0);
	if (doel) {      // pijl naar het doel, gezien vanaf de camera: omhoog = rechtdoor in beeld
		const Vector2 d = loop.veld.naar_wereld(o.doel()) - loop.veld.naar_wereld(loop.stand.p);
		doel_pijl(doek, x + 64.0, 18.0 + hoog * 0.5 - 14.0, rad_to_deg(std::atan2(getal(d.x), -getal(d.y)) - std::atan2(kijk_x, -kijk_z)), d.length());
	}
	const double onder = 18.0 + hoog + 12.0;
	if (!wat.zin.empty()) {
		const auto z = regels_van(met_toetsen(wat.zin, pad), 30, b - 60.0);
		const double zh = 24.0 + static_cast<double>(z.size()) * 30.0 * REGEL_HOOG;
		doek.vak(x, onder, b, zh, 0x1E6E8CF0, 18.0);
		double zy = onder + 12.0;
		for (const auto& r : z) {
			doek.tekst(midden, zy, r, WIT, 30, 0);
			zy += 30.0 * REGEL_HOOG;
		}
	}

	hud_groot(doek.uit, van, MIDDENBOVEN, midden * 2.0);
	van = doek.uit.size();

	std::vector<std::string> jij, pc;
	wie_doet_wat(loop.hulp, jij, pc);
	if (!wat.ook.empty()) jij.push_back(wat.ook);
	const double regel = 31.0, h = 40.0 + 34.0 + static_cast<double>(jij.size()) * regel + (pc.empty() ? 0.0 : 46.0 + static_cast<double>(pc.size()) * regel);
	double ly = 1052.0 - h;
	doek.vak(28, ly, 480, h, ACHTER);
	ly += 18.0;
	const auto stuk = [&](const char* wie, const std::vector<std::string>& wat_, uint32_t k) {
		doek.tekst(52, ly, wie, k, 27);
		ly += 36.0;
		for (const auto& r : wat_) {
			doek.tekst(72, ly, met_toetsen(r, pad), WIT, 24);
			ly += regel;
		}
		ly += 10.0;
	};
	stuk("Jij", jij, GEEL);
	if (!pc.empty()) stuk("Computer", pc, BLAUW);
	hud_groot(doek.uit, van, LINKSONDER, midden * 2.0);
}

void LesScherm::balk(double breed, double kijk_x, double kijk_z) {
	if (!spel.bezig()) return;
	const auto& loop = spel.verloop();
	const int n = static_cast<int>(loop.opdrachten.size());
	les_balk(doek, midden, kijk_x, kijk_z, pad, {loop, tekst(spel.les()["titel"]) + (n > 1 ? "   " + std::to_string(std::min(loop.nu + 1, n)) + " van " + std::to_string(n) : ""), "", spel.zin, ""});
	if (spel.geroepen_t > 0.0) doek.pil(midden, 250.0, spel.geroepen, GROEN, 46);
	if (spel.voordoen) knoppen.knop(doek, VAREN, midden - 180, 820, 360, 92, "Nu zelf varen", "zeilboot", Knoppen::HOOFD, 34);
	(void)breed;
}

}  // namespace vletspel
