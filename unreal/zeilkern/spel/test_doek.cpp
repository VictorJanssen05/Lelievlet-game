// Het zeildoek in beeld: de randen zitten vast aan gaffel en voorstag, een bakke fok ligt om de mast en niet erdoorheen, en het achterlijk loopt zonder knik langs de zeillatten.
#include <cmath>
#include <cstdio>

#include "../bron/gd.h"
#include "doekrand.h"
#include "lees_los.h"
#include "vlet_spel.h"

using namespace vletspel;

constexpr double MAST_X = 0.895, MAST_DIK = 0.045;      // m, vlet_mast.glb

/// Hoe dicht de fok bij het hart van de mast komt, in m; elke zijde van het net telt, dus ook tussen de punten.
static double tot_de_mast(const Zeil& z, size_t rij) {
	double dichtst = 9.0;
	const auto kijk = [&](const Punt& a, const Punt& b) {
		if (a.y < 0.1 || a.y > 5.3) return;
		const double dx = b.x - a.x, dz = b.z - a.z, l = dx * dx + dz * dz;
		const double t = l > 0.0 ? std::fmax(0.0, std::fmin(1.0, ((MAST_X - a.x) * dx - a.z * dz) / l)) : 0.0;
		dichtst = std::fmin(dichtst, std::hypot(a.x + dx * t - MAST_X, a.z + dz * t));
	};
	for (size_t k = 0; k < z.punten.size(); k++) {
		if ((k + 1) % rij != 0) kijk(z.punten[k], z.punten[k + 1]);
		if (k + rij < z.punten.size()) kijk(z.punten[k], z.punten[k + rij]);
	}
	return dichtst;
}

/// De scherpste hoek in het achterlijk, in graden.
static double knik(const Zeil& z, size_t rij) {
	double ergst = 0.0;
	for (size_t k = 2 * rij - 1; k + rij < z.punten.size(); k += rij) {
		const Punt &a = z.punten[k - rij], &b = z.punten[k], &c = z.punten[k + rij];
		const zeil::Vector3 v(b.x - a.x, b.y - a.y, b.z - a.z), w(c.x - b.x, c.y - b.y, c.z - b.z);
		ergst = std::fmax(ergst, std::acos(std::fmin(1.0, zeil::getal(v.normalized().dot(w.normalized())))) * 57.29578);
	}
	return ergst;
}

/// Hoe ver het voorlijk van de fok van de voorstag zit, haaks gemeten in m, en of elke leuver op de stag zit; en hoe ver het grootzeil onder de gaffel uitkomt.
static void aan_de_randen(VletSpel& s, bool schouw, size_t rij, double& dichtst, double& verst, double& leuver, double& gaffel) {
	const auto van_de_stag = [&](const Punt& p) { return std::hypot((doekrand::op_de_stag(schouw, p.y) - p.x) / std::hypot(1.0, doekrand::STAG[schouw].helling), static_cast<double>(p.z)); };
	const Zeil &fok = s.zeil(1), &groot = s.zeil(0);
	for (size_t k = 0; k < fok.punten.size(); k += rij) {
		dichtst = std::fmin(dichtst, van_de_stag(fok.punten[k]));
		verst = std::fmax(verst, van_de_stag(fok.punten[k]));
	}
	for (const Houding& h : s.leuvers()) leuver = std::fmax(leuver, h.zichtbaar ? van_de_stag(h.plek) : 9.0);
	const Houding g = s.deel(GAFFEL);
	for (size_t k = groot.punten.size() - rij; k < groot.punten.size(); k++) {
		const Punt& p = groot.punten[k];
		const double dx = p.x - g.plek.x, dy = p.y - g.plek.y, dz = p.z - g.plek.z;
		const double op = dx * g.x.x + dy * g.x.y + dz * g.x.z, langs = dx * g.y.x + dy * g.y.y + dz * g.y.z;
		gaffel = std::fmax(gaffel, std::fabs(op - doekrand::onder_gaffel(schouw, langs)));
	}
}

/// Hoe ver de ogen in het voorlijk van het grootzeil hooguit van het bindsel om de mast zitten, in m.
static double aan_de_mast(VletSpel& s, size_t rij) {
	const Houding r = s.deel(RIJGLIJN);
	const std::vector<Punt>& p = s.zeil(0).punten;
	double ergst = 0.0;
	for (size_t k = 0; k < p.size(); k += rij) {      // het oog zit in de tape, vlak achter de rand
		const zeil::Vector3 rand(p[k].x - r.plek.x, 0.0, p[k].z - r.plek.z), ernaast(p[k + 1].x - p[k].x, 0.0, p[k + 1].z - p[k].z);
		const zeil::Vector3 oog = rand + ernaast.normalized() * 0.015;
		ergst = std::fmax(ergst, std::fabs(oog.x * r.z.x + oog.z * r.z.z));
	}
	return ergst;
}

/// Drie slagen rif: de rol ligt dicht om de giek, het zeil erboven houdt zijn ware grootte, en de bindsels zitten bij hun oog.
template <class Kijk>
static void met_een_rif(const std::string& spel, const Kijk& kijk) {
	VletSpel s;
	s.laad([&](const char* n) { return lees_los(spel, n); });
	s.zet_boot(3);
	kijk(!s.rif_rol().er && s.zeil(0).gereefd == 0.0, "zonder rif ligt er niets om de giek, m doek", s.rif_rol().m);
	for (int i = 0; i < 1500; i++) {
		Invoer in;
		in.automaat = true;
		in.koers_doel = 80.0;
		in.rif_stap = i == 5 ? 3 : 0;
		s.verder(1.0 / 60.0, in);
	}
	const RifRol& r = s.rif_rol();
	double dun = 9.0, dik = 0.0, binnen = 0.0;
	for (size_t i = 0; i < r.doek.punten.size(); i++) {
		const Punt &p = r.doek.punten[i], &n = r.doek.normalen[i];
		const double d = std::hypot(static_cast<double>(p.y), static_cast<double>(p.z));
		dik = std::fmax(dik, d);
		if (d > 0.025) dun = std::fmin(dun, d);
		if (d > 0.025 && p.x < -0.2 && p.x > -2.0) binnen = std::fmin(binnen, n.y * p.y + n.z * p.z);
	}
	kijk(r.er && r.m > 0.6 && r.m < 0.8, "drie slagen rif is ongeveer 0,7 m doek", r.m);
	kijk(dun > 0.031 && dik < 0.070 && binnen >= 0.0, "de rol ligt om de giek, dikste punt in m", dik);
	const std::vector<float> uv = rif::uv(s.zeilvorm(0), 0, s.zeil(0).gereefd);
	const std::vector<Punt>& p = s.zeil(0).punten;
	const size_t rij = 19, top = p.size() - rij, onder = 2 * rij;      // de onderste rijen liggen in de rol
	const double maat = 4.58;      // m: zo groot is het plaatje (gereedschap/zeildoek.py)
	const double echt = std::hypot(static_cast<double>(p[top].x - p[onder].x), static_cast<double>(p[top].y - p[onder].y), static_cast<double>(p[top].z - p[onder].z));
	const double op_doek = (uv[onder * 2 + 1] - uv[top * 2 + 1]) * maat;
	kijk(std::fabs(echt / op_doek - 1.0) < 0.02, "het zeil boven de rol is niet uitgerekt of ingedrukt, verhouding", echt / op_doek);
	int over = 0;
	for (const Houding& h : r.bindsels) over += h.zichtbaar;
	kijk(over == 7, "drie bindsels zitten in de rol en zeven erboven", over);
}

int test_doek(const std::string& spel) {
	int mis = 0;
	const auto kijk = [&](bool goed, const char* wat, double w) {
		if (!goed) mis++;
		std::printf("%s zeildoek: %s (%.3f)\n", goed ? "[GOED]" : "[FOUT]", wat, w);
	};
	met_een_rif(spel, kijk);
	for (const int boot : {3, 6}) {      // een vlet en een schouw
		VletSpel s;
		s.laad([&](const char* n) { return lees_los(spel, n); });
		s.zet_boot(boot);
		double dichtst = 9.0, verst = 0.0, leuver = 0.0, gaffel = 0.0, mast = 0.0;
		for (int i = 0; i < 600; i++) {
			Invoer in;
			in.automaat = true;
			in.koers_doel = 80.0;
			in.fok_over = i == 300;
			s.verder(1.0 / 60.0, in);
			if (i > 60) aan_de_randen(s, s.schouw(), 19, dichtst, verst, leuver, gaffel);
			if (i > 60) mast = std::fmax(mast, aan_de_mast(s, 19));
		}
		kijk(s.schouw() == (boot == 6) && dichtst > 0.018 && verst < 0.022, "het voorlijk van de fok zit overal 2 cm achter de voorstag, verste punt in m", verst);
		kijk(leuver < 0.001 && s.leuvers().size() == static_cast<size_t>(doekrand::STAG[boot == 6].leuvers), "elke leuver zit op de voorstag, in m", leuver);
		kijk(mast < 0.025, "het bindsel om de mast komt bij elk oog van het grootzeil uit, verste oog in m", mast);
		kijk(gaffel < 0.002, "het grootzeil sluit over de hele lengte aan op de gaffel, in m", gaffel);
		for (int i = 0; i < 600; i++) {
			Invoer in;
			in.automaat = true;
			in.koers_doel = 80.0;
			in.hijs_groot = in.hijs_fok = i == 0;
			s.verder(1.0 / 60.0, in);
		}
		double opzij = 0.0, hoog = 0.0;
		for (int z = 0; z < 2; z++) {
			for (const Punt& p : s.zeil(z).punten) {
				opzij = std::fmax(opzij, std::fabs(static_cast<double>(p.z)));
				hoog = std::fmax(hoog, std::fabs(static_cast<double>(p.y - s.zeil(z).punten[0].y)));
			}
		}
		const Houding& pak = s.fok_stand();
		const FokPak& vorm = VletSpel::fokpak(boot == 6);
		double buiten = 0.0, klein = 9.0, groot = 0.0;
		for (const Punt& p : s.zeil(1).punten) buiten = std::fmax(buiten, std::hypot(p.x - pak.plek.x, p.y - pak.plek.y));
		for (const Punt& p : vorm.doek.punten) {
			klein = std::fmin(klein, static_cast<double>(p.y));
			groot = std::fmax(groot, std::fabs(static_cast<double>(p.z)));
		}
		kijk(pak.zichtbaar && std::fabs(pak.x.x - 1.0) < 0.02 && std::fabs(static_cast<double>(pak.plek.x) - doekrand::op_de_stag(boot == 6, pak.plek.y)) < 0.12 && buiten < 0.04, "de gestreken fok zit in het pakketje tegen de voorstag, los doek op m van het hart", buiten);
		kijk(klein > -0.22 && groot > 0.30 && groot < 0.42, "het pakketje ligt dwars en is ongeveer 70 cm lang, halve lengte in m", groot);
		kijk(opzij > 0.2 && opzij < 0.6, "gestreken zeilen liggen opgedoekt net naast het midden, zodat wie wrikt vrij staat, verste punt opzij in m", opzij);
		kijk(hoog < 0.30, "en er steekt niets meer omhoog, in m", hoog);
	}
	double hoek[2] = {};
	for (int recht = 0; recht < 2; recht++) {
		double bij = 9.0;
		int bak = 0;
		for (const double koers : {60.0, 80.0, 100.0, 140.0}) {
			VletSpel s(recht == 1);
			s.laad([&](const char* n) { return lees_los(spel, n); });
			const size_t rij = s.zeil(0).punten.size() == 195 ? 15 : 19;
			for (int i = 0; i < 720; i++) {
				Invoer in;
				in.automaat = true;
				in.koers_doel = koers;
				in.fok_over = i == 240;
				s.verder(1.0 / 60.0, in);
				if (i > 120 && i < 240) hoek[recht] = std::fmax(hoek[recht], knik(s.zeil(0), rij));
				if (i <= 240) continue;
				bak += s.meters().fok_bak;
				bij = std::fmin(bij, tot_de_mast(s.zeil(1), rij));
			}
		}
		if (recht) kijk(bij < MAST_DIK, "zonder de nieuwe tekenwijze ging de bakke fok wel door de mast, in m", bij);
		else kijk(bij > MAST_DIK && bak > 600, "een bakke fok blijft buiten de mast, ook bij het overgaan, in m", bij);
	}
	kijk(hoek[0] < 0.45 * hoek[1], "het achterlijk loopt vloeiend, scherpste hoek in graden", hoek[0]);
	kijk(hoek[1] > 1.0, "en dat was eerst hoekig, scherpste hoek in graden", hoek[1]);
	return mis;
}
