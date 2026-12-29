// Hulp bij het vullen van de tekenlijst: vakken, teksten en regels afbreken.
#include "tekenlijst.h"

#include <cmath>

#include "letterbreedte.h"

namespace vletspel {

void Doek::lijn(std::vector<float> p, uint32_t k, double dik) { uit.push_back({MeterDing::LIJN, k, std::move(p), static_cast<float>(dik), -1, {}}); }
void Doek::vlak(std::vector<float> p, uint32_t k) { uit.push_back({MeterDing::VLAK, k, std::move(p), 0.0f, -1, {}}); }
void Doek::strook(std::vector<float> p, uint32_t k) { uit.push_back({MeterDing::STROOK, k, std::move(p), 0.0f, -1, {}}); }

void Doek::vak(double x, double y, double b, double h, uint32_t k, double hoek) {
	uit.push_back({MeterDing::VAK, k, {static_cast<float>(x), static_cast<float>(y), static_cast<float>(b), static_cast<float>(h)}, static_cast<float>(hoek), -1, {}});
}

void Doek::tekst(double x, double y, const std::string& t, uint32_t k, double maat, int kant) {
	uit.push_back({MeterDing::TEKST, k, {static_cast<float>(x), static_cast<float>(y)}, static_cast<float>(maat), kant, t});
}

void Doek::plaatje(double x, double y, double maat, const std::string& naam) {
	uit.push_back({MeterDing::PLAATJE, 0xFFFFFFFF, {static_cast<float>(x), static_cast<float>(y), static_cast<float>(maat), static_cast<float>(maat)}, 0.0f, -1, naam});
}

void Doek::pil(double x, double y, const std::string& t, uint32_t k, double maat) {
	const double b = tekst_breed(t, maat) + maat * 1.6;
	vak(x - b * 0.5, y, b, maat * 1.9, kleur::ACHTER, maat * 0.95);
	tekst(x, y + maat * 0.33, t, k, maat, 0);
}

double Doek::blok(double x, double y, double breed, const std::string& t, uint32_t k, double maat, int kant) {
	const double begin = y;
	for (const auto& r : regels_van(t, maat, breed)) {
		if (!r.empty()) tekst(x, y, r, k, maat, kant);
		y += maat * REGEL_HOOG;
	}
	return y - begin;
}

double tekst_breed(const std::string& t, double maat) {
	if (meet_tekst) if (const double gemeten = meet_tekst(t, maat); gemeten >= 0.0) return gemeten;
	double som = 0.0;
	for (size_t i = 0; i < t.size(); i++) {
		unsigned c = static_cast<unsigned char>(t[i]);
		if (c >= 0xC0 && c < 0xE0 && i + 1 < t.size()) c = ((c & 31u) << 6) | (static_cast<unsigned char>(t[++i]) & 63u);
		else if (c >= 0xE0 && i + 2 < t.size()) { i += 2; c = 0; }
		som += c >= 32 && c < 256 && LETTER_BREED[c - 32] > 0 ? LETTER_BREED[c - 32] : 600;
	}
	return som * maat / 1000.0;
}

std::vector<std::string> regels_van(const std::string& t, double maat, double breed) {
	std::vector<std::string> uit;
	std::string regel, woord;
	const auto woord_erbij = [&] {
		if (woord.empty()) return;
		const std::string samen = regel.empty() ? woord : regel + " " + woord;
		if (!regel.empty() && tekst_breed(samen, maat) > breed) {
			uit.push_back(regel);
			regel = woord;
		} else {
			regel = samen;
		}
		woord.clear();
	};
	for (const char c : t) {
		if (c != ' ' && c != '\n') {
			woord += c;
			continue;
		}
		woord_erbij();
		if (c == '\n') {
			uit.push_back(regel);
			regel.clear();
		}
	}
	woord_erbij();
	uit.push_back(regel);
	return uit;
}

void rond(std::vector<float>& p, double mx, double my, double r, double graden) {
	const double h = graden * 3.14159265358979323846 / 180.0;
	p.push_back(static_cast<float>(mx + r * std::sin(h)));
	p.push_back(static_cast<float>(my - r * std::cos(h)));
}

std::vector<float> boog(double mx, double my, double r, double van, double tot, int stukken) {
	std::vector<float> p;
	for (int i = 0; i <= stukken; i++) rond(p, mx, my, r, van + (tot - van) * i / stukken);
	return p;
}

}  // namespace vletspel
