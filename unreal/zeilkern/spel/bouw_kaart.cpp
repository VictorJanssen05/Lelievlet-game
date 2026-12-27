// De kaart van de plas bij het maken van een parkoers: schuiven, zoomen en tekenen, met het noorden boven (scripts/ui/course_editor_map.gd).
// De ondergrond is Bron/menu/plaskaart.png, gemaakt met gereedschap/plaskaart.py.
#include <cmath>
#include <tuple>

#include "bouw_scherm.h"

namespace vletspel {

using namespace zeil;
using namespace kleur;
using namespace wedstrijd;

static constexpr uint32_t WATER = 0x1E5570FF, ORANJE = 0xF08A2CFF, HOUT = 0xC79A62FF, LICHT = 0x73F2FFFF;
static constexpr double DICHTSTE = 8.0, VERSTE = 0.4;      // punten per meter

void BouwScherm::begrens() {
	const double half = Plas::MAAT * 0.5;
	midden = Vector2(clampf(midden.x, -half, half), clampf(midden.y, -half, half));
}

/// Wat onder x, y ligt blijft daar.
void BouwScherm::zoom(double stappen, double x, double y) {
	const Vector2 was = plek_van(x, y);
	schaal = clampf(schaal * std::pow(1.15, stappen), VERSTE, DICHTSTE);
	midden += was - plek_van(x, y);
	begrens();
}

/// Het hele parkoers in beeld; bij een nieuw parkoers het open water voor de steiger.
void BouwScherm::alles_in_beeld() {
	Vector2 laag = ontwerp.start, hoog = ontwerp.start;
	for (const Bouwpunt& p : ontwerp.punten) {
		laag = Vector2(minf(laag.x, p.plek.x), minf(laag.y, p.plek.y));
		hoog = Vector2(maxf(hoog.x, p.plek.x), maxf(hoog.y, p.plek.y));
	}
	if (ontwerp.punten.empty()) {
		laag = ontwerp.start + Vector2(-60.0, -220.0);
		hoog = ontwerp.start + Vector2(520.0, 200.0);
	}
	schaal = clampf(minf((breed - KOLOM - 60.0) / (hoog.x - laag.x + 100.0), 940.0 / (hoog.y - laag.y + 100.0)), VERSTE, 4.0);
	midden = (laag + hoog) * 0.5 - Vector2(KOLOM * 0.5 / schaal, 0.0);
	begrens();
}

void BouwScherm::teken_kaart(Doek& doek) {
	doek.vak(0, 0, breed, 1080, WATER, 0.0);
	const double half = Plas::MAAT * 0.5;
	doek.plaatje(px(Vector2(-half, -half)), py(Vector2(-half, -half)), Plas::MAAT * schaal, "plaskaart");
	const auto lijn = [&](const Vector2& p, const Vector2& q, uint32_t k, double dik) {
		doek.lijn({static_cast<float>(px(p)), static_cast<float>(py(p)), static_cast<float>(px(q)), static_cast<float>(py(q))}, k, dik);
	};
	Vector2 van = baan.start;
	for (const Poort& p : baan.poorten) {
		lijn(van, p.midden, 0xFFFFFF77, 3.0);
		van = p.midden;
	}
	for (size_t i = 0; i < baan.poorten.size(); i++) teken_punt(doek, i);
	const double x = px(baan.start), y = py(baan.start);
	std::vector<float> boot;
	for (const auto& [hoek, r] : {std::pair{0.0, 22.0}, {145.0, 17.0}, {215.0, 17.0}}) rond(boot, x, y, r, rad_to_deg(baan.koers) + hoek);
	doek.vlak(boot, WIT);
	doek.pil(x, y + 24.0, "Jouw boot", WIT, 20);
	teken_randen(doek);
}

void BouwScherm::teken_punt(Doek& doek, size_t i) {
	const Poort& p = baan.poorten[i];
	const bool aan = static_cast<int>(i) == gekozen;
	const double x = px(p.midden), y = py(p.midden), r = maxf(8.0, BOEI_STRAAL * 2.0 * schaal);
	const auto stip = [&](double sx, double sy, uint32_t k) {
		doek.vlak(boog(sx, sy, r + (aan ? 6.0 : 2.0), 0.0, 360.0, 20), aan ? LICHT : 0x0C1C29FF);
		doek.vlak(boog(sx, sy, r, 0.0, 360.0, 20), k);
	};
	double onder = y;
	if (p.soort == Poort::BOEI) {
		// een pijl om de boei: links van je houden is linksom
		const double kant = p.bakboord ? -1.0 : 1.0, ring = r + 18.0, eind = 90.0 + 250.0 * kant;
		doek.lijn(boog(x, y, ring, 90.0, eind, 24), GEEL, 4.0);
		std::vector<float> punt;
		rond(punt, x, y, ring, eind + 24.0 * kant);
		rond(punt, x, y, ring - 9.0, eind);
		rond(punt, x, y, ring + 9.0, eind);
		doek.vlak(punt, GEEL);
		stip(x, y, GEEL);
		onder = y + ring;
	} else if (p.soort == Poort::DRENKELING) {
		doek.lijn(boog(x, y, r + 14.0, 0.0, 360.0, 24), aan ? LICHT : 0xFFFFFF99, 3.0);
		stip(x, y, ORANJE);
		onder = y + r + 14.0;
	} else if (p.soort == Poort::AANLEG) {
		// de steiger, en in het water ernaast het vak waar je moet liggen
		std::vector<float> vak;
		for (const Vector2& q : {p.links, p.rechts, p.rechts + p.normaal * p.diepte, p.links + p.normaal * p.diepte}) {
			vak.push_back(static_cast<float>(px(q)));
			vak.push_back(static_cast<float>(py(q)));
			onder = maxf(onder, py(q));
		}
		doek.vlak(vak, aan ? LICHT : 0x9FE8B0CC);
		const Vector2 &a = p.steiger.a, &b = p.steiger.b;
		doek.lijn({static_cast<float>(px(a)), static_cast<float>(py(a)), static_cast<float>(px(b)), static_cast<float>(py(b))}, HOUT, maxf(7.0, p.steiger.r * 2.0 * schaal));
		onder = maxf(onder, maxf(py(a), py(b))) + 8.0;
	} else {
		const bool start = p.soort == Poort::START, finish = p.soort == Poort::FINISH;
		doek.lijn({static_cast<float>(px(p.links)), static_cast<float>(py(p.links)), static_cast<float>(px(p.rechts)), static_cast<float>(py(p.rechts))}, aan ? LICHT : start ? ORANJE : finish ? WIT : 0xFFFFFF99, aan ? 7.0 : 4.0);
		const double kompas = rad_to_deg(kompas_van(p.richting));
		std::vector<float> pijl;
		for (const auto& [hoek, ver] : {std::pair{0.0, 30.0}, {150.0, 14.0}, {180.0, 5.0}, {210.0, 14.0}}) rond(pijl, x, y, ver, kompas + hoek);
		doek.vlak(pijl, WIT);
		stip(px(p.links), py(p.links), start ? ORANJE : finish ? WIT : ROOD);
		stip(px(p.rechts), py(p.rechts), start ? ORANJE : finish ? WIT : GROEN);
		onder = maxf(maxf(py(p.links), py(p.rechts)) + r, y + 30.0);
	}
	doek.pil(x, onder + 8.0, std::to_string(i + 1) + "  " + p.naam, aan ? LICHT : WIT, 20);
}

/// Wind, schaal, zoomknoppen, uitleg en het kruis van de controller.
void BouwScherm::teken_randen(Doek& doek) {
	const double wx = breed - 78.0, wy = 92.0;
	doek.vlak(boog(wx, wy, 52.0, 0.0, 360.0, 32), 0x0C1C29B8);
	std::vector<float> pijl;
	for (const auto& [hoek, r] : {std::pair{0.0, 40.0}, {140.0, 34.0}, {180.0, 10.0}, {220.0, 34.0}}) rond(pijl, wx, wy, r, ontwerp.wind_van + 180.0 + hoek);
	doek.vlak(pijl, BLAUW);
	doek.pil(wx, wy + 58.0, "wind", WIT, 20);
	doek.tekst(wx, 8, "N", WIT, 26, 0);
	double meter = 10.0;
	for (const double m : {20.0, 50.0, 100.0, 200.0, 500.0}) if (m * schaal < 200.0) meter = m;
	const double sx = breed - 40.0, sy = 1040.0;
	doek.lijn({static_cast<float>(sx - meter * schaal), static_cast<float>(sy), static_cast<float>(sx), static_cast<float>(sy)}, WIT, 5.0);
	doek.tekst(sx, sy - 32.0, std::to_string(static_cast<int>(meter)) + " m", WIT, 22, 1);
	for (const auto& [id, naam, y] : {std::tuple{K_IN, "+", 868.0}, {K_UIT, "-", 932.0}}) klein(doek, id, breed - 94.0, y, 58.0, naam);
	const double hx = (KOLOM + breed) * 0.5;
	doek.pil(hx, 1026.0, wijst ? "Linker stick wijst aan, rechter stick schuift de kaart, triggers zoomen" : "Sleep een boei om hem te verplaatsen. Rechtermuisknop schuift de kaart, muiswiel zoomt.", DIM, 20);
	if (!wijst) return;
	const float kx = static_cast<float>(kruis_x), ky = static_cast<float>(kruis_y);
	doek.lijn({kx - 22.0f, ky, kx + 22.0f, ky}, LICHT, 4.0);
	doek.lijn({kx, ky - 22.0f, kx, ky + 22.0f}, LICHT, 4.0);
}

}  // namespace vletspel
