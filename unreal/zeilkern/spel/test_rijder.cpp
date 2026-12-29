// Aan het stuur van elke motorboot: het stuur gaat van de ene kant naar de andere en de hendel heen en weer. Zijn handen blijven eraan, en niets schokt.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstdio>
#include <fstream>
#include <map>
#include <sstream>

#include "bemanning.h"
#include "riemen.h"
#include "test_rijder.h"
#include "zitjes.h"

namespace vletspel {

namespace {
struct Deel { Vector3 plek, as; double maal = 0.0; bool er = false; };
Vector3 drie(const Variant& v) { return Vector3(getal(v[0]), getal(v[1]), getal(v[2])); }
Stand3 los(const Vector3& p) { return {Basis(), p}; }
Stand3 omgekeerd(const Stand3& s) { return {s.basis.transposed(), s.basis.transposed() * (s.plek * -1.0)}; }
std::string lees(const std::string& pad) {
	std::ifstream f(pad, std::ios::binary);
	std::ostringstream t;
	t << f.rdbuf();
	return t.str();
}
}

ProefVaart proefvaart(const Variant& boot, double t, double hoogste) {
	std::map<std::string, Deel> delen;
	for (const Variant& d : boot["delen"]) {
		Deel q{drie(d["plek"]), Vector3(0.0, 1.0, 0.0), 0.0, true};
		for (const Variant& r : d["draai"]) if (const std::string wat = r["wat"].tekst(); wat == "roer" || wat == "hendel") q.as = drie(r["as"]), q.maal = getal(r["maal"]);
		delen[d["deel"].tekst()] = q;
	}
	ProefVaart uit;
	const bool wiel = delen["wiel"].er;
	const Deel &s = delen[wiel ? "wiel" : delen["motor"].er ? "motor" : "roer"], &h = delen[delen["hendel"].er ? "hendel" : "handel"];
	const double x = std::fmod(t, 24.0);      // recht, naar stuurboord, naar bakboord, recht
	uit.roer = hoogste * (x < 4.0 ? 0.0 : x < 8.0 ? (x - 4.0) / 4.0 : x < 16.0 ? 1.0 - (x - 8.0) / 4.0 : x < 20.0 ? -1.0 + (x - 16.0) / 4.0 : 0.0);
	uit.gas = clampf(std::sin(t * 0.4) * 3.0, -1.0, 1.0);
	const Vector3 man = delen["man"].plek;
	uit.man = man;
	uit.sta = los(man);
	for (const Variant& d : boot["delen"]) if (d["deel"].tekst() == "man") {
		for (const Variant& r : d["draai"]) if (r["wat"].tekst() == "roer") uit.sta.basis = Basis(drie(r["as"]), getal(r["maal"]) * uit.roer);
		if (d.has("schuif")) for (const Variant& r : d["schuif"]) uit.sta.plek += drie(r["langs"]) * (r["wat"].tekst() == "roer" ? uit.roer : uit.roer * uit.roer);
	}
	uit.stuur = {Basis(s.as.normalized(), s.maal * uit.roer), s.plek};
	uit.w.soort = wiel ? Stuurwerk::WIEL : Stuurwerk::STOK;
	uit.w.rust = los(s.plek - man);
	uit.w.nu = wiel ? uit.w.rust : omgekeerd(uit.sta) * uit.stuur;
	uit.w.as = s.as;
	uit.w.hoek = s.maal * uit.roer;
	uit.w.gas = uit.gas;
	uit.w.hoog = 0.12 * std::sin(t * 2.2);
	uit.w.helling = 0.10 * std::sin(t * 0.9);
	if (const Hendel* q = hendel_van(boot["sleutel"].tekst()); q && h.er) {
		uit.w.hendel = true;
		uit.w.hendel_vast = q->vast;
		uit.w.opzij = q->opzij;
		uit.w.draai = q->draai;
		uit.hendel = {Basis(h.as.normalized(), h.maal * uit.gas), h.plek};
		uit.w.knop = uit.hendel * q->knop - man;
	}
	return uit;
}

int toets_rijder(const std::string& bron) {
	int fouten = 0;
	AanBoord houding;
	Lijf mal;
	if (!houding.lees(lees(bron + "/aan_boord.json"), lees(bron + "/aan_boord.bin")).empty() || !mal.lees(lees(bron + "/te_voet.json"), lees(bron + "/te_voet.bin")).empty()) return 1;
	mal.lees_gebaren(lees(bron + "/gebaren.json"), lees(bron + "/gebaren.bin"));
	zet_jeugd_houding(houding, mal);
	std::vector<Variant> boten;
	for (const char* waar : {"/motorboot_beeld.json", "/harderhaven/motorboot_beeld.json"}) {
		const Variant beeld = Variant::lees_json(lees(bron + waar));
		for (const Variant& b : beeld["boten"]) if (std::none_of(boten.begin(), boten.end(), [&](const Variant& q) { return q["sleutel"].tekst() == b["sleutel"].tekst(); })) boten.push_back(b);
	}
	const auto kijk = [&](bool goed, const std::string& wat, double a, double b) {
		if (!goed) fouten++;
		std::printf("%s aan het stuur, %s (%.3f, %.3f)\n", goed ? "[GOED]" : "[FOUT]", wat.c_str(), a, b);
	};
	houding.motor["aphrodite"] = aan_helmstok(mal, houding.motor["thor"]);
	constexpr double DT = 1.0 / 60.0;
	for (const Variant& boot : boten) {
		const std::string naam = boot["sleutel"].tekst();
		const auto basis = houding.motor.find(naam);
		if (basis == houding.motor.end()) continue;
		const bool stok = naam == "rib" || naam == "whaly" || naam == "animal" || naam == "jeugd" || naam == "aphrodite";
		Bemanning m;
		double schok = 0.0, ernaast = 0.0, geen = 0.0, voet = 0.0, zij = 0.0, veer[2] = {9.0, -9.0}, gegrepen = 0.0, laag = 9.0, spagaat = 0.0, erin = -9.0;
		std::vector<float> was;
		std::array<double, 3> enkel{};
		Vector3 rust;
		for (int i = 0; i < 48 * 60; i++) {
			const ProefVaart p = proefvaart(boot, i * DT, stok ? 0.6 : 1.0);
			Gevoel g{p.w.helling, 0.0, 0.0};
			m.stuur_motor(DT, basis->second, mal, g, 5, p.w);
			const std::vector<float>&punten = m.wie[0].lijf->punten(), &s = m.wie[0].lijf->stand_nu();
			if (!was.empty()) for (size_t k = 0; k < punten.size(); k++) schok = std::fmax(schok, std::fabs(punten[k] - was[k]));
			was = punten;
			const auto e = mal.enkel_in(s, 0);
			if (i == 0) enkel = e;
			voet = std::fmax(voet, std::hypot(e[0] - enkel[0], e[1] - enkel[1], e[2] - enkel[2]));
			const double hoog = mal.heup_in(s)[1];
			const auto e2 = mal.enkel_in(s, 1);
			spagaat = std::fmax(spagaat, std::hypot(e2[0] - e[0], e2[2] - e[2]));
			laag = std::fmin(laag, mal.hoofd_in(s)[1]);
			for (const auto& [bot, x, y] : {std::array<double, 3>{7, -0.1, 1.0}, {7, 0.1, 1.0}, {8, 0.0, 1.2}, {8, -0.12, 1.25}, {8, 0.12, 1.25}}) {      // zijn buik en borst, op 12 cm voor zijn ruggengraat
				const float* q = &s[static_cast<size_t>(bot) * 12];
				const Vector3 daar = Vector3(q[0] * x + q[3] * y + q[6] * 0.12 + q[9], q[1] * x + q[4] * y + q[7] * 0.12 + q[10], q[2] * x + q[5] * y + q[8] * 0.12 + q[11]) + p.man - p.stuur.plek;
				if (!stok && std::hypot(daar.y, daar.z) < 0.36) erin = std::fmax(erin, daar.x);
			}
			veer[0] = std::fmin(veer[0], hoog);
			veer[1] = std::fmax(veer[1], hoog);
			// elke hand die vast is zit op het wiel (even ver van de as) of op dezelfde plek van de helmstok
			int vast = 0;
			for (int k = stok ? 1 : 0; k < 2; k++) {
				const auto q = mal.palm_in(s, k);
				const Vector3 daar = p.sta * Vector3(q[0], q[1], q[2]), op = p.stuur.basis.transposed() * (daar - p.stuur.plek);
				const auto r0 = mal.palm_in(basis->second, k);
				const Vector3 eerst = Vector3(r0[0], r0[1], r0[2]) + p.man - p.stuur.plek, as = p.w.as.normalized();
				const auto straal = [&](const Vector3& v) { return (v - as * v.dot(as)).length(); };
				const double los = m.aan_motor().los(k), mis = stok ? op.distance_to(eerst) : std::hypot(straal(op) - straal(eerst), (op - eerst).dot(as));
				if (los <= 0.0) ernaast = std::fmax(ernaast, mis);
				const bool gas = k == 1 && p.w.hendel && los >= 1.0 && daar.distance_to(p.w.knop + p.man) < 0.03;
				if (gas) gegrepen += DT;
				if (los <= 0.0 || gas) vast++;
				zij = std::fmax(zij, k == 0 ? q[2] : -q[2]);
			}
			geen += vast == 0 ? DT : 0.0;
		}
		kijk(schok < 0.12, naam + ": niets schokt, grootste stap per beeld in m", schok, 0.0);
		kijk(ernaast < 0.03, naam + ": zijn handen zitten echt op het stuur, m ernaast", ernaast, 0.0);
		kijk(geen < 0.05, naam + ": er is altijd een hand aan het stuur of de hendel, s zonder", geen, 0.0);
		kijk(voet < (naam == "avontuur" ? 0.55 : 0.09), naam + ": zijn voeten blijven op hun plek, op een klein stapje na, m", voet, 0.0);
		if (!stok) kijk(veer[1] - veer[0] > 0.03, naam + ": hij veert mee met de golven, m", veer[1] - veer[0], 0.0);
		if (naam == "avontuur") kijk(laag > 1.28 && erin < 0.02, naam + ": hij blijft rechtop bij de gashendel en steekt niet door het wiel (hoofd laagst, buik voorbij het wiel, m)", laag, erin);
		if (!stok) kijk(spagaat < 0.60, naam + ": hij staat nooit wijdbeens, m tussen zijn enkels", spagaat, 0.0);
		if (!stok) kijk(gegrepen > 5.0, naam + ": hij pakt de gashendel, s", gegrepen, 0.0);
	}
	return fouten;
}

}  // namespace vletspel
