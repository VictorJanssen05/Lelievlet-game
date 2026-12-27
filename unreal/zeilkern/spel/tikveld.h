// Een regel tekst die je op een scherm intypt: letters erbij, letters eraf (vlet_scherm.cpp en zeiler_scherm.cpp).
#pragma once
#include <cmath>
#include <string>
#include <vector>

#include "../net/naam_filter.h"
#include "knoppen.h"

namespace vletspel {

struct Tikveld {
	std::string tekst;
	size_t lang = 24;                      // letters
	bool alleen_cijfers = false;
	bool geweigerd = false;                // er zat net een teken bij dat hier niet mag

	/// Wat er dit beeld getypt is; ja als de tekst anders werd.
	bool typ(const SchermInvoer& in) {
		const std::string was = tekst;
		for (int i = 0; i < in.wis && !tekst.empty(); i++) {
			while (tekst.size() > 1 && (static_cast<unsigned char>(tekst.back()) & 0xC0) == 0x80) tekst.pop_back();      // een letter kan meer bytes zijn
			tekst.pop_back();
		}
		if (!in.getypt.empty()) geweigerd = false;
		for (size_t i = 0; i < in.getypt.size();) {
			size_t n = 1;
			while (i + n < in.getypt.size() && (static_cast<unsigned char>(in.getypt[i + n]) & 0xC0) == 0x80) n++;
			const std::string een = in.getypt.substr(i, n);
			i += n;
			if (alleen_cijfers && (een < "0" || een > "9" || n > 1)) geweigerd = true;
			else if (net::van_utf8(tekst).size() < lang) tekst += een;
		}
		return tekst != was;
	}

	/// Het vak met de tekst erin. hulp: wat er staat als het leeg is.
	void teken(Doek& doek, Knoppen& knoppen, int id, double x, double y, double b, const std::string& hulp, bool typt, double t) const {
		knoppen.vlak(doek, id, x, y, b, HOOG);
		doek.vak(x + 6, y + 6, b - 12, HOOG - 12, 0x0C1C29FF, 11.0);
		const std::string streep = typt && std::fmod(t, 1.0) < 0.6 ? "|" : "";
		const double maat = std::fmin(32.0, 32.0 * (b - 60.0) / std::fmax(1.0, tekst_breed(tekst + "|", 32.0)));
		if (tekst.empty() && !typt) doek.tekst(x + 24, y + HOOG * 0.5 - 28.0 * 0.62, hulp, kleur::DIM, 28);
		else doek.tekst(x + 24, y + HOOG * 0.5 - maat * 0.62, tekst + streep, kleur::WIT, maat);
	}
	static constexpr double HOOG = 72.0;
};

/// Een rij gekleurde vakjes van zes breed; geeft terug hoe hoog het werd. De knoppen heten eerste, eerste + 1, ...
inline double kleurvakken(Doek& doek, Knoppen& knoppen, int eerste, double x, double y, double b, const std::vector<uint32_t>& rgb, int gekozen) {
	constexpr int NAAST = 6;
	constexpr double HOOG = 70.0, TUSSEN = 12.0;
	const double breed = (b - (NAAST - 1) * TUSSEN) / NAAST;
	for (size_t i = 0; i < rgb.size(); i++) {
		const double vx = x + static_cast<double>(i % NAAST) * (breed + TUSSEN), vy = y + static_cast<double>(i / NAAST) * (HOOG + TUSSEN);
		const bool dit = static_cast<int>(i) == gekozen;
		knoppen.vlak(doek, eerste + static_cast<int>(i), vx, vy, breed, HOOG);
		if (dit) doek.vak(vx, vy, breed, HOOG, kleur::WIT, 16.0);
		const double rand = dit ? 7.0 : 2.0;
		doek.vak(vx + rand, vy + rand, breed - 2 * rand, HOOG - 2 * rand, rgb[i] << 8 | 0xFF, 16.0 - rand);
	}
	return static_cast<double>((rgb.size() + NAAST - 1) / NAAST) * (HOOG + TUSSEN);
}

}  // namespace vletspel
