// Het scherm bij het klussen (scripts/gameplay/klus_hud.gd): een vizier, onderin alle spullen met hun toets, en daarboven wat de plek waar je naar
// kijkt nu nodig heeft, met de stappen en een balk.
#include <cmath>

#include "melding.h"
#include "meterbeeld.h"
#include "pad_namen.h"
#include "toetsen.h"

namespace vletspel {

using namespace kleur;

namespace {
constexpr const char* TOETS[eigen::SPULLEN] = {"1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=", "Bksp"};
constexpr uint32_t TINT[] = {WIT, GEEL, GROEN, BLAUW, 0xFF7319FF};      // KlusStand::Kleur

uint32_t half(uint32_t k, double deel) { return (k & 0xFFFFFF00) | static_cast<uint32_t>(std::lround((k & 255) * deel)); }

void vizier(Doek& d, const KlusStand& s, double x, double y) {
	const uint32_t k = TINT[s.vizier];
	d.vak(x - 3, y - 3, 6, 6, k, 3);
	d.lijn(boog(x, y, 19.0, 0.0, 360.0, 40), half(k, 0.35), 2.0);
	if (s.boog > 0.01) d.lijn(boog(x, y, 19.0, 0.0, 360.0 * std::fmin(1.0, s.boog), 40), k, 4.5);
}

/// De spullen, van links naar rechts zoals de toetsen; geeft de bovenkant terug.
double riem(Doek& d, const KlusStand& s, double breed, double onder) {
	constexpr double TUSSEN = 8.0, HOOG = 74.0;
	const double b = std::fmin(124.0, (breed - 40.0) / int{eigen::SPULLEN} - TUSSEN), x0 = (breed - int{eigen::SPULLEN} * (b + TUSSEN) + TUSSEN) * 0.5, y = onder - HOOG;
	for (int i = 0; i < eigen::SPULLEN; i++) {
		const double x = x0 + i * (b + TUSSEN), zicht = s.heb[i] ? 1.0 : 0.38;
		const eigen::SpulInfo& w = eigen::SPUL[i];
		if (i == s.nu || s.nodig[i]) d.vak(x - 4, y - 4, b + 8, HOOG + 8, half(i == s.nu ? WIT : GEEL, i == s.nu ? 1.0 : zicht), 14);
		d.vak(x, y, b, HOOG, half(DICHT, s.heb[i] ? 1.0 : 0.75), 12);
		const auto acht = [](float c) { return static_cast<uint32_t>(std::lround(c * 255.0f)); };
		d.vak(x + 10, y + 10, b - 20, 12, half(acht(w.r) << 24 | acht(w.g) << 16 | acht(w.b) << 8 | 255, zicht), 5);
		d.tekst(x + b * 0.5, y + 28, std::string(TOETS[i]) + "  " + w.kort, half(WIT, zicht), b < 110.0 ? 17 : 21, 0);
	}
	return y;
}

/// Wat deze plek nodig heeft; geeft de bovenkant terug.
double paneel(Doek& d, const KlusStand& s, double mx, double onder) {
	constexpr double HOOG = 122.0;
	double stappen = 0.0;
	const auto naam = [](const KlusStand::Stap& p) { return (p.staat == KlusStand::GEDAAN ? "✓ " : "") + p.naam; };
	for (const KlusStand::Stap& p : s.stappen) stappen += tekst_breed(naam(p), 22) + 30.0;
	const double b = std::fmax(std::fmax(700.0, tekst_breed(s.titel, 27) + 48.0), stappen + 18.0), x = mx - b * 0.5, y = onder - HOOG;
	d.vak(x, y, b, HOOG, DICHT, 16);
	d.tekst(mx, y + 12, s.titel, WIT, 27, 0);
	d.vak(x + 24, y + 56, b - 48, 14, LEEG, 7);
	const double vol = (b - 48.0) * std::fmax(0.0, std::fmin(1.0, s.balk));
	if (vol > 1.0) d.vak(x + 24, y + 56, std::fmax(vol, 14.0), 14, TINT[s.balk_kleur], 7);
	double px = mx - (stappen - 30.0) * 0.5;
	for (const KlusStand::Stap& p : s.stappen) {
		d.tekst(px, y + 82, naam(p), p.staat == KlusStand::GEDAAN ? GROEN : p.staat == KlusStand::NU ? WIT : half(WIT, 0.45), 22);
		px += tekst_breed(naam(p), 22) + 30.0;
	}
	return y;
}

std::string bediening(bool controller) {
	if (controller) return pad_naam(PAD_RT) + " vasthouden: klussen     " + pad_naam(PAD_RB) + ": pakken     " + pad_naam(PAD_OP) + " " + pad_naam(PAD_NEER) + ": ander gereedschap     " + pad_naam(PAD_Y) + ": vlet omdraaien     " + pad_naam(PAD_B) + ": stoppen";
	return "Linkermuisknop vasthouden: klussen     " + toets_naam(GEBRUIKEN) + ": pakken     Scrollen of cijfers: ander gereedschap     " + toets_naam(BUKKEN) + ": bukken     F: vlet omdraaien     " + toets_naam(IN_UIT) + ": stoppen";
}
}

std::vector<MeterDing> klus_scherm(const KlusStand& s, double breed, bool controller) {
	Doek d;
	const double mx = breed * 0.5;
	if (s.donker > 0.0) d.vak(0, 0, breed, 1080, half(0x000000FF, s.donker), 0);
	if (!s.week.empty()) {      // alleen de week die voorbijgaat
		d.tekst(mx, 490.0, s.week, half(WIT, s.donker), 34, 0);
		d.tekst(mx, 550.0, s.dag, half(GEEL, s.donker), 28, 0);
		return d.uit;
	}
	d.tekst(28.0, 26.0, s.radio, half(WIT, 0.85), 21);
	const std::string knop = controller ? pad_naam(PAD_LINKS) : "M", verder = controller ? pad_naam(PAD_RECHTS) : "N";
	d.tekst(28.0, 54.0, s.radio_aan ? knop + ": uit     " + verder + ": volgend nummer" : knop + ": aan", half(WIT, 0.6), 19);
	vizier(d, s, mx, 540.0);
	if (!s.aanbod.empty()) teken_melding(d, {"", {{controller ? pad_naam(PAD_X) : "L", s.aanbod}}}, mx, 28.0);
	d.tekst(mx, 1046.0, bediening(controller), half(WIT, 0.85), 21, 0);
	if (!s.uitleg.empty()) d.tekst(mx, 1010.0, s.uitleg, WIT, 23, 0);
	double y = riem(d, s, breed, 986.0) - 28.0;
	if (!s.titel.empty()) y = paneel(d, s, mx, y) - 14.0;
	if (!s.tip.empty()) d.pil(mx, y - 60.0, s.tip, GEEL, 30);
	return d.uit;
}

}  // namespace vletspel
