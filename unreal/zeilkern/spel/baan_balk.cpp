// Wat je tijdens een parkoers in beeld ziet: waar je heen moet, de klok, wat er net gebeurde, en het kaartje.
#include <cmath>

#include "baan_scherm.h"
#include "hud_maat.h"
#include "scherm_delen.h"
#include "toetsen.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;
using namespace wedstrijd;

constexpr uint32_t WATER = 0x1E5570FF, ORANJE = 0xF08A2CFF;

/// Wat je bij dit punt moet doen, in een paar woorden.
static std::string wat_nu(const Poort& p) {
	switch (p.soort) {
		case Poort::START: return "Vaar tussen de oranje boeien door";
		case Poort::POORT: return "Rood links van je, groen rechts";
		case Poort::BOEI: return std::string("Houd de boei ") + (p.bakboord ? "links" : "rechts") + " van je";
		case Poort::AANLEG: return std::string("Leg stil, met de steiger ") + (p.aan_bakboord ? "links" : "rechts") + " van je";
		case Poort::DRENKELING: return "Lig stil met hem aan loef, vlak achter de stag";
		default: return "Vaar tussen de witte boeien door";
	}
}

/// Ligt het doel zo ver tegen de wind in dat je er niet recht heen kunt?
static bool in_de_wind(const Vector2& d, double wind_van) {
	return d.length() > 20.0 && absf(wrapf(std::atan2(getal(d.x), -getal(d.y)) - wind_van, -GD_PI, GD_PI)) < deg_to_rad(44.0);
}

void BaanScherm::balk(double breed, double kijk_x, double kijk_z) {
	if (!spel.bezig()) return;
	const BaanLoop& loop = spel.verloop();
	const double b = 860.0, x = midden - b * 0.5;
	size_t van = doek.uit.size();
	doek.vak(x, 18, b, 128, 0x0C1C29E6, 20.0);
	Vector2 waar;
	if (const Poort* p = loop.doel(); p && spel.doel(waar)) {
		const Vector2 d = waar - spel.plek(), heen = Stuurautomaat::wijs(*p, spel.plek());
		doel_pijl(doek, x + 64.0, 68.0, rad_to_deg(std::atan2(getal(heen.x), -getal(heen.y)) - std::atan2(kijk_x, -kijk_z)), d.length());
		doek.tekst(x + 124, 32, p->naam + (p->naam.empty() ? "" : "   ") + std::to_string(loop.volgende + 1) + " van " + std::to_string(loop.baan.poorten.size()) + (in_de_wind(d, loop.baan.wind_van) ? "   In de wind: vaar zigzag" : ""), GEEL, 24);
		const std::string raad = spel.voordoen ? "" : spel.aanwijzing();
		doek.blok(x + 124, 66, b - 360.0, raad.empty() ? wat_nu(*p) : met_toetsen(raad, pad), raad.empty() ? WIT : GEEL, 30);
	} else {
		doek.tekst(x + 40, 56, "Klaar!", WIT, 40);
	}
	doek.tekst(x + b - 30, 30, tijd_tekst(spel.toon_klok()), WIT, 46, 1);
	if (loop.straf > 0.0) doek.tekst(x + b - 30, 92, "+" + std::to_string(static_cast<int>(loop.straf)) + " s straf", ROOD, 24, 1);
	double y = 158.0;
	if (const AanlegKeuring* k = loop.keuring(); k && k->binnen) {      // aanleggen: hoe hard ga je nog
		const uint32_t kl = k->vaart < AanlegKeuring::GROEN ? GROEN : k->vaart < AanlegKeuring::GEEL ? GEEL : ROOD;
		doek.vak(x, y, b, 54, 0x0C1C29E6, 16.0);
		doek.vak(x + 200, y + 18, b - 230, 18, LEEG, 9.0);
		const double vol = clampf(k->vaart / 1.6, 0.0, 1.0) * (b - 230);
		if (vol > 18.0) doek.vak(x + 200, y + 18, vol, 18, kl, 9.0);
		doek.tekst(x + 30, y + 10, k->vaart < AanlegKeuring::GROEN ? "Rustig" : "Te hard", kl, 28);
		y += 66.0;
	}
	if (spel.tegen()) race_balk(x, y, b);
	if (spel.zin_t > 0.0) {
		const uint32_t k = spel.soort == "hard" ? 0xA83227F0 : spel.soort == "let_op" ? 0x8A5A12F0 : 0x2C7D43F0;
		const auto z = regels_van(spel.zin, 32, b - 60.0);
		doek.vak(x, y, b, 24.0 + static_cast<double>(z.size()) * 32.0 * REGEL_HOOG, k, 18.0);
		double zy = y + 12.0;
		for (const auto& r : z) {
			doek.tekst(midden, zy, r, WIT, 32, 0);
			zy += 32.0 * REGEL_HOOG;
		}
	}
	hud_groot(doek.uit, van, MIDDENBOVEN, breed);
	van = doek.uit.size();
	kaartje(28, 732, 320, 320, true);
	if (spel.tegen()) race_stand();
	hud_groot(doek.uit, van, LINKSONDER, breed);
	race_aftellen();
	if (spel.tegen()) race_tussen();
	if (spel.voordoen) knoppen.knop(doek, VAREN, midden - 180, 820, 360, 92, "Nu zelf varen", "zeilboot", Knoppen::HOOFD, 34);
}

void BaanScherm::kaartje(double x, double y, double b, double h, bool boot) {
	const Baan& ba = baan();
	Vector2 laag = ba.start, hoog = ba.start;
	const auto mee = [&](const Vector2& p) {
		laag = Vector2(minf(laag.x, p.x), minf(laag.y, p.y));
		hoog = Vector2(maxf(hoog.x, p.x), maxf(hoog.y, p.y));
	};
	for (const Poort& p : ba.poorten) {
		mee(p.midden);
		if (!p.is_lijn()) continue;
		mee(p.links);
		mee(p.rechts);
	}
	const Vector2 m = (laag + hoog) * 0.5;
	const double ruim = maxf(maxf((hoog.x - laag.x) / (b - 90.0), (hoog.y - laag.y) / (h - 90.0)), 0.12);      // m per punt
	const auto px = [&](const Vector2& p) { return x + b * 0.5 + (p.x - m.x) / ruim; };
	const auto py = [&](const Vector2& p) { return y + h * 0.5 + (p.y - m.y) / ruim; };
	const auto lijn = [&](const Vector2& p, const Vector2& q, uint32_t k, double dik) {
		doek.lijn({static_cast<float>(px(p)), static_cast<float>(py(p)), static_cast<float>(px(q)), static_cast<float>(py(q))}, k, dik);
	};
	const auto stip = [&](const Vector2& p, uint32_t k, double r) { doek.vlak(boog(px(p), py(p), r, 0.0, 360.0, 16), k); };
	doek.vak(x, y, b, h, boot ? (WATER & 0xFFFFFF00u) | 0xD8u : WATER, 20.0);
	Vector2 van = ba.start;
	for (size_t i = 0; i < ba.poorten.size(); i++) {
		lijn(van, ba.poorten[i].midden, 0xFFFFFF55, 3.0);
		van = ba.poorten[i].midden;
	}
	for (const Steiger& s : ba.steigers) lijn(s.a, s.b, 0xC79A62FF, 9.0);
	const size_t nu = boot ? spel.verloop().volgende : ba.poorten.size();
	for (size_t i = 0; i < ba.poorten.size(); i++) {
		const Poort& p = ba.poorten[i];
		if (i == nu) stip(p.midden, 0xFFC24D66, 20.0);
		if (p.is_lijn()) {
			if (boot && !spel.lijn_zichtbaar(i)) continue;
			const bool start = p.soort == Poort::START, finish = p.soort == Poort::FINISH;
			lijn(p.links, p.rechts, start ? ORANJE : finish ? WIT : 0xFFFFFF88, 3.0);
			stip(p.links, start ? ORANJE : finish ? WIT : ROOD, 6.0);
			stip(p.rechts, start ? ORANJE : finish ? WIT : GROEN, 6.0);
		} else {
			stip(p.midden, p.soort == Poort::DRENKELING ? ORANJE : GEEL, 8.0);
		}
	}
	if (boot) {
		for (const BaanSpel::Stip& s : spel.stippen()) {
			stip(s.plek, WIT, 9.0);
			stip(s.plek, s.kleur, 7.0);
		}
	}
	const bool vaart = boot && spel.bezig();
	const Vector2 plek = vaart ? spel.plek() : ba.start;
	const double koers = rad_to_deg(vaart ? spel.koers() : ba.koers);
	std::vector<float> p;
	for (const auto& [hk, r] : {std::pair{0.0, 15.0}, {145.0, 12.0}, {215.0, 12.0}}) rond(p, px(plek), py(plek), r, koers + hk);
	doek.vlak(p, 0xFFFFFFFF);
	// de wind: een pijl die met de wind mee wijst
	const double wx = x + b - 44.0, wy = y + 44.0, naar_ = rad_to_deg(ba.wind_van) + 180.0;
	std::vector<float> w;
	for (const auto& [hk, r] : {std::pair{0.0, 28.0}, {140.0, 24.0}, {180.0, 6.0}, {220.0, 24.0}}) rond(w, wx, wy, r, naar_ + hk);
	doek.vlak(w, BLAUW);
	doek.tekst(wx, wy + 28, "wind", WIT, 20, 0);
}

}  // namespace vletspel
