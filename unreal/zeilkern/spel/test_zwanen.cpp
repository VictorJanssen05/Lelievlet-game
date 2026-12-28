// De vogels op het water: ze blijven in open water, gaan voor een boot opzij, bewegen vloeiend en houden hun kop waar hij hoort. De reigers staan stil in ondiep water.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>

#include "lees_los.h"
#include "vlet_spel.h"
#include "zwanen.h"

using namespace vletspel;

namespace {
constexpr double DT = 1.0 / 60.0;

double ver(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.z - b.z); }

/// Waar de punt van zijn snavel is, in de assen van de vogel; de hoogte ook met het voorover hangen erbij.
Punt snavel(const ZwaanBeeld& z) {
	const WaterVogel& s = WaterVogel::van(z.soort);
	const float* b = z.botten + s.gewrichten * 12;
	const double x = s.snavel[0], y = s.snavel[1];
	const double voor = b[0] * x + b[3] * y + b[9], op = b[1] * x + b[4] * y + b[10], opzij = b[2] * x + b[5] * y + b[11];
	return {voor, voor * z.stand.x.y + op * z.stand.y.y + opzij * z.stand.z.y, opzij};
}
}

int test_zwanen(const std::string& spel) {
	int mis = 0;
	const auto meld = [&](bool goed, const char* wat, double a = 0.0, double b = 0.0) {
		if (!goed) mis++;
		std::printf("%s zwanen, %s: %.2f, %.2f\n", goed ? "[GOED]" : "[FOUT]", wat, a, b);
	};
	for (int gebied = 0; gebied < 2; gebied++) {
		VletSpel s;
		if (!s.laad([&](const char* n) { return lees_los(spel, n); }, gebied).empty()) return 1;
		s.zet_windkracht(3.0);
		s.verder(DT, {});
		s.effecten(s.boot().plek);
		meld(s.zwanen().empty(), "de tests varen zonder");
		s.laat_rondvaren(true);
		s.verder(DT, {});
		s.effecten(s.boot().plek);
		const size_t n = s.zwanen().size();
		std::vector<Punt> begin(n), was(n), neus(n);
		std::vector<double> weg(n, 0.0);
		std::array<int, WaterVogel::SOORTEN> aantal{};
		std::array<double, WaterVogel::SOORTEN> laag{}, hoog{}, onder{}, dichtst{};
		laag.fill(1e9), hoog.fill(-1e9), dichtst.fill(1e9);
		for (size_t i = 0; i < n; i++) {
			const int soort = s.zwanen()[i].soort;
			begin[i] = s.zwanen()[i].stand.plek;
			aantal[soort]++;
			dichtst[soort] = std::min(dichtst[soort], ver(begin[i], s.boot().plek));
		}
		int route = 0, sluis = 0;      // op de vaarroute, en daarvan binnen 150 m van een deur
		const double deuren[4][2] = {{-838.4, 122.3}, {-813.7, 133.5}, {-3494.0, -370.1}, {-3571.0, -325.0}};
		for (const Punt& p : begin) if (!gebied && p.x < -850.0) {
			route++;
			for (const auto& d : deuren) if (std::hypot(p.x - d[0], p.z - d[1]) < 150.0) { sluis++; break; }
		}
		if (!gebied) meld(route >= 25 && sluis >= 3, "ook op de vaarroute en bij de sluizen zijn vogels", route, sluis);
		std::printf("-- %s\n", gebied ? "Harderhaven" : "de plas");
		double sprong = 0.0, zwiep = 0.0, land = 1e9, elkaar = 1e9, uit_huis = 0.0, reiger = 0.0, diep = 0.0;
		for (int k = 0; k < 60 * 900; k++) {
			s.verder(DT, {});
			for (size_t i = 0; i < n; i++) was[i] = s.zwanen()[i].stand.plek;
			s.effecten(begin[(k / 1200) % n]);      // de camera steeds bij een ander, want ver weg staan ze stil in beeld
			for (size_t i = 0; i < n; i++) {
				const ZwaanBeeld& z = s.zwanen()[i];
				const Punt p = z.stand.plek, q = snavel(z);
				const size_t soort = static_cast<size_t>(z.soort);
				if (!z.stand.zichtbaar) { neus[i].x = 0.0; continue; }
				if (neus[i].x != 0.0) {
					sprong = std::max(sprong, ver(p, was[i]));
					weg[i] += ver(p, was[i]);
					zwiep = std::max(zwiep, std::sqrt((q.x - neus[i].x) * (q.x - neus[i].x) + (q.y - neus[i].y) * (q.y - neus[i].y) + (q.z - neus[i].z) * (q.z - neus[i].z)) / DT);
				}
				neus[i] = q;
				laag[soort] = std::min(laag[soort], q.y), hoog[soort] = std::max(hoog[soort], q.y);
				onder[soort] += q.y < -0.02 ? 1.0 : 0.0;
				if (z.soort == WaterVogel::REIGER) {
					reiger = std::max(reiger, ver(p, begin[i])), diep = std::max(diep, -s.grondhoogte(p.x, p.z));
					continue;
				}
				land = std::min(land, -s.grondhoogte(p.x, p.z));
				uit_huis = std::max(uit_huis, ver(p, begin[i]));
				for (size_t j = 0; j < i; j++) if (s.zwanen()[j].stand.zichtbaar) elkaar = std::min(elkaar, ver(p, s.zwanen()[j].stand.plek));
			}
		}
		meld(sprong < 0.05 && zwiep < 3.0, "ze bewegen vloeiend (m per beeld, m/s van de snavel, met de golven erbij)", sprong, zwiep);
		meld(*std::max_element(weg.begin(), weg.end()) > 40.0 && uit_huis < 75.0, "ze zwemmen rond en blijven in de buurt (m)", *std::max_element(weg.begin(), weg.end()), uit_huis);
		meld(land > 0.2, "ze blijven van de kant (m water)", land);
		meld(elkaar > 0.35, "ze zwemmen niet door elkaar (m)", elkaar);
		meld(reiger < 1e-6 && diep < 1.6, "de reigers staan stil aan de kant (m)", reiger, diep);
		for (size_t i = 0; i < WaterVogel::SOORTEN; i++) {
			const WaterVogel& v = WaterVogel::van(static_cast<int>(i));
			const double top = v.snavel[1];
			std::printf("-- %s\n", v.model);
			meld(aantal[i] >= 3 && dichtst[i] > 15.0 && dichtst[i] < 400.0, "ze zijn er (hoeveel, m tot de dichtstbijzijnde)", aantal[i], dichtst[i]);
			if (i != WaterVogel::REIGER) meld(laag[i] < -0.03 && laag[i] > -0.6 && onder[i] > 600.0, "ze eten onder water (m, beelden)", laag[i], onder[i]);
			meld(hoog[i] > top * 0.8 && hoog[i] < top + 0.5, "ze kijken op (m)", hoog[i], top);
		}

		// met de RIB recht op ze af
		int rib = -1;
		for (size_t i = 0; i < s.motorboten().size(); i++) if (s.motorboten()[i].sleutel == "rib") { rib = static_cast<int>(i); break; }
		double boord = 1e9;
		int keer = 0;
		for (size_t i = 0; i < n && rib >= 0; i++) {
			if (s.zwanen()[i].soort == WaterVogel::REIGER || i % 3 != 0) continue;
			s.effecten(s.zwanen()[i].stand.plek);
			const Punt doel = s.zwanen()[i].stand.plek;
			const double hoek = std::atan2(doel.z - s.boot().plek.z, doel.x - s.boot().plek.x);
			for (int r = 0; r < 8; r++) {      // van een kant waar het water vrij is
				const double h = hoek + r * 0.785;
				bool vrij = true;
				for (double a = -15.0; a < 75.0; a += 3.0) vrij = vrij && s.grondhoogte(doel.x - std::cos(h) * a, doel.z - std::sin(h) * a) < -0.4;
				if (!vrij) continue;
				s.neem_motorboot(rib);
				s.leg_motorboot(rib, doel.x - std::cos(h) * 70.0, doel.z - std::sin(h) * 70.0, h * 57.29578 + 90.0);
				keer++;
				bool geduwd = false;      // hij stond in een woonboot: die drukt hem eruit, neem een andere kant
				Punt hier = s.vaartuig().plek;
				for (int k = 0; k < 60 * 12 && !geduwd; k++) {
					Invoer in;
					in.gas = 0.7;
					s.verder(DT, in);
					const Houding b = s.vaartuig();
					s.effecten(b.plek);
					geduwd = k > 2 && ver(b.plek, hier) > 25.0 * DT;
					hier = b.plek;
					if (geduwd || k < 30 || std::hypot(b.x.x, b.x.z) < 0.5) continue;      // tegen de wal steil omhoog: dan wijst zijn boeg nergens heen
					for (const ZwaanBeeld& z : s.zwanen()) {
						const double dx = z.stand.plek.x - b.plek.x, dz = z.stand.plek.z - b.plek.z;
						const double langs = std::fabs(dx * b.x.x + dz * b.x.z), naast = std::fabs(-dx * b.x.z + dz * b.x.x);
						if (z.stand.zichtbaar && z.soort != WaterVogel::REIGER && langs < 2.5) boord = std::min(boord, naast);
					}
				}
				if (geduwd) { keer--; continue; }
				break;
			}
		}
		meld(keer > 0 && boord > 1.1, "ze gaan opzij voor de RIB (keer, m van het midden van de boot)", keer, boord);
	}
	return mis;
}
