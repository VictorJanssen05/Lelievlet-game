// Uitleg staat in zeilbeeld.h.
#include "zeilbeeld.h"

#include "../boten/zeeschouw.h"
#include "vlet_binnen.h"

namespace vletspel {

namespace {
using boten::Zeiltuig;
constexpr double WEG = 0.03;                              // zo ver gehesen of minder is het opgedoekt
constexpr double ZWAARD_S = 4.0;
std::vector<Vector3> punten_uit(const Variant& v) {
	std::vector<Vector3> p;
	for (int i = 0; i + 2 < static_cast<int>(v.size()); i += 3) p.emplace_back(getal(v[i]), getal(v[i + 1]), getal(v[i + 2]));
	return p;
}
}

bool Zeilbeeld::lees(const Variant& v) {
	if (!v.has("doeken") || v["doeken"].size() != Zeiltuig::ZEILEN) return false;
	gaffel_op = getal(v["gaffel_op"]);
	gaffel_neer = getal(v["gaffel_neer"]);
	for (const Variant& d : v["doeken"]) {
		Vorm q;
		q.punten = punten_uit(d["punten"]);
		q.bol = punten_uit(d["bol"]);
		q.neer = punten_uit(d["neer"]);
		for (const Variant& u : d["uv"]) q.uv.push_back(static_cast<float>(getal(u)));
		for (const Variant& i : d["driehoeken"]) q.driehoeken.push_back(static_cast<int32_t>(geheel(i)));
		q.schoothoek = static_cast<size_t>(geheel(d["hoek"]));
		const size_t n = q.punten.size();
		if (n == 0 || q.bol.size() != n || q.neer.size() != n || q.uv.size() != 2 * n || q.schoothoek >= n) return false;
		for (const int32_t i : q.driehoeken) if (i < 0 || static_cast<size_t>(i) >= n) return false;
		vormen.push_back(std::move(q));
	}
	const auto eind = [](const Variant& e) {
		Eind q;
		if (e.has("zeil")) q.zeil = static_cast<int>(geheel(e["zeil"]));
		else q.deel = e["deel"].tekst(), q.plek = vec(e["plek"]);
		return q;
	};
	for (const Variant& l : v["lijnen"]) lijnen.push_back({eind(l["van"]), eind(l["naar"]), getal(l["straal"]), static_cast<int>(geheel(l["kant"])), static_cast<int>(geheel(l["zeil"]))});
	return true;
}

std::array<double, Zeilbeeld::WAARDEN> Zeilbeeld::volg(double dt, const double* w) {
	std::array<double, WAARDEN> uit{};
	const double hijs = w[boten::W_TRIM], giek = w[boten::W_DEUR], roer = w[boten::W_ROER];
	tijd += dt;
	for (int i = 0; i < 4; i++) op[i] = Zeiltuig::deel(i, hijs);
	bol = w[boten::W_HANG] * (1.0 + 0.05 * std::sin(tijd * 1.7));
	const double leeg = 1.0 - minf(1.0, absf(w[boten::W_HANG]) / maxf(op[0], 0.05));      // zonder druk klappert het
	bol += 0.25 * leeg * std::sin(tijd * 9.0) * (hijs > 0.0 ? 1.0 : 0.0);
	for (int k = 0; k < 2; k++) {
		const bool lij = (giek > 0.0) == (k == 1);
		zwaard[k] = move_toward(zwaard[k], lij && Zeiltuig::zwaard_neer(hijs, giek) ? 1.0 : 0.0, dt / ZWAARD_S);
	}
	uit[ROER2] = roer * roer;      // de schipper loopt met het eind van de helmstok mee, in een boogje
	uit[GIEK] = giek;
	uit[GAFFEL_OP] = op[0];
	const double py = lerpf(std::sin(gaffel_neer), std::sin(gaffel_op), op[0]), pz = lerpf(std::cos(gaffel_neer), std::cos(gaffel_op), op[0]);
	uit[GAFFEL] = std::atan2(py, pz) - gaffel_neer;
	uit[SPRIET_NEER] = op[Zeiltuig::ZEILEN];
	uit[STAG_WEG] = op[Zeiltuig::ZEILEN] < 0.98 ? 1.0 : 0.0;
	uit[GROOT_OP] = op[0] > WEG ? 1.0 : 0.0;
	uit[FOK_OP] = op[1] > WEG ? 1.0 : 0.0;
	uit[KLUIVER_OP] = op[2] > WEG ? 1.0 : 0.0;
	uit[ZWAARD_BB] = smoothstep(0.0, 1.0, zwaard[0]);
	uit[ZWAARD_SB] = smoothstep(0.0, 1.0, zwaard[1]);
	return uit;
}

/// Een punt van het doek; bol naar stuurboord is in het model de andere kant op.
Vector3 Zeilbeeld::punt_van(size_t zeil, size_t i) const {
	const Vorm& v = vormen[zeil];
	return v.punten[i] - v.bol[i] * (bol * op[zeil]) + v.neer[i] * (1.0 - op[zeil]);
}

void Zeilbeeld::maak(std::vector<ZeilDoek>& doeken, const std::function<Stand3(const std::string&)>& waar, const std::function<void(const Vector3&, const Vector3&, double)>& touw) {
	const Stand3 giek = waar("giek");
	doeken.resize(vormen.size());
	for (size_t z = 0; z < vormen.size(); z++) {
		const Vorm& v = vormen[z];
		ZeilDoek& d = doeken[z];
		d.uv = &v.uv;
		d.driehoeken = &v.driehoeken;
		d.zichtbaar = op[z] > WEG;
		if (!d.zichtbaar && !d.punten.empty()) continue;
		const size_t n = v.punten.size();
		std::vector<Vector3> p(n), normaal(n);
		for (size_t i = 0; i < n; i++) p[i] = z == 0 ? giek * punt_van(z, i) : punt_van(z, i);
		for (size_t t = 0; t + 2 < v.driehoeken.size(); t += 3) {
			const size_t a = static_cast<size_t>(v.driehoeken[t]), b = static_cast<size_t>(v.driehoeken[t + 1]), c = static_cast<size_t>(v.driehoeken[t + 2]);
			const Vector3 k = (p[b] - p[a]).cross(p[c] - p[a]);
			for (const size_t i : {a, b, c}) normaal[i] += k;
		}
		d.punten.resize(n);
		d.normalen.resize(n);
		for (size_t i = 0; i < n; i++) d.punten[i] = punt(p[i]), d.normalen[i] = punt(normaal[i].normalized());
	}
	const auto plek = [&](const Eind& e) { return e.zeil >= 0 ? punt_van(static_cast<size_t>(e.zeil), vormen[static_cast<size_t>(e.zeil)].schoothoek) : waar(e.deel) * e.plek; };
	for (const Lijn& l : lijnen) {
		if (l.zeil >= 0 && (op[l.zeil] <= WEG || (bol >= 0.0 ? 1 : -1) != l.kant)) continue;
		touw(plek(l.van), plek(l.naar), l.straal);
	}
}

/// Alleen op de Aphrodite: de bemanning hijst alles, of haalt het neer. Aan de kant mag het ook; ze vaart pas weg als de lijnen los zijn.
void VletSpel::Binnen::wissel_zeilen(Motorplek& m) {
	boten::Zeeschouw* z = m.boot->zeeschouw();
	if (!z) return;
	z->zeilen_op = !z->zeilen_op;
	meters.bericht = z->zeilen_op ? "De zeilen gaan omhoog" : "De zeilen gaan omlaag";
}

}  // namespace vletspel
