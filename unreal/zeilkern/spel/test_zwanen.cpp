// De zwanen: ze blijven in open water, gaan voor een boot opzij, bewegen vloeiend en houden hun kop waar hij hoort.
#include <algorithm>
#include <cmath>
#include <cstdio>

#include "lees_los.h"
#include "vlet_spel.h"
#include "zwaan_botten.h"

using namespace vletspel;

namespace {
constexpr double DT = 1.0 / 60.0;

double ver(const Punt& a, const Punt& b) { return std::hypot(a.x - b.x, a.z - b.z); }

/// Waar de punt van zijn snavel is, in de assen van de zwaan.
Punt snavel(const ZwaanBeeld& z) {
	const float* b = z.botten + 7 * 12;
	const double x = ZWAAN_SNAVEL[0], y = ZWAAN_SNAVEL[1];
	return {b[0] * x + b[3] * y + b[9], b[1] * x + b[4] * y + b[10], b[2] * x + b[5] * y + b[11]};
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
		double dichtst = 1e9;
		for (size_t i = 0; i < n; i++) begin[i] = s.zwanen()[i].stand.plek, dichtst = std::min(dichtst, ver(begin[i], s.boot().plek));
		meld(n >= 8 && dichtst > 15.0 && dichtst < 200.0, gebied ? "in Harderhaven (hoeveel, m tot de dichtstbijzijnde)" : "op de plas (hoeveel, m tot de dichtstbijzijnde)", static_cast<double>(n), dichtst);
		double sprong = 0.0, zwiep = 0.0, land = 1e9, laag = 1e9, hoog = -1e9, elkaar = 1e9, uit_huis = 0.0, onder = 0.0;
		for (int k = 0; k < 60 * 600; k++) {
			s.verder(DT, {});
			for (size_t i = 0; i < n; i++) was[i] = s.zwanen()[i].stand.plek;
			s.effecten(begin[(k / 3600) % n]);      // de camera steeds bij een ander, want ver weg staan ze stil in beeld
			for (size_t i = 0; i < n; i++) {
				const ZwaanBeeld& z = s.zwanen()[i];
				const Punt p = z.stand.plek, q = snavel(z);
				if (!z.stand.zichtbaar) { neus[i].x = 0.0; continue; }
				if (neus[i].x != 0.0) {
					sprong = std::max(sprong, ver(p, was[i]));
					weg[i] += ver(p, was[i]);
					zwiep = std::max(zwiep, std::sqrt((q.x - neus[i].x) * (q.x - neus[i].x) + (q.y - neus[i].y) * (q.y - neus[i].y) + (q.z - neus[i].z) * (q.z - neus[i].z)) / DT);
				}
				neus[i] = q;
				laag = std::min(laag, q.y), hoog = std::max(hoog, q.y);
				onder += q.y < -0.05 ? 1.0 : 0.0;
				land = std::min(land, -s.grondhoogte(p.x, p.z));
				uit_huis = std::max(uit_huis, ver(p, begin[i]));
				for (size_t j = 0; j < i; j++) if (s.zwanen()[j].stand.zichtbaar) elkaar = std::min(elkaar, ver(p, s.zwanen()[j].stand.plek));
			}
		}
		meld(sprong < 0.05 && zwiep < 2.5, "ze bewegen vloeiend (m per beeld, m/s van de snavel)", sprong, zwiep);
		meld(*std::max_element(weg.begin(), weg.end()) > 40.0 && uit_huis < 75.0, "ze zwemmen rond en blijven in de buurt (m)", *std::max_element(weg.begin(), weg.end()), uit_huis);
		meld(land > 0.2, "ze blijven van de kant (m water)", land);
		meld(elkaar > 0.6, "ze zwemmen niet door elkaar (m)", elkaar);
		meld(laag < -0.1 && laag > -0.6 && hoog > 0.55 && hoog < 0.95 && onder > 600.0, "ze eten onder water en kijken op (m, laagste en hoogste snavel)", laag, hoog);

		// met de RIB recht op ze af
		int rib = -1;
		for (size_t i = 0; i < s.motorboten().size(); i++) if (s.motorboten()[i].sleutel == "rib") { rib = static_cast<int>(i); break; }
		double boord = 1e9;
		int keer = 0;
		for (size_t i = 0; i < n && rib >= 0; i += 2) {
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
				for (int k = 0; k < 60 * 12; k++) {
					Invoer in;
					in.gas = 0.7;
					s.verder(DT, in);
					const Houding b = s.vaartuig();
					s.effecten(b.plek);
					if (k < 30) continue;
					for (const ZwaanBeeld& z : s.zwanen()) {
						const double dx = z.stand.plek.x - b.plek.x, dz = z.stand.plek.z - b.plek.z;
						const double langs = std::fabs(dx * b.x.x + dz * b.x.z), naast = std::fabs(-dx * b.x.z + dz * b.x.x);
						if (z.stand.zichtbaar && langs < 2.5) boord = std::min(boord, naast);
					}
				}
				break;
			}
		}
		meld(keer > 0 && boord > 1.1, "ze gaan opzij voor de RIB (keer, m van het midden van de boot)", keer, boord);
	}
	return mis;
}
